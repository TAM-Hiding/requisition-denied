class_name AuroraCognition
extends Node3D
## The simulation offers observed facts. This node can issue one utterance,
## subtitle or silent decision. It has no mechanical command interface.
const LLM := "res://tools/aurora_ai/llm.py"
const VOICE := "res://tools/aurora_ai/voice.py"
const CACHE := "user://aurora_voice_cache"
const JOBS := "user://aurora_jobs"
const FRESH_MS := 27000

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
	if not options().voice or _voice_profile != options().get("voice_profile", "ljspeech"):
		if _voice_task == "synth":
			synthesis.cancel()
			if options().subtitles and not _voice_line.is_empty() and _nearby() and _current_voice():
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

func request_observation(event: Dictionary) -> void:
	var cfg := options()
	if generation.active() and int(event.get("significance", 0)) == 3 and int(pending_observation.get("significance", 0)) < 3:
		stale_count += 1
		_drop_generation()
		_next_thought_at = 0.0
	if not cfg.enhanced or (not cfg.subtitles and not cfg.voice) or not _nearby() or probe.age < maxf(probe.speech_at, _next_thought_at):
		return
	if generation.active() or synthesis.active() or player.playing:
		return
	var id: String = event.get("observation_id", "")
	var kind: String = event.get("category", "")
	if id.is_empty() or kind.is_empty() or not perception.is_relevant(id):
		return
	if id == _last_opportunity or probe.age < float(_topic_until.get(kind, 0.0)):
		suppressed += 1
		return
	_last_opportunity = id
	_next_thought_at = probe.age + minf(10.0, cfg.minimum_interval)
	if _consecutive >= int(cfg.max_consecutive) or probe.rng.randf() * 100 >= float(cfg.opportunity_percent):
		_consecutive = 0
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
		_fallback(event)
		return
	var request := prefix + ".input"
	var file := FileAccess.open(request, FileAccess.WRITE)
	if file == null:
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
	if generation.start(LLM, ["--request", request, "--consume-request", "--profile", _model_profile, "--parent-pid", str(OS.get_process_id())], prefix + ".reply", FRESH_MS, request):
		last_decision = "considering " + kind
	else:
		pending_observation.clear()
		_fallback(event)

func _fallback(event: Dictionary) -> void:
	var text := AuroraDialogue.fallback(event, probe.rng)
	if text.is_empty() or event.get("source") == "heard" and event.category != "mechanical_noise":
		last_decision = "silent · no suitable fallback"
		_remember_topic(event.category)
		return
	_offer(event, text, "authored")

func _remember_topic(kind: String) -> void:
	var interval := float(options().topic_cooldown)
	if kind in AuroraPerception.ROUTINE:
		interval *= 2.0
	elif kind in ["vehicle_moving", "crane_moving", "idle", "contact"]:
		interval *= 1.5
	_topic_until[kind] = probe.age + interval
	for key: String in _topic_until.keys():
		if _topic_until[key] <= probe.age:
			_topic_until.erase(key)

func _offer(event: Dictionary, text: String, origin: String) -> void:
	_remember_topic(event.category)
	if AuroraDialogue.repeats(text, recent):
		suppressed += 1
		last_decision = "silent · repeated phrasing"
		return
	_consecutive += 1
	_accept(event.category, text, event.get("entity_id", ""), event.observation_id, origin)

func _accept(kind: String, text: String, entity: String, id: String, origin: String) -> void:
	probe.last_line = text
	var interval := float(options().minimum_interval)
	probe.speech_at = probe.age + probe.rng.randf_range(interval, interval * 72.0 / 43.0)
	last_decision = origin + " · " + kind
	_present(kind, text, id, entity)

func authored(kind: String, text: String) -> void:
	# Existing authored scheduler already selected the text and its cooldown.
	if generation.active():
		stale_count += 1
		_drop_generation()
	if synthesis.active() or player.playing:
		return
	_present(kind, text, "")

func command(action: StringName) -> void:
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
		_voice_profile = options().get("voice_profile", "ljspeech")
		var prefix := _prefix()
		if not prefix.is_empty():
			_voice_kind = kind
			_voice_line = text
			_voice_event = id
			_voice_entity = entity
			_voice_task = "synth"
			if synthesis.start(VOICE, ["synth", "--cache-dir", ProjectSettings.globalize_path(CACHE),
					"--voice", options().get("voice_profile", "ljspeech"), "--text", text, "--parent-pid", str(OS.get_process_id())], prefix + ".voice", 12000):
				return
			_reset_voice()
	_commit_presentation(kind, text, entity)

