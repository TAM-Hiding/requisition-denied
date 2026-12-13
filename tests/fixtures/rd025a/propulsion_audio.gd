extends SceneTree
## Isolate the piloted probe's stereo propulsion at each real remote camera.
## Run at real time with the Dummy audio driver. Argument is a WAV directory.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var output := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	root.audio_listener_enable_3d = true
	var probe: ObservationProbe = facility.scrap_supply.dispense_probe()
	var hall: Node3D = facility.get_node("EngineeringTestHall")
	probe.global_position = hall.to_global(Vector3(2, 2, 10))
	facility.fastening.sync_body_transform(probe)
	var remote: ProbeRemote = facility.get_node("InteractionUI").probe_remote
	if not remote.start(probe):
		push_error("Pilot connection failed")
		quit(1)
		return
	var actor: OtisController = facility.get_node("Otis")
	actor.global_position = hall.to_global(Vector3(1, 0.1, 10))
	var mixer: FacilitySound = facility.get_node("FacilityAudio")
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, &"PropulsionReview")
	AudioServer.set_bus_send(index, &"Machinery")
	AudioServer.add_bus_effect(index, recorder)
	await create_timer(0.45).timeout
	var voice: AudioStreamPlayer3D = mixer._loops[FacilitySound._key(probe, &"probe_hover")].voice
	if voice.bus != &"Machinery":
		push_error("Unexpected live propulsion routing")
		quit(1)
		return
	voice.bus = &"PropulsionReview"
	for view in ["onboard", "external"]:
		if view == "external":
			var event := InputEventKey.new()
			event.physical_keycode = KEY_C
			event.pressed = true
			remote.route(event)
		await create_timer(0.4).timeout
		var distance := remote.camera.global_position.distance_to(probe.global_position)
		recorder.set_recording_active(true)
		await create_timer(1.8).timeout
		recorder.set_recording_active(false)
		var recording := recorder.get_recording()
		if not remote.camera.is_current() or recording == null or recording.save_to_wav(output.path_join(view+".wav")) != OK:
			push_error("Camera or stereo capture failed for " + view)
			quit(1)
			return
		print("OP/01 ", view, " distance_m=", distance, " source_db=", voice.volume_db)
	remote.finish()
	AudioServer.remove_bus(index)
	facility.queue_free()
	await process_frame
	quit()
