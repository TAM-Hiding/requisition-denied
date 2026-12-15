extends "res://tests/fixtures/rd025/grip_cleanup.gd"

func run() -> void:
	if OS.has_environment("RD_CAPTURE"): RenderingServer.render_loop_enabled = false
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 42
	root.add_child(facility)
	current_scene = facility
	actor = facility.get_node("Otis")
	hall = facility.get_node("EngineeringTestHall")
	grip = actor.physical_grip
	ui = facility.get_node("InteractionUI")
	rig = actor.get_node("ICF01_Wayfarer")
	if DisplayServer.get_name() == "headless":
		actor.remove_child(actor.locomotion)
		actor.locomotion.free()
		actor.locomotion = HeadlessLocomotion.new()
		actor.add_child(actor.locomotion)
	await frames(16)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.application_focused = true
	var target := hall.to_global(Vector3(.55,hall.deck_height+hall.GUARD_HEIGHT,hall.deck_front))
	stand_over(target + Vector3(0,-1.96,-.48))
	actor.rotation.y = PI
	await frames(2)
	check(start_grip(target), "G catches the exposed deck rail from outside")
	if grip.active:
		await frames(80)
		actor.camera.look_at(grip.anchor())
		await inspect("inside")
		actor.view_camera.third_person = true
		actor.view_camera.set_orbiting(true)
		actor.view_camera.orbit_angle = -2.26
		actor.view_camera.orbit_distance = 2.55
		await frames(12)
		await inspect("outside")
		actor.locomotion.try_turn(PI)
		await frames(40)
		await inspect("turned")
		actor.locomotion.try_turn(-PI)
		await frames(40)
		var start: Vector3 = actor.global_position
		Input.action_press("locomotion_sprint")
		Input.action_press("move_right")
		var left := 0
		var right := 0
		var both := 0
		for tick in 110:
			var a: Vector3 = grip.hand_point(-1)
			var b: Vector3 = grip.hand_point(1)
			await physics_frame
			var da := a.distance_to(grip.hand_point(-1))
			var db := b.distance_to(grip.hand_point(1))
			if da > .0001 and db > .0001: both += 1
			elif da > .0001: left += 1
			elif db > .0001: right += 1
		Input.action_release("move_right")
		Input.action_release("locomotion_sprint")
		await frames(40)
		print("travel ", start-actor.global_position, " single hand ticks ",left," ",right," simultaneous ",both)
		check(grip.active and left > 10 and right > 10 and both == 0,"Alternating placements with continuous support")
		check(start.x-actor.global_position.x > .16,"Body follows both hands")
		await inspect("after")
		key_tap(KEY_ESCAPE)
	facility.queue_free()
	await frames(2)
	print("RD-030B.4 hands: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func inspect(label: String) -> void:
	for limb in rig.limbs:
		var hand: Node3D = limb.hand
		var marker: Node3D = hand.get_node("PrimaryGrip")
		var gap := marker.global_position.distance_to(grip.hand_point(limb.side))
		print(label," palm gap ", gap," shoulder offset ",grip.hand_point(limb.side)-limb.shoulder.global_position," fingers ",-hand.global_basis.y)
		check((limb.shoulder.global_position.x - actor.global_position.x) * limb.side < 0, "Shoulders retain hand order")
		check(hand.get_node("MiddleMiddle").visible, "Knuckles hook over the upper edge")
		check(grip.active and gap < .015, "Palm seated against rail")
		check(hand.global_basis.z.dot(grip.surface_normal()) > .95 and -hand.global_basis.y.y > .9, "Fingers up and palms inward")
	if OS.has_environment("RD_CAPTURE") and label in ["inside","outside"]:
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		check(img.save_webp("res://docs/rd030b34/grip-" + label + ".webp",true,.92) == OK,"Captured pose")
		RenderingServer.render_loop_enabled = false
