extends "res://tests/validate_vehicle_obstacles.gd"

func motion(dx: float) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(dx, 0)
	if DisplayServer.get_name() == "headless":
		op.steer_mouse(event.relative)
	else:
		root.push_input(event, true)

func run() -> void:
	await new_cart()
	if rig.ok:
		check(op.mount(rig.seat, true).is_empty(), "Mount physical reference cart")
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		var angle := cluster.global_rotation.y
		motion(270)
		await frames(4)
		check(facility.vehicle_drive.configuration(cluster).yaw > .15, "Mouse-right requests powered yaw")
		await frames(75)
		var turned := angle_difference(angle, cluster.global_rotation.y)
		check(turned < -.06, "Wheel forces turn the seated chassis toward the mouse")
		var middle := InputEventMouseButton.new()
		middle.button_index = MOUSE_BUTTON_MIDDLE
		middle.pressed = true
		root.push_input(middle, true)
		var prior := op.look.x
		motion(90)
		await frames(3)
		check(absf(op.look.x-prior) > .04 and is_zero_approx(facility.vehicle_drive.configuration(cluster).yaw), "Held middle mouse permits independent look")
		middle.pressed = false
		root.push_input(middle, true)
		actor.placement.mechanical_settings.values.controls.vehicle_mouse_yaw = false
		motion(-120)
		await frames(3)
		check(absf(op.look.x) > .04 and is_zero_approx(facility.vehicle_drive.configuration(cluster).yaw), "Keyboard steering profile keeps mouse look independent")
		key(KEY_Q,true)
		await frames(2)
		check(facility.vehicle_drive.configuration(cluster).yaw < -.9, "Q steers in keyboard mode")
		key(KEY_Q,false)
		print("RD-024 seated wheel rotation %.3f radians" % turned)
	await finish_cart()
	await alternating_route()
	print("RD-024 vehicle handling: %d checks, %d failures" % [checks,failures])
	quit(int(failures > 0))

func alternating_route() -> void:
	await new_cart()
	var start := cluster.global_position
	var goal := Vector3(start.x,0,start.z + 12.0)
	impact = false
	for offset: Vector3 in [Vector3(2.35,.00635,3.1), Vector3(-2.35,.00635,7.8)]:
		var part := article("industrial_flat_20ft", Vector3(start.x,0,start.z)+offset)
		var solver := facility.fastening.physics_root(part) as RigidBody3D
		solver.contact_monitor = true
		solver.max_contacts_reported = 12
		solver.body_entered.connect(func(other: Node) -> void:
			if other == chassis: impact = true)
	await frames(30)
	op.assign(cluster,"go",goal)
	var initial_angle := cluster.global_rotation.y
	var max_turn := 0.0
	for tick in 3500:
		await physics_frame
		max_turn = maxf(max_turn, absf(angle_difference(initial_angle, cluster.global_rotation.y)))
		if op.assignments[cluster].status == "Destination reached": break
	var distance := cluster.global_position.slide(Vector3.UP).distance_to(goal)
	print("RD-024 alternating stock: %.3f m remaining, %.3f rad heading change, contact %s; %s" % [distance,max_turn,impact,op.assignments[cluster].status])
	check(not impact and distance < .65, "Alternate stock ends are passed without contact")
	check(max_turn > .12, "Autonomous vehicle physically changes heading")
	await finish_cart()
