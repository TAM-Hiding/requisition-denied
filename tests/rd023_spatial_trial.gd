extends SceneTree
## Headphones recommended for the accompanying unmodified movie mixer track.
## The listener looks straight ahead in both takes. Source is on opposite sides.
var facility: Node3D
var label: Label
var capture := AudioEffectCapture.new()
var results := []
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.set("enter_at_hall",true)
	root.add_child(facility)
	current_scene = facility
	while not facility.get("world_ready"): await physics_frame
	var probe: AuroraProbe = facility.get("aurora")
	var actor: OtisController = facility.get_node("Otis")
	var cfg: Dictionary = actor.placement.mechanical_settings.values.aurora
	cfg.voice = true
	cfg.enhanced = false
	cfg.voice_profile = OS.get_environment("RD023_VOICE") if OS.has_environment("RD023_VOICE") else "ljspeech"
	var camera := Camera3D.new()
	camera.fov = 77
	facility.add_child(camera)
	camera.make_current()
	var display := CanvasLayer.new()
	display.layer = 12
	root.add_child(display)
	label = Label.new()
	label.position = Vector2(20,58)
	label.add_theme_constant_override("outline_size",5)
	label.add_theme_font_size_override("font_size",22)
	display.add_child(label)
	var bus := AudioServer.get_bus_index("Dialogue")
	capture.buffer_length = 1
	AudioServer.add_bus_effect(bus,capture)
	var last_subtitle := [""]
	probe.transmission.connect(func(line: String) -> void: last_subtitle[0] = line)
	for right in [false,true]:
		var offset := Vector3(-.88 if right else .88,.06,1.48)
		camera.global_position = probe.global_position + offset
		camera.global_rotation = Vector3.ZERO
		label.text = "Listener's right" if right else "Listener's left"
		# Use the same actual command line in both takes. The intervening
		# command and its acknowledgement finish before the second measurement.
		if right:
			probe.command(&"resume_independent_activity")
			await frames(80)
			camera.global_position = probe.global_position + offset
		await frames(10)
		capture.clear_buffer()
		probe.command(&"wait_here")
		var started := false
		var energy := Vector2.ZERO
		var samples := 0
		var follow_error := 0.0
		var first_3d: Vector3
		var distance_m := 0.0
		var subtitle := ""
		var player: AudioStreamPlayer3D = probe.cognition.player
		for i in 200:
			await process_frame
			var current := player.playing
			if current:
				if not started:
					first_3d = player.global_position
					distance_m = first_3d.distance_to(camera.global_position)
					subtitle = last_subtitle[0]
				started = true
				follow_error = maxf(follow_error,player.global_position.distance_to(probe.global_position))
			var n := capture.get_frames_available()
			if n:
				var buf := capture.get_buffer(n)
				if current:
					for frame in buf:
						energy += frame*frame
					samples += buf.size()
			if started and not current: break
		var dominant := energy.y if right else energy.x
		var opposite := energy.x if right else energy.y
		var pass_trial := started and samples>100 and dominant>opposite*1.2 and follow_error<.001 and subtitle=="I'll wait here."
		if not pass_trial: failures += 1
		results.append({"right":right,"audio_frames":samples,"left_energy":energy.x,
			"right_energy":energy.y,"dominant_db":10*log(maxf(.000001,dominant)/maxf(.000001,opposite))/log(10),
			"physical_source_position":str(first_3d),"source_distance_m":distance_m,
			"worst_tracking_error_m":follow_error,"actual_subtitle":subtitle,"passed":pass_trial})
		await frames(15)
	AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
	print("RD023 SPATIAL ",JSON.stringify(results))
	var output := OS.get_environment("RD023_SPATIAL_METRICS")
	if not output.is_empty():
		var f := FileAccess.open(output,FileAccess.WRITE)
		f.store_string(JSON.stringify(results,"  "))
	facility.queue_free()
	await process_frame
	quit(int(failures>0))