func _commit_presentation(kind: String, text: String, entity: String) -> void:
	if options().subtitles or player.playing:
		recent.append({"text":text, "topic":kind, "entity":entity})
		if recent.size() > AuroraDialogue.MAX_RECENT:
			recent.pop_front()
	probe.presentation.present(probe, kind, text, options().subtitles)

func clear_voice_cache() -> bool:
	if synthesis.active():
		return false
	var prefix := _prefix()
	if prefix.is_empty():
		return false
	_voice_task = "clear"
	return synthesis.start(VOICE, ["clear", "--cache-dir", ProjectSettings.globalize_path(CACHE),
		"--voice", options().get("voice_profile", "ljspeech"), "--parent-pid", str(OS.get_process_id())], prefix + ".voice", 12000)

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
	if event.is_empty() or not options().enhanced or not _nearby() or probe.age < probe.speech_at or not perception.is_relevant(event.observation_id):
		stale_count += 1
		last_decision = "silent · stale result"
		return
	if not AuroraDialogue.valid_response(result, event.observation_id):
		model_status = "unavailable or invalid output"
		_retry_at = Time.get_ticks_msec() + 30000
		_fallback(event)
		return
	model_status = "ready"
	if result.speak and not AuroraDialogue.grounded(result.dialogue, event):
		last_decision = "silent · unsupported claim"
		_remember_topic(event.category)
		return
	if not result.speak:
		last_decision = "silent · model decision"
		_consecutive = 0
		_remember_topic(event.category)
		return
	_offer(event, result.dialogue, "generated")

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
	_reset_voice()
	if not _nearby() or not id.is_empty() and not perception.is_relevant(id):
		stale_count += 1
		return
	last_synthesis_ms = elapsed
	var path: String = result.get("path", "")
	var cache := ProjectSettings.globalize_path(CACHE)
	if options().voice and result.get("ok", false) and path.get_base_dir() == cache and path.get_file().length() == 68 and path.ends_with(".wav"):
		var file := FileAccess.open(path, FileAccess.READ)
		if file != null and file.get_length() <= 2097152:
			var clip := AudioStreamWAV.load_from_buffer(file.get_buffer(file.get_length()))
			if clip != null and not clip.stereo and clip.get_length() <= 30:
				player.stream = clip
				player.play()
	if not player.playing:
		last_decision += " · speech unavailable"
	_commit_presentation(kind, text, entity)

func persistent_state() -> Dictionary:
	var remaining := {}
	for key: String in _topic_until:
		if _topic_until[key] > probe.age:
			remaining[key] = minf(1800, _topic_until[key] - probe.age)
	return {"perception":perception.persistent_state(), "recent":recent.duplicate(true),
		"topics":remaining, "consecutive":_consecutive}

static func valid_state(value: Variant) -> bool:
	if value is not Dictionary:
		return false
	if value.is_empty():
		return true
	if value.size() != 4 or not AuroraPerception.valid_state(value.get("perception")) or value.get("recent") is not Array or value.recent.size() > AuroraDialogue.MAX_RECENT:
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

func restore_state(value: Dictionary) -> void:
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
	last_decision = "listening"
	perception.restore_state({})
	if not valid_state(value) or value.is_empty():
		return
	perception.restore_state(value.perception)
	recent.assign(value.recent.duplicate(true))
	for key: String in value.topics:
		_topic_until[key] = probe.age + float(value.topics[key])
	_consecutive = int(value.consecutive)

func diagnostics() -> String:
	var cfg := options()
	return "COGNITION  %s · %s / %s · %s\n%s\nDIALOGUE  %s · %d ms · VOICE %d ms / %.0f KiB · suppressed %d · stale %d" % [
		"enabled" if cfg.enhanced else "authored", cfg.profile, model_status,
		"pending" if generation.active() else "idle", perception.diagnostics(),
		last_decision, last_generation_ms, last_synthesis_ms, cache_bytes / 1024.0, suppressed, stale_count]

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
