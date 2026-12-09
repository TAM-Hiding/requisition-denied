extends "res://tests/validate_industrial_lifts.gd"
## Lift and restore the production reference vehicle through its real pad-eyes.

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	hall = facility.get_node("EngineeringTestHall")
	crane = facility.overhead_crane
	var cart := VehicleReference.build(facility.scrap_supply)
	check(cart.ok, "The workshop can fabricate the reference frame: " + str(cart.get("error","")))
	if not cart.ok:
		quit(1)
		return
	await frames(90)
	var left: VehicleModule = cart.eyes[0]
	var right: VehicleModule = cart.eyes[1]
	var body := left.assembly_root() as RigidBody3D
	var start := body.global_position
	var names := [WorldEntities.id_for(left), WorldEntities.id_for(right)]
	for eye: VehicleModule in [left, right]:
		var marker := BridgeCrane.eye_marker(eye)
		var cast := PhysicsRayQueryParameters3D.create(eye.to_global(Vector3(0.052,0.55,-0.035)),
			eye.to_global(Vector3(0.052,-0.04,-0.035)), 1)
		var hit := body.get_world_3d().direct_space_state.intersect_ray(cast)
		check(not hit.is_empty() and FasteningSystem.logical_body(hit.collider,hit.shape) == eye,
			"Compound hit identifies the clicked physical lifting eye")
		check(marker != null and marker.position.is_equal_approx(eye.eye_point)
			and is_equal_approx(BridgeCrane.leg_capacity(eye),1500.0*9.80665), "The rated eye supplies its bore-center pickup")
	var center := BridgeCrane.eye_marker(left).global_position.lerp(BridgeCrane.eye_marker(right).global_position, 0.5)
	await stage_empty_hook(center)
	var issue := crane.attach_load(left,left.global_position,right,right.global_position)
	check(issue.is_empty(), "Surface selection snaps both pad-eyes to the actual apertures: " + issue)
	if not issue.is_empty():
		quit(1)
		return
	var rig := crane.rigging
	check(rig.load_point().distance_to(BridgeCrane.eye_marker(left).global_position) < 0.001
		and body.to_global(rig.second_local).distance_to(BridgeCrane.eye_marker(right).global_position) < 0.001,
		"Both forces originate inside the installed apertures")
	crane.adjust_hook_steps(15.0, false)
	await frames(265)
	var drive: VehicleDrive = facility.vehicle_drive
	for tick in 24:
		drive.command(cart.cluster,Vector2.UP,0)
		await physics_frame
	var operating := drive.configuration(cart.cluster)
	check(operating.grounded == 0 and is_zero_approx(operating.applied_n), "Suspended wheel commands produce no traction")
	var rise := body.global_position.y - start.y
	print("Cart mass %.1f kg rise %.3f m A/B %.1f/%.1f N wheel contacts %d" %
		[body.mass,rise,rig.first_tension_n,rig.second_tension_n,operating.grounded])
	check(rise > 0.9 and rig.first_tension_n > 10 and rig.second_tension_n > 10,
		"Two loaded legs raise a complete fabricated vehicle")
	await capture_photo(body, Vector3(1.02,1.18,-2.62), Vector3.UP*0.29, "vehicle-bridle")
	await capture_photo(left, Vector3(-0.28,0.18,0.31), Vector3.UP*0.09, "lifting-eye")
	var saved := WorldPersistence.capture(facility)
	check(saved.ok, "Suspended vehicle captures through the normal checkpoint: " + str(saved.get("error","")))
	if saved.ok:
		var data: Dictionary = JSON.parse_string(JSON.stringify(saved.data,"",false,true))
		issue = WorldPersistence.validate(data)
		check(issue.is_empty(), "World validates all saved members, bolts and both sling legs: " + issue)
		if issue.is_empty():
			var before := body.global_transform
			var speed := body.linear_velocity
			var paid := Vector2(rig.length_m,rig.second_length_m)
			facility.free()
			await process_frame
			facility = preload("res://scenes/facility.tscn").instantiate()
			facility.pending_world = data
			root.add_child(facility)
			current_scene = facility
			issue = await facility.world_restored
			check(issue.is_empty(),"A fresh world restores the suspended vehicle: " + issue)
			if issue.is_empty():
				crane = facility.overhead_crane
				rig = crane.rigging
				check(WorldEntities.id_for(crane._rig_target.get_ref()) == names[0] and WorldEntities.id_for(crane._second_target.get_ref()) == names[1]
					and paid.is_equal_approx(Vector2(rig.length_m,rig.second_length_m)), "Different eyes and original paid lengths survive restoration")
				check(rig.load_body.global_transform.is_equal_approx(before) and rig.load_body.linear_velocity.is_equal_approx(speed),
					"Restoration preserves the suspended cart's pose and momentum")
				await frames(60)
				check(rig.is_attached() and rig.first_tension_n > 10 and rig.second_tension_n > 10
					and rig.load_body.global_position.distance_to(before.origin) < 0.10,"Restored load stays suspended on both eyes")
	facility.free()
	await process_frame
	print("RD-022 vehicle sling: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func capture_photo(subject: Node3D, offset: Vector3, target: Vector3, label: String) -> void:
	var output := OS.get_environment("RD_BRIDLE_EVIDENCE")
	if output.is_empty() or DisplayServer.get_name() == "headless":
		return
	var ui := facility.get_node("InteractionUI") as CanvasLayer
	ui.hide()
	var cam := Camera3D.new()
	facility.add_child(cam)
	cam.near = 0.018
	cam.fov = 47
	cam.global_position = subject.global_position + offset
	cam.look_at(subject.global_position + target)
	cam.make_current()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(output.path_join(label+".webp"),false,0.90)
	cam.queue_free()
	ui.show()
