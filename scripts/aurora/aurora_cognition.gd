class_name AuroraCognition
extends Node3D
## The simulation offers observed facts. This node can issue one utterance,
## subtitle or silent decision. It has no mechanical command interface.
const LLM := "res://tools/aurora_ai/llm.py"
const VOICE := "res://tools/aurora_ai/voice.py"
const CACHE := "user://aurora_voice_cache"
const JOBS := "user://aurora_jobs"
const FRESH_MS := 27000

const COUNTERS := {"relevant":0,"disabled":0,"range":0,"attention":0,"cooldown":0,"busy":0,"submitted":0,
	"preempted":0,"model_silent":0,"invalid":0,"unavailable":0,"timeout":0,"unsupported":0,"repetition":0,"stale":0,
	"synth_failed":0,"generated":0,"fallback":0,"played":0,"presented":0}
var scripted_exchange := false
var counts := COUNTERS.duplicate()
var last_suppression := ""

func _skip(reason: String) -> void:
	counts[reason] += 1
	last_suppression = reason

var probe: AuroraProbe
var perception := AuroraPerception.new()
var player := AudioStreamPlayer3D.new()
var generation := AuroraLocalJob.new()
var synthesis := AuroraLocalJob.new()
var pending_observation := {}
var last_decision := "listening"
var last_generation_ms := 0
var last_synthesis_ms := 0
var cache_bytes := 0
var stale_count := 0
var suppressed := 0
var model_status := "untested"
var recent: Array[Dictionary] = []
var _topic_until := {}
var _consecutive := 0
var _voice_line := ""
var _voice_kind := ""
var _voice_event := ""
var _voice_entity := ""
var _voice_task := ""
var _job_root := ""
var _model_profile := ""
var _sequence := 0
var _retry_at := 0
var _last_poll := 0
var _last_opportunity := ""
var _next_thought_at := 0.0
var _voice_profile := ""
var _ambient_until := 0.0
var _last_context_age := -1000.0
var _rejections := {}
const AMBIENT := ["investigation", "idle", "container_opened", "vehicle_seen"]
const AUDITION_LINE := "The load appears to be shifting."


func setup(source: AuroraProbe) -> void:
	probe = source
	AuroraLocalJob.clean_abandoned_jobs(ProjectSettings.globalize_path(JOBS))
	name = "Cognition"
	perception.name = "Perception"
	add_child(perception)
	perception.opportunity.connect(request_observation)
	perception.setup(source)
	player.name = "AuroraSpeech"
	player.bus = &"Dialogue"
	player.unit_size = 2.1
	player.max_distance = 16
	player.attenuation_filter_cutoff_hz = 6000
	add_child(player)
	probe.actor.placement.mechanical_settings.changed.connect(_settings_changed)

func options() -> Dictionary:
	return probe.actor.placement.mechanical_settings.values.aurora

func _settings_changed() -> void:
	if not options().enhanced or (_model_profile != "" and options().profile != _model_profile):
		_drop_generation()
		_retry_at = 0
		model_status = "untested"
	if not options().enhanced and not _voice_event.is_empty():
		synthesis.cancel()
		_reset_voice()
	if not options().voice or _voice_profile != options().get("voice_profile", "af_sarah"):
		if _voice_task in ["synth", "audition"]:
			synthesis.cancel()
			if _voice_task == "synth" and options().subtitles and not _voice_line.is_empty() and _nearby() and _current_voice():
				_commit_presentation(_voice_kind, _voice_line, _voice_entity)
			_reset_voice()
		player.stop()

func _drop_generation() -> void:
	generation.cancel()
	pending_observation.clear()

func _reset_voice() -> void:
	_voice_task = ""
	_voice_line = ""
	_voice_kind = ""
	_voice_event = ""
	_voice_entity = ""

func _current_voice() -> bool:
	return _voice_event.is_empty() or perception.is_relevant(_voice_event)

func _nearby() -> bool:
	return not get_tree().paused and probe.get_parent().world_ready and probe.global_position.distance_to(probe.actor.global_position) <= 10.0

func _prefix() -> String:
	if _job_root.is_empty():
		var base := ProjectSettings.globalize_path(JOBS)
		_job_root = base.path_join("%d-%d" % [OS.get_process_id(), get_instance_id()])
		if DirAccess.make_dir_recursive_absolute(_job_root) != OK:
			_job_root = ""
			return ""
		FileAccess.set_unix_permissions(_job_root, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER | FileAccess.UNIX_EXECUTE_OWNER)
	_sequence += 1
	return _job_root.path_join(str(_sequence))

