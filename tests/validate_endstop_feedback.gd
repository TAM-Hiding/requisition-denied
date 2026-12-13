extends "res://tests/validate_bridge_crane.gd"

var cues: Array[Vector3] = []
var contacts: Array[float] = []

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	crane = facility.overhead_crane
	var actor := facility.get_node("Otis") as OtisController
	var settings := actor.placement.mechanical_settings
	var feedback := crane.get_node("EndstopFeedback") as CraneEndstopFeedback
	crane.endstop_contact.connect(func(_axis: StringName, speed: float): contacts.append(speed))
	var mix := facility.get_node("FacilityAudio") as FacilitySound
	mix.cue_started.connect(func(cue: StringName, source: Node3D, voice: AudioStreamPlayer3D):
		if cue == &"endstop" and source == crane and voice.bus == &"Machinery":
			cues.append(voice.global_position))
	var panel: MechanicalSettingsPanel = facility.terminal_session.screen_ui.settings_panel
	var field: SpinBox = panel.fields["crane_shake_percent"][1]
	field.value = 40.0
	var path := "user://crane-feedback-%d.json" % OS.get_process_id()
	var loaded := MechanicalInteractionSettings.new()
	check(settings.save_file(path).is_empty() and loaded.load_file(path).is_empty()
		and loaded.values.controls.crane_shake_percent == 40.0,"Visuals slider survives a settings save/reload")
	DirAccess.remove_absolute(path)
	var old := loaded.values.duplicate(true)
	old.controls.erase("crane_shake_percent")
	check(loaded.apply(old).is_empty() and loaded.values.controls.crane_shake_percent == 75,"Older settings receive the new default")
	var actor_location := crane.to_global(Vector3(crane.trolley.upper-1.5,0.01,7.5))
	actor.global_position = actor_location
	var target_board := StaticBody3D.new()
	var board_shape := BoxShape3D.new()
	board_shape.size = Vector3(1.4,2.3,0.08)
	var collider := CollisionShape3D.new()
	collider.shape = board_shape
	target_board.add_child(collider)
	facility.add_child(target_board)
	target_board.global_position = actor_location+Vector3(0,1.20,-1.65)
	actor.rotation = Vector3.ZERO
	actor.camera.rotation = Vector3.ZERO
	await reset_hook(crane.trolley.upper-0.11,8.0,5.75)
	crane.set_controls(1.0,0.0,true)
	await advance(1.8)
	check(contacts.size() == 1 and absf(contacts[0]) < crane.trolley_impact_speed and cues.is_empty()
		and not feedback.is_processing() and crane.maintenance.impact_count == 0,"Gentle approach reaches an actual stop quietly")
	crane.clear_controls()
	field.value = 100.0
	for outside: bool in [false,true]:
		actor.view_camera.third_person = outside
		actor.view_camera.restore_view()
		await reset_hook(crane.trolley.upper-1.4,8.0,5.75)
		await advance(0.5)
		var actual_camera := actor.get_viewport().get_camera_3d()
		var expected := actual_camera.global_transform
		var gaze := actor.camera.global_transform
		var target := actor.target_hit()
		var old_count := crane.maintenance.impact_count
		var count := contacts.size()
		crane.set_controls(1.0,0.0,false)
		for frame in 200:
			await physics_frame
			if contacts.size() > count:
				break
		feedback._process(0.012)
		var hit := actor.target_hit()
		check(feedback._screen.visible and absf(float(feedback._shader.get_shader_parameter("roll"))) > 0.0001,
			"Substantial stop pulses in the selected camera view")
		check(gaze.is_equal_approx(actor.camera.global_transform) and expected.origin.distance_to(actual_camera.global_position) < 0.002
			and expected.basis.get_rotation_quaternion().angle_to(actual_camera.global_basis.get_rotation_quaternion()) < 0.001
			and target.get("collider") == target_board and hit.get("collider") == target_board,"Physical view pose and target survive the visible roll")
		check(crane.maintenance.impact_count == old_count+1 and crane._trolley_demand == 1.0,"Existing counter and held remote input remain authoritative")
		await advance(0.6)
		check(not feedback._screen.visible and not feedback.is_processing() and contacts.size() == count+1,"Feedback ends at identity; held control never repeats it")
		crane.clear_controls()
	check(cues.size() == 2 and cues.back().distance_to(crane.to_global(Vector3(crane.trolley.upper+0.16,crane.rail_height,8.0))) < 0.02,
		"Trolley buffer emits one localized machinery impact per high-speed arrival")
	field.value = 0.0
	await reset_hook(0.0,crane.bridge.upper-1.9,5.75)
	crane.set_controls(0.0,1.0,false)
	await advance(3.0)
	check(contacts.size() == 4 and cues.size() == 3 and not feedback._screen.visible and not feedback.is_processing(),
		"Zero intensity suppresses the camera pulse and preserves real bridge impact audio")
	check(absf(crane.to_local(cues.back()).z-(crane.bridge.upper+0.60)) < 0.02 if not cues.is_empty() else false,
		"Bridge impact originates at the struck run end")
	facility.queue_free()
	await process_frame
	print("RD-021 endstop feedback: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
