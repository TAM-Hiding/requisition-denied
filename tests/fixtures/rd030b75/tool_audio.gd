extends "res://tests/validate_universal_fastening.gd"
## Optional real-time recording. Isolated from the validation suite so
## offline fixed-fps tests do not depend on audio scheduling.

var recording := AudioEffectRecord.new()
var clock := 0
func run() -> void:
	Engine.max_fps = 60
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready: await physics_frame
	system = facility.fastening
	actor = facility.get_node("Otis")
	tool = facility.make_uni_bolt(&"DRIVER-DEMO","DemoTool",facility,Vector3(3.1,1.35,3.3),true)
	tool.freeze = true
	await frames(36)
	var mixer := FacilitySound.for_source(tool)
	mixer.cue_started.connect(func(cue,source,voice):
		if source==tool:
			print("SOUND ",Time.get_ticks_msec()-clock," ",cue," ",voice.volume_db))
	mixer._random.seed = 751
	var panel := piece("DemoPanel",Vector3(3.3,1.4,4.38),Vector3(.4,.4,.04))
	piece("DemoSupport",Vector3(3.3,1.4,4.46),Vector3(.4,.4,.10))
	actor.global_position = Vector3(3.3,.02,2.65)
	actor.camera.look_at(panel.global_position)
	tool.global_transform = Transform3D(Basis(Vector3.UP,PI),Vector3(3.1,1.35,3.30))
	await frames(12)
	var bus := AudioServer.get_bus_index(&"Equipment")
	AudioServer.add_bus_effect(bus,recording)
	recording.set_recording_active(true)
	clock = Time.get_ticks_msec()
	var from := Vector3(3.3,1.4,3.3)
	var before := tool.rounds.duplicate()
	for i in 6:
		if i%2==0:
			tool.removing = false
			var status := tool.fire_ray(from,Vector3.BACK,actor)
			check(status.begins_with("INSTALLED"),status)
			print("Tool ",status)
		else:
			tool.removing = true
			var result := tool.fire_ray(from,Vector3.BACK,actor)
			check(result.begins_with("RECOVERED") and tool.rounds.back()==before.back(),result)
			print("Tool ",result)
		if i==0:
			await frames(54)
		elif i==1:
			await frames(48)
			tool.removing = false
			tool.fire_ray(Vector3(0,2.7,2.9),Vector3.UP,actor)
			await frames(32)
			tool.rounds.clear()
			tool.fire_ray(from,Vector3.BACK,actor)
			tool.rounds.assign(before)
			await frames(44)
		else:
			await frames(8)
	await frames(40)
	recording.set_recording_active(false)
	var wav := recording.get_recording()
	var out := OS.get_environment("TOOL_AUDIO")
	if out.is_empty(): out = "user://driver75.wav"
	check(wav.get_length()>3. and wav.save_to_wav(out)==OK,"Save equipment recording")
	print("Equipment audio ",wav.get_length()," s · ",out)
	AudioServer.remove_bus_effect(bus,AudioServer.get_bus_effect_count(bus)-1)
	facility.queue_free()
	await process_frame
	quit(int(failures>0))