func _frequency() -> String:
	return options().get("frequency", "normal")

func _interval_scale() -> float:
	match _frequency():
		"quiet": return 1.45
		"talkative": return 0.72
	return 1.0

func _chance(event: Dictionary) -> float:
	var base := float(options().opportunity_percent)
	if base <= 0 or base >= 100:
		return base
	var significance := int(event.get("significance", 1))
	var boost := 0.7 if significance >= 3 else (0.24 if significance == 2 else 0.0)
	var chance := base + (100 - base) * boost
	if _frequency() == "quiet":
		chance *= 0.72
	elif _frequency() == "talkative":
		chance += (100 - chance) * 0.55
	return chance

func request_observation(event: Dictionary) -> void:
	if scripted_exchange: return
	var cfg := options()
	if not cfg.enhanced or (not cfg.subtitles and not cfg.voice):
		_skip("disabled")
		return
	if not _nearby():
		_skip("range")
		return
	var id: String = event.get("observation_id", "")
	var kind: String = event.get("category", "")
	if id.is_empty() or kind.is_empty() or not perception.is_relevant(id):
		_skip("stale")
		return
	counts.relevant += 1
	var major := int(event.get("significance", 0)) >= 3
	if id == _last_opportunity or probe.age < float(_topic_until.get(kind, 0.0)):
		suppressed += 1
		_skip("repetition" if id == _last_opportunity else "cooldown")
		return
	# A new scenery inspection can wait while visible fabrication or service
	# is underway. Keep the next speech opening available for the work itself.
	if kind in ["idle", "investigation"] and perception.recently_saw(["fastener_installed", "assembly_anchored", "maintenance_complete", "crane_failure"], event.room, 24.0):
		_skip("attention")
		return
	if probe.age < probe.speech_at or (kind in AMBIENT and probe.age < _ambient_until):
		_skip("cooldown")
		return
	if generation.active() and major and int(pending_observation.get("significance", 0)) < 3:
		stale_count += 1
		_skip("preempted")
		_drop_generation()
		_next_thought_at = 0.0
	if probe.age < _next_thought_at:
		_skip("cooldown")
		return
	if generation.active() or synthesis.active() or player.playing:
		_skip("busy")
		return
	_last_opportunity = id
	_next_thought_at = probe.age + minf(10.0, cfg.minimum_interval)
	if probe.age - _last_context_age > maxf(90, 2 * cfg.minimum_interval):
		_consecutive = 0
	if _consecutive >= int(cfg.max_consecutive) or probe.rng.randf() * 100 >= _chance(event):
		_consecutive = 0
		_skip("attention")
		last_decision = "silent · attention elsewhere"
		_topic_until[kind] = probe.age + minf(20, cfg.topic_cooldown)
		return
	if event.get("source") == "heard" or kind == "mechanical_noise":
		# A sound alone cannot establish a failure mode, damage or successful repair.
		_fallback(event)
		return
	if Time.get_ticks_msec() < _retry_at:
		_fallback(event)
		return
	var prefix := _prefix()
	if prefix.is_empty():
		_skip("unavailable")
		_fallback(event)
		return
	var request := prefix + ".input"
	var file := FileAccess.open(request, FileAccess.WRITE)
	if file == null:
		_skip("unavailable")
		_fallback(event)
		return
	var history: Array[String] = []
	for entry: Dictionary in recent.slice(maxi(0, recent.size()-4)):
		history.append(entry.text)
	file.store_string(JSON.stringify({"observation_id":id, "category":kind, "facts":event.facts,
		"recent":history, "activity":event.get("activity", "")}))
	file.close()
	_model_profile = cfg.profile
	pending_observation = event.duplicate(true)
	if generation.start(LLM, ["--request", request, "--consume-request", "--failure-receipt", "--profile", _model_profile, "--parent-pid", str(OS.get_process_id())], prefix + ".reply", FRESH_MS, request):
		counts.submitted += 1
		last_decision = "considering " + kind
	else:
		pending_observation.clear()
		_skip("unavailable")
		_fallback(event)

func _fallback(event: Dictionary) -> void:
	var text := AuroraDialogue.fallback(event, probe.rng, recent)
	if text.is_empty() or event.get("source") == "heard" and event.category != "mechanical_noise":
		last_decision = "silent · no suitable fallback"
		_remember_topic(event.category)
		return
	_offer(event, text, "authored")

