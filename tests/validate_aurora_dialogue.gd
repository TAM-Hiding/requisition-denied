extends SceneTree
## Deterministic presentation and state-boundary regressions. Model benchmark
## and audible graphical trial exercise the optional real workers separately.
var checks := 0
var failures := 0
var lines: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var valid := {"speak":true, "observation_id":"obs-1", "mood":"curious", "dialogue":"The frame seems committed to that spot."}
	check(AuroraDialogue.valid_response(valid, "obs-1"), "Bounded response accepted")
	check(not AuroraDialogue.valid_response(valid, "obs-2"), "Mismatched evidence rejected")
	for key in valid:
		var omitted := valid.duplicate()
		omitted.erase(key)
		check(not AuroraDialogue.valid_response(omitted, "obs-1"), "Missing " + str(key))
	for bad in [{"speak":1}, {"dialogue":""}, {"mood":"admin"}, {"action":"open"}, {"dialogue":"x ".repeat(26)}]:
		var malformed := valid.duplicate()
		malformed.merge(bad, true)
		check(not AuroraDialogue.valid_response(malformed, "obs-1"), "Invalid field " + str(bad))
	var quiet := valid.duplicate()
	quiet.merge({"speak":false, "dialogue":""}, true)
	check(AuroraDialogue.valid_response(quiet, "obs-1"), "Silence is a valid result")
	check(AuroraDialogue.repeats("The frame seems committed to that spot!", [{"text":valid.dialogue}]), "Punctuation cannot turn repetition into novelty")
	check(AuroraDialogue.repeats("The frame seems noisier today.", [{"text":valid.dialogue}]), "Consecutive identical opening suppressed")
	check(not AuroraDialogue.repeats("Interesting wheel placement.", [{"text":valid.dialogue}]), "Different mechanical observation remains eligible")
	for line in ["The orbital facility is stable.", "The bearing overheated.", "The fastener is repaired.", "That weighed 400 kilograms."]:
		check(not AuroraDialogue.grounded(line, {"category":"vehicle_moving"}), "Unsupported claim rejected: " + line)
	check(AuroraDialogue.grounded("That fastener snapped.", {"category":"fastener_broken"}), "Observed shearing remains expressible")
	for claim in ["Its wheels are turning.", "The wheels are misaligned.", "The generator indicator flickers.", "The gears look worn."]:
		check(not AuroraDialogue.grounded(claim, {"category":"vehicle_overturned"}), "Unmeasured condition rejected")
	check(AuroraDialogue.grounded("I preferred it upright.", {"category":"vehicle_overturned"}), "Subjective reaction to observed tilt remains eligible")
	check(not AuroraDialogue.grounded("The geartrain rattled.", {"category":"crane_failure"}), "A visible crane impact provides no evidence about a geartrain")
	check(AuroraDialogue.grounded("At least the bolt sits where it should, but I’d like to see how the wheel fits into the assembly.",
		{"category":"fastener_installed", "activity":"Possible vehicle construction, inferred from wheel delivery and fastening."}), "An original aside can use the witnessed wheel and assembly together")
	check(not AuroraDialogue.grounded("The generator isn't running.", {"category":"generator_started"}), "A negative assertion cannot reverse an observed state")
	check(not AuroraDialogue.grounded("The wheel delivery broke the fastener.", {"category":"fastener_broken", "activity":"wheel delivery"}),
		"Activity context cannot supply a cause for a sheared fastener")
	check(not AuroraDialogue.grounded("The chassis is not actually moving.", {"category":"vehicle_moving"}), "A qualifying adverb cannot conceal negated motion")
	check(not AuroraDialogue.grounded("The load is not really rising.", {"category":"crane_lifting"}), "A qualifying adverb cannot reverse a witnessed lift")
	check(not AuroraDialogue.grounded("That chassis was upright before.", {"category":"vehicle_overturned"}), "Present tilt supplies no evidence of an earlier upright pose")
	var service := {"category":"maintenance_complete", "facts":["Maintenance work was completed at the crane service panel."]}
	var impact := {"category":"crane_failure", "facts":["The crane made a noise."]}
	check(AuroraDialogue.grounded("That repair is worth remembering.", service), "Approval can use a witnessed repair as its subject")
	check(not AuroraDialogue.grounded("That repair is worth remembering.", impact), "Approval cannot turn an impact into a repair")
	check(not AuroraDialogue.grounded("I might reconsider the crane after that maintenance.", impact), "An earlier service needs its own observation")
	impact.facts.append("I previously observed maintenance at this crane.")
	check(AuroraDialogue.grounded("I might reconsider the crane after that maintenance.", impact), "Skepticism can refer to witnessed service at the same crane")
	check(not AuroraDialogue.grounded("I might reconsider the broken cable.", impact), "An opinion cannot diagnose an unseen cable")
	check(AuroraDialogue.repeats("I should make a note.", [{"text":"That repair is worth remembering."}]), "Immediate rewording of the same aside is suppressed")
	var rng := RandomNumberGenerator.new()
	rng.seed = 74
	var history := []
	for attempt in range(3):
		var remark := AuroraDialogue.fallback(service, rng, history)
		check(not remark.is_empty() and not AuroraDialogue.repeats(remark, history), "Recurring service offers distinct authored perspectives")
		history.append({"text":remark})
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	await physics_frame
	await physics_frame
	var probe: AuroraProbe = facility.aurora
	var mind := probe.cognition
	var cfg := mind.options()
	cfg.enhanced = true
	cfg.voice = false
	cfg.subtitles = true
	cfg.opportunity_percent = 100
	probe.actor.global_position = probe.global_position + Vector3.RIGHT
	probe.transmission.connect(func(line:String): lines.append(line))
	probe.command(&"wait_here")
	check(probe.waiting and lines == ["I'll wait here."], "Wait acts physically and acknowledges once")
	probe.command(&"wait_here")
	check(lines.size() == 1, "Repeating same command is silent")
	check(mind.player.global_position.distance_to(probe.global_position) < 0.001 and mind.player.bus == &"Dialogue", "Spatial voice follows physical producer on Dialogue bus")
	probe.speech_at = 0
	mind.perception._record("mechanical_noise", "", "heard", probe.room(probe.global_position))
	check(not mind.generation.active() and mind.last_decision == "authored · mechanical_noise", "Occluded sound cannot invoke inferred damage generation")
	check(lines.size() == 2 and lines.back().begins_with("That sound"), "Uncertain event receives an auditory observation")
	probe.speech_at = 0
	mind._next_thought_at = 0
	mind.request_observation(mind.perception.recent.back())
	check(lines.size() == 2 and mind.suppressed > 0, "Duplicate event cannot solicit a new response")
	var state := mind.persistent_state()
	check(AuroraCognition.valid_state(state) and state.recent.back().topic == "mechanical_noise", "Only committed presentation enters dialogue memory")
	var malformed := state.duplicate(true)
	malformed.recent[0].text = ["not a sentence"]
	check(not AuroraCognition.valid_state(malformed), "Invalid saved dialogue rejected")
	mind.restore_state(state)
	check(lines.size() == 2 and mind.recent.size() == 2 and not mind.player.playing, "Restore reconstructs topic memory without replay")
	mind.restore_state({})
	check(mind.recent.is_empty() and mind.perception.memories.is_empty() and mind.pending_observation.is_empty(), "Legacy or new world starts with empty experience")
	probe.speech_at = 0
	probe.age += 20
	cfg.voice = true
	cfg.voice_profile = "slt"
	probe.command(&"follow_me")
	check(mind.synthesis.active() and probe.following, "Voice job is pending after accepted command")
	paused = true
	check(not mind.synthesis.active() and not mind.player.playing, "Pausing cancels pending speech")
	paused = false
	await process_frame
	check(lines.size() == 2 and mind.last_decision == "silent · paused", "Resuming cannot emit pre-pause speech")
	facility.queue_free()
	await process_frame
	print("RD-023 dialogue boundaries: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
