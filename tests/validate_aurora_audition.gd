extends SceneTree
## The F3-only F9 action is a preview. A preview must not train world memory,
## postpone a real remark or require enhanced dialogue to be running.
var checks := 0
var failures := 0
var spoken_subtitles: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func preview(ui: Node) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_F9
	key.pressed = true
	ui._input(key)

func run() -> void:
	var world := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready:
		await physics_frame
	var probe: AuroraProbe = world.aurora
	var mind := probe.cognition
	var ui := world.get_node("InteractionUI")
	probe.actor.global_position = probe.global_position + Vector3.RIGHT * 1.5
	mind.options().enhanced = false
	mind.options().voice = false
	mind.options().voice_profile = "ljspeech"
	ui.application_focused = true
	preview(ui)
	check(not mind.synthesis.active(), "F9 outside diagnostics starts no worker")
	ui.toggle_development_overlay()
	var deadline := probe.speech_at
	var history := mind.recent.duplicate(true)
	probe.presentation.subtitle.connect(func(line: String) -> void:
		if mind.player.playing:
			spoken_subtitles.append(line))
	preview(ui)
	check(mind.synthesis.active(), "F9 previews the selected speaker even with ordinary speech disabled")
	var pid := mind.synthesis.pid
	preview(ui)
	check(mind.synthesis.pid == pid, "A repeated audition cannot queue another job")
	check(probe.speech_at == deadline and mind.recent == history and not mind.generation.active(),
		"Preview preserves cooldown, topics and language worker state")
	if "--expect-audio" in OS.get_cmdline_user_args():
		var started := Time.get_ticks_msec()
		while mind.synthesis.active() and Time.get_ticks_msec() - started < 14000:
			await process_frame
		check(mind.player.playing and mind.player.bus == &"Dialogue", "Installed neural preview plays on the positional Dialogue bus")
		check(mind.player.global_position.distance_to(probe.global_position) < 0.001, "Preview originates on the moving probe")
		check(spoken_subtitles == [AuroraCognition.AUDITION_LINE], "The matching subtitle arrives with playback")
		probe.global_position += Vector3.LEFT * 0.75
		check(mind.player.playing and mind.player.global_position.distance_to(probe.global_position) < 0.001,
			"The active sound source follows the probe's displacement")
		var levels := FacilitySound.DEFAULT_LEVELS.duplicate()
		levels.Dialogue = 25
		FacilitySound.apply_levels(levels)
		var bus := AudioServer.get_bus_index(mind.player.bus)
		check(is_equal_approx(AudioServer.get_bus_volume_db(bus), linear_to_db(0.25)), "Dialogue volume adjusts the playing source")
		check(mind.recent == history and probe.speech_at == deadline, "Completed preview leaves normal dialogue history and cooldown intact")
	world.queue_free()
	await process_frame
	print("RD-023A voice preview: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