func _remember_topic(kind: String) -> void:
	var interval := float(options().topic_cooldown)
	if kind in ["maintenance_complete", "crane_failure", "fastener_broken", "assembly_anchored"]:
		interval *= 0.50
	elif kind in ["fastener_installed", "wheel_dispensed", "battery_dispensed", "stock_dispensed", "module_dispensed"]:
		interval *= 0.75
	elif kind in AMBIENT or kind in ["hammer_impact", "mechanical_noise"]:
		interval *= 1.5
	_topic_until[kind] = probe.age + minf(1800, interval * _interval_scale())
	for key: String in _topic_until.keys():
		if _topic_until[key] <= probe.age:
			_topic_until.erase(key)

func _offer(event: Dictionary, text: String, origin: String) -> void:
	_remember_topic(event.category)
	if AuroraDialogue.repeats(text, recent):
		suppressed += 1
		_skip("repetition")
		last_decision = "silent · repeated phrasing"
		return
	counts["generated" if origin == "generated" else "fallback"] += 1
	_consecutive += 1
	_last_context_age = probe.age
	_accept(event.category, text, event.get("entity_id", ""), event.observation_id, origin)

func _accept(kind: String, text: String, entity: String, id: String, origin: String) -> void:
	probe.last_line = text
	var interval := float(options().minimum_interval) * _interval_scale()
	probe.speech_at = probe.age + probe.rng.randf_range(interval, interval * 1.25)
	if kind in AMBIENT:
		_ambient_until = probe.age + probe.rng.randf_range(2.6, 3.8) * interval
	last_decision = origin + " · " + kind
	_present(kind, text, id, entity)

func authored(kind: String, text: String) -> void:
	if scripted_exchange: return
	# Existing authored scheduler already selected the text and its cooldown.
	if generation.active():
		stale_count += 1
		_drop_generation()
	if synthesis.active() or player.playing:
		return
	_present(kind, text, "")

func command(action: StringName) -> void:
	if scripted_exchange: return
	if not (options().enhanced or options().voice) or not _nearby():
		return
	var text: String = AuroraDialogue.COMMANDS.get(String(action), "")
	if text.is_empty() or (probe.last_line == text and probe.age < probe.speech_at):
		return
	_drop_generation()
	synthesis.cancel()
	player.stop()
	_reset_voice()
	_consecutive = 0
	_accept(String(action), text, "", "", "command")

func _present(kind: String, text: String, id: String, entity := "") -> void:
	if options().voice:
		_voice_profile = options().get("voice_profile", "af_sarah")
		var prefix := _prefix()
		if not prefix.is_empty():
			_voice_kind = kind
			_voice_line = text
			_voice_event = id
			_voice_entity = entity
			_voice_task = "synth"
			if synthesis.start(VOICE, ["synth", "--cache-dir", ProjectSettings.globalize_path(CACHE),
					"--voice", options().get("voice_profile", "af_sarah"), "--text", text, "--parent-pid", str(OS.get_process_id())], prefix + ".voice", 12000):
				return
			_reset_voice()
		_skip("synth_failed")
	_commit_presentation(kind, text, entity)

func _commit_presentation(kind: String, text: String, entity: String) -> void:
	if options().subtitles or player.playing:
		counts.presented += 1
		recent.append({"text":text, "topic":kind, "entity":entity})
		if recent.size() > AuroraDialogue.MAX_RECENT:
			recent.pop_front()
	probe.presentation.present(probe, kind, text, options().subtitles)

func audition_voice() -> bool:
	if generation.active() or synthesis.active() or player.playing or not _nearby():
		return false
	var prefix := _prefix()
	if prefix.is_empty():
		return false
	_voice_profile = options().get("voice_profile", "af_sarah")
	_voice_task = "audition"
	_voice_kind = "audition"
	_voice_line = AUDITION_LINE
	if synthesis.start(VOICE, ["synth", "--cache-dir", ProjectSettings.globalize_path(CACHE),
			"--voice", _voice_profile, "--text", AUDITION_LINE, "--parent-pid", str(OS.get_process_id())], prefix + ".voice", 12000):
		last_decision = "audition · preparing voice"
		return true
	_reset_voice()
	return false

