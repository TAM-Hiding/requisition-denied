extends "res://tests/validate_engineering_hall.gd"
## Check all four production runs independently of the collision shape list.
## Positions and bar spacing here are taken from the visible steel in the Hall.

func run() -> void:
	var capture := OS.has_environment("RD_CAPTURE") and DisplayServer.get_name() != "headless"
	if capture:
		RenderingServer.render_loop_enabled = false
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.set("chassis_seed", 14)
	root.add_child(facility)
	current_scene = facility
	otis = facility.get_node("Otis")
	hall = facility.get_node("EngineeringTestHall")
	await frames(8)
	var guards := hall.get_node("Mezzanine").find_children("GuardCollision*", "StaticBody3D", false, false)
	check(guards.size() == 4, "Two deck runs and both stair guards exist")
	for guard: StaticBody3D in guards:
		var id := WorldEntities.id_for(guard)
		check(WorldFixedAnchors.known(id) and WorldFixedAnchors.resolve(facility, id) == guard,
			"Save-addressable guard retained at " + id)
	var supply: ScrapSupply = facility.scrap_supply
	var opening := hall_point(-1.447, 4.185, 19)
	var probe := supply.create_article(ObservationProbe.recipe(), supply.next_id,
		Transform3D(Basis.IDENTITY, opening + Vector3.BACK * 0.65)) as ObservationProbe
	check(probe.launch(), "OP/01 launches above mezzanine deck")
	await frames(2)
	inspect_run(probe, Vector3(-9.144, 3.35, 19), Vector3(6.25, 3.35, 19), 9)
	inspect_run(probe, Vector3(8.05, 3.35, 19), Vector3(9.144, 3.35, 19), 1)
	for x: float in [6.25, 8.05]:
		inspect_run(probe, Vector3(x, 0, 12.6), Vector3(x, 3.35, 19), 4)
	probe.set_command(Vector3.FORWARD, true)
	await frames(75)
	check(probe.global_position.z < opening.z - 0.35 and absf(probe.global_position.y - opening.y) < 0.02,
		"OP/01 flies out through the upper opening")
	probe.queue_free()
	await frames(2)
	# Aurora has independent avoidance. Command thrust directly to exercise her
	# real 390 mm hull and hover controller through the 470 mm clear opening.
	var aurora: AuroraProbe = otis.survey_probe
	aurora.set_physics_process(false)
	aurora.global_position = opening + Vector3.FORWARD * 0.7
	aurora.linear_velocity = Vector3.ZERO
	aurora.attention = opening + Vector3.BACK * 2
	aurora.global_basis = Basis.looking_at(Vector3.BACK)
	aurora.angular_velocity = Vector3.ZERO
	aurora.commanded_velocity = Vector3.BACK
	await frames(64)
	if capture:
		var camera := Camera3D.new()
		facility.add_child(camera)
		camera.global_position = opening + Vector3(0.68, 0.055, 0.88)
		camera.look_at(opening)
		camera.fov = 41
		camera.current = true
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_webp("res://docs/rd030b34/aurora.webp", 0.9)
		RenderingServer.render_loop_enabled = false
	await frames(31)
	print("Aurora displacement from upper opening center (m) ", aurora.global_position - opening)
	check(aurora.global_position.z > opening.z + 0.3 and absf(aurora.global_position.y - opening.y) < 0.04,
		"Aurora crosses the mezzanine plane under her own thrust")
	await frames(60) # Let Aurora clear the deck approach.
	await reset_actor(hall_point(-1.447, DECK_HEIGHT + 0.03, 19.7))
	var impact := KinematicCollision3D.new()
	check(otis.test_move(otis.global_transform, Vector3.FORWARD, impact) and impact.get_collider() in guards,
		"The same opening stops Otis on a real member")
	facility.queue_free()
	await process_frame
	print("RD-030B.4 open guards  %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func inspect_run(probe: ObservationProbe, start: Vector3, end: Vector3, bays: int) -> void:
	var normal := (end - start).cross(Vector3.UP).normalized()
	for index in bays:
		# Sample inboard of the service pipes crossing the west bay center.
		var base := hall.to_global(start.lerp(end, (index + 0.70) / bays))
		for offset: float in [0.12, 0.345, 0.57, 0.835, 1.10]:
			var expected := offset in [0.12, 0.57, 1.10]
			var point := base + Vector3.UP * offset
			var pose := Transform3D(Basis.IDENTITY, point - normal * 0.16)
			var hit := KinematicCollision3D.new()
			var blocked := probe.test_move(pose, normal * 0.32, hit)
			check(blocked == expected and (not blocked or hit.get_collider().name.begins_with("GuardCollision")),
				"OP/01 sweep matches visible member or opening at %s" % point)
	# Some end posts touch the wall or another run. Check the material at
	# each center instead of starting a sweep inside the adjacent steel.
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.01
	query.shape = shape
	for index in bays + 1:
		var post := hall.to_global(start.lerp(end, float(index) / bays)) + Vector3.UP * 0.835
		query.transform = Transform3D(Basis.IDENTITY, post)
		var hits := hall.get_world_3d().direct_space_state.intersect_shape(query)
		check(hits.any(func(hit: Dictionary) -> bool: return hit.collider.name.begins_with("GuardCollision")),
			"Post remains solid at %s" % post)