func clear_voice_cache() -> bool:
	if synthesis.active():
		return false
	var prefix := _prefix()
	if prefix.is_empty():
		return false
	_voice_task = "clear"
	return synthesis.start(VOICE, ["clear", "--cache-dir", ProjectSettings.globalize_path(CACHE),
		"--voice", options().get("voice_profile", "af_sarah"), "--parent-pid", str(OS.get_process_id())], prefix + ".voice", 12000)

func _process(_delta: float) -> void:
	if probe == null:
		return
	var now := Time.get_ticks_msec()
	if now < _last_poll + 40:
		return
	_last_poll = now
	if player.playing:
		var mixer := FacilitySound.for_source(probe)
		if mixer != null:
			player.volume_db = mixer._room_loss(probe.global_position)
	if generation.finished():
		_finish_generation()
	if synthesis.finished():
		_finish_voice()

func _finish_generation() -> void:
	var event := pending_observation
	pending_observation = {}
	last_generation_ms = Time.get_ticks_msec() - generation.started
	var result := generation.take()
	var issue := ""
	if not AuroraDialogue.valid_response(result, event.get("observation_id", "")):
		var receipt: Variant = result.get("error")
		issue = "invalid"
		if result.is_empty():
			issue = "timeout" if generation.timed_out else "unavailable"
		elif result.size() == 1 and receipt is String and receipt in ["invalid", "unsupported", "timeout", "unavailable"]:
			issue = receipt
		_skip(issue)
		model_status = issue
	else:
		model_status = "ready"
	# Worker outcome and evidence freshness are independent. A timeout on an
	# expired observation counts in both, but cannot trigger stale speech.
	if event.is_empty() or not options().enhanced or not _nearby() or probe.age < probe.speech_at or not perception.is_relevant(event.observation_id):
		stale_count += 1
		_skip("stale")
		last_decision = "silent · stale result"
		return
	if not issue.is_empty():
		if issue in ["invalid", "unsupported"]:
			_rejected(event, issue)
		else:
			_retry_at = Time.get_ticks_msec() + 30000
			_fallback(event)
		return
	if result.speak and not AuroraDialogue.grounded(result.dialogue, event):
		_skip("unsupported")
		_rejected(event, "unsupported")
		return
	if not result.speak:
		_skip("model_silent")
		last_decision = "silent · model decision"
		_consecutive = 0
		_remember_topic(event.category)
		return
	_rejections.erase(event.category)
	_offer(event, result.dialogue, "generated")

func _rejected(event: Dictionary, reason: String) -> void:
	var kind: String = event.category
	var attempts := mini(2, 1 + int(_rejections.get(kind, 0)))
	_rejections[kind] = attempts
	last_decision = "silent · " + reason
	# A model choosing silence never enters this path. Significant physical
	# changes can still earn a factual response after rejected candidates.
	if event.get("source") == "seen" and int(event.get("significance", 0)) >= 3 and attempts >= 2:
		_rejections.erase(kind)
		_fallback(event)
	else:
		_topic_until[kind] = probe.age + minf(24, options().topic_cooldown)


func _finish_voice() -> void:
	var elapsed := Time.get_ticks_msec() - synthesis.started
	var result := synthesis.take()
	cache_bytes = int(result.get("cache_bytes", cache_bytes))
	if _voice_task == "clear":
		last_decision = "voice cache cleared" if result.get("ok", false) else "voice cache clear failed"
		_reset_voice()
		return
	var text := _voice_line
	var kind := _voice_kind
	var id := _voice_event
	var entity := _voice_entity
	var audition := _voice_task == "audition"
	_reset_voice()
	if not _nearby() or not id.is_empty() and not perception.is_relevant(id):
		stale_count += 1
		_skip("stale")
		return
	last_synthesis_ms = elapsed
	var path: String = result.get("path", "")
	var cache := ProjectSettings.globalize_path(CACHE)
	if (audition or options().voice) and result.get("ok", false) and path.get_base_dir() == cache and path.get_file().length() == 68 and path.ends_with(".wav"):
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null and file.get_length() <= 2097152:
			var clip := AudioStreamWAV.load_from_buffer(file.get_buffer(file.get_length()))
			if clip != null and not clip.stereo and clip.get_length() <= 30:
				player.stream = clip
				player.play()
				if not audition:
					counts.played += 1
	if not player.playing:
		_skip("synth_failed")
		last_decision += " · speech unavailable"
	if audition:
		last_decision = "audition · " + (_voice_profile if player.playing else "voice unavailable")
		if player.playing:
			probe.presentation.present(probe, kind, text, options().subtitles)
		return
	_commit_presentation(kind, text, entity)

func persistent_state() -> Dictionary:
	var remaining := {}
	for key: String in _topic_until:
		if _topic_until[key] > probe.age:
			remaining[key] = minf(1800, _topic_until[key] - probe.age)
	return {"perception":perception.persistent_state(), "recent":recent.duplicate(true),
		"topics":remaining, "consecutive":_consecutive, "ambient":maxf(0, _ambient_until - probe.age)}

static func valid_state(value: Variant, rooms: Array = ["hall", "chamber"]) -> bool:
	if value is not Dictionary:
		return false
	if value.is_empty():
		return true
	if value.size() != 4 + int(value.has("ambient")) or not MechanicalInteractionSettings.numeric_in_range(value.get("ambient", 0.0), 0, 1800):
		return false
	if not AuroraPerception.valid_state(value.get("perception"), rooms) or value.get("recent") is not Array or value.recent.size() > AuroraDialogue.MAX_RECENT:
		return false
	for entry in value.recent:
		if entry is not Dictionary or entry.size() != 3 or not AuroraDialogue.valid_line(entry.get("text")):
			return false
		for key: String in ["topic", "entity"]:
			if entry.get(key) is not String or entry[key].length() > 96:
				return false
	if value.get("topics") is not Dictionary or value.topics.size() > 32:
		return false
	for key in value.topics:
		if key is not String or not AuroraPerception.FACT.has(key) or not MechanicalInteractionSettings.numeric_in_range(value.topics[key], 0, 1800):
			return false
	return WorldEntitySchema.integer(value.get("consecutive"), 0, 32)

func restore_state(value: Dictionary, rooms: Array = ["hall", "chamber"]) -> void:
	_drop_generation()
	synthesis.cancel()
	_reset_voice()
	player.stop()
	recent.clear()
	_topic_until.clear()
	_consecutive = 0
	_last_opportunity = ""
	_next_thought_at = 0.0
	_retry_at = 0
	_ambient_until = 0.0
	_last_context_age = -1000.0
	_rejections.clear()
	counts = COUNTERS.duplicate()
	last_suppression = ""
	last_decision = "listening"
	perception.restore_state({})
	if not valid_state(value, rooms) or value.is_empty():
		return
	perception.restore_state(value.perception, rooms)
	recent.assign(value.recent.duplicate(true))
	for key: String in value.topics:
		_topic_until[key] = probe.age + float(value.topics[key])
	_ambient_until = probe.age + float(value.get("ambient", 0.0))
	_consecutive = int(value.consecutive)
	if _consecutive > 0:
		_last_context_age = probe.age

func diagnostics() -> String:
	var cfg := options()
	var sensor := perception.counts
	var last := "—" if recent.is_empty() else String(recent.back().text).left(72)
	return ("COGNITION  %s · %s/%s · %s · voice %s%s\n%s\n"
		+ "PIPELINE  sensed %d · seen %d · eligible %d · attention %d · cooldown %d · busy %d · jobs %d\n"
		+ "OUTCOME  silent %d · invalid %d · unsupported %d · repeat %d · stale %d\nSPEECH  generated %d · fallback %d · played %d · model errors %d · voice errors %d\n"
		+ "%s · last gate %s · model %d ms / voice %d ms · cache %.0f KiB\nLAST  %s") % [
		cfg.get("frequency","normal"), cfg.profile, model_status, "considering" if generation.active() else "idle",
		cfg.get("voice_profile","af_sarah"), " (off)" if not cfg.voice else "", perception.diagnostics(),
		sensor.received, sensor.seen, counts.relevant, counts.attention, counts.cooldown, counts.busy, counts.submitted,
		counts.model_silent, counts.invalid, counts.unsupported, counts.repetition, counts.stale, counts.generated, counts.fallback, counts.played, counts.unavailable + counts.timeout, counts.synth_failed,
		last_decision, last_suppression if not last_suppression.is_empty() else "—",
		last_generation_ms, last_synthesis_ms, cache_bytes / 1024.0, last]

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_instance_valid(probe):
		_drop_generation()
		synthesis.cancel()
		_reset_voice()
		player.stop()
		last_decision = "silent · paused"

func _exit_tree() -> void:
	_drop_generation()
	synthesis.cancel()
	if not _job_root.is_empty():
		DirAccess.remove_absolute(_job_root)
