extends SceneTree

var checks := 0
var failures := 0
var lines: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	facility.enter_at_hall = true
	root.add_child(facility)
	current_scene = facility
	var probe: AuroraProbe = facility.aurora
	var housing := probe.chassis.optic
	var window := probe.chassis.lens
	check(window.get_parent() == housing and window.material_override == FacilityPalette.get_surface("sky_lens")
		and window.scale.x > 0.11 and housing.get_children().back() == window,
		"The articulated instrument presents a single broad sky-blue window")
	probe.rng.seed = 18
	probe.transmission.connect(func(line: String) -> void: lines.append(line))
	var otis := probe.actor
	var socket := otis.equipment.workshop.thigh_socket
	var tool := facility.equipment_bench.registry[WorkshopEquipmentBench.UNI] as FasteningTool
	check(probe.collision_layer == (AuroraProbe.SENSOR_LAYER | AuroraProbe.PHYSICAL_MASK) and probe.collision_mask == AuroraProbe.PHYSICAL_MASK and not probe.freeze, "Flight hull participates in physical collision and contextual targeting")
	check(probe.query_actions().has(&"follow_me") and not probe.query_actions().has(&"pick_up"), "Probe exposes contextual flight commands")
	await physics_frame
	check(probe.target_name == "equipment bench" and probe.behavior != "Follow", "Direct Hall arrival preserves opening activity")
	var start := probe.global_position
	for tick in 90:
		await physics_frame
	check(probe.global_position.distance_to(start) > 0.08 and probe.linear_velocity.length() < 2, "Independent approach accelerates smoothly")
	probe.command(&"wait_here")
	var wait_at := probe.desired_position
	facility.activity.emit("break", probe.global_position)
	for tick in 240:
		await physics_frame
	check(probe.waiting and probe.global_position.distance_to(wait_at) < 0.45 and probe.target_name == "assigned station", "Wait holds station and ignores distractions")
	probe.command(&"follow_me")
	probe.speech_at = 0
	facility.activity.emit("break", probe.global_position)
	check(probe.recent_event == "break" and probe.target_name == "sheared fastener" and lines.size() == 1, "Nearby failure attracts attention and produces one transmission")
	facility.activity.emit("hammer", probe.global_position)
	facility.activity.emit("hammer", probe.global_position)
	probe.speak("return")
	check(probe.target_name == "sheared fastener" and lines.size() == 1, "Lower priority events and repeat speech are suppressed")
	var camera_offset := Vector3(0, 0.05, 3.7)
	otis.global_position = camera_offset
	probe.command(&"follow_me")
	var crossed := false
	var largest_step := 0.0
	for tick in 2400:
		var before := probe.global_position
		await physics_frame
		largest_step = maxf(largest_step, before.distance_to(probe.global_position))
		if probe.global_position.z < 5.6:
			crossed = true
			break
	check(crossed and largest_step < 0.05, "Follows through personnel doorway without warping")
	check(otis.equipment.held_item() == null and socket.storage.contains(tool), "Socket starts loaded with original Hall tool")
	var loads := otis.carrying_loads().equipped as float
	check(otis.equipment.workshop.choose(2).is_empty() and otis.equipment.held_item() == tool and is_equal_approx(loads, otis.carrying_loads().equipped), "Beltless draw conserves mass")
	check(otis.equipment.workshop.choose(2).is_empty() and tool.storage_owner == socket.storage, "Stowing restores same tool to chassis")
	check(otis.equipment.workshop.assign(8, socket).is_empty() and otis.equipment.workshop.choose(8).is_empty(), "Beltless socket accepts custom binding")
	await physical_recovery(facility, probe)
	await moving_load(facility, probe)
	await tool_rays(facility, probe)
	var step := 1.0 / Engine.physics_ticks_per_second
	var partial := probe.player_contact_force_n * step * 0.7
	probe.contact_with_otis(Vector3.DOWN * partial, probe.global_position, step)
	probe.contact_with_otis(Vector3.RIGHT * partial, probe.global_position, step)
	check(is_equal_approx(probe.last_player_impulse, probe.player_contact_force_n * step), "Floor and side contacts share one force budget for the physics step")
	await land_on_probe(probe)
	facility.queue_free()
	await process_frame
	await check_legacy_save()
	print("RD-018 Aurora and chassis: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func land_on_probe(probe: AuroraProbe) -> void:
	var center := Vector3(-0.5, 1.35, 10.5)
	probe.global_transform = Transform3D(Basis.IDENTITY, center)
	probe.linear_velocity = Vector3.ZERO
	probe.angular_velocity = Vector3.ZERO
	probe.command(&"wait_here")
	await physics_frame
	await physics_frame
	var otis := probe.actor
	otis.global_position = center + Vector3.UP * 1.25
	otis.velocity = Vector3.DOWN * 0.2
	var touched := false
	var reached_deck := false
	for frame in 480:
		await physics_frame
		touched = touched or otis.standing_on_probe()
		if touched and otis.is_on_floor() and otis.global_position.y < 0.05:
			reached_deck = true
			break
	check(touched and reached_deck, "A hands-off centered landing makes the probe yield and lets Otis reach the deck")

func physical_recovery(facility: Node3D, probe: AuroraProbe) -> void:
	var start := Vector3(1.4, 2.2, 12.4)
	probe.global_position = start
	probe.linear_velocity = Vector3.ZERO
	probe.command(&"wait_here")
	for tick in 180:
		await physics_frame
	var drift := probe.global_position.distance_to(start)
	var hover_force := probe.thrust.length()
	check(drift < 0.08 and absf(hover_force - probe.mass * 9.8) < 1.0, "Hover holds altitude with measured weight compensation")
	probe.apply_impulse(Vector3.RIGHT * 3.8, Vector3.UP * 0.11)
	var peak_displacement := 0.0
	var peak_tilt := 0.0
	var peak_force := 0.0
	var peak_torque := 0.0
	for tick in 360:
		await physics_frame
		peak_displacement = maxf(peak_displacement, probe.global_position.distance_to(start))
		peak_tilt = maxf(peak_tilt, probe.global_basis.y.angle_to(Vector3.UP))
		peak_force = maxf(peak_force, probe.thrust.length())
		peak_torque = maxf(peak_torque, probe.stabilization_torque.length())
	check(peak_displacement > 0.12 and peak_tilt > 0.15 and peak_tilt < deg_to_rad(80), "An off-center impulse displaces and tilts the chassis without overturning it")
	check(probe.global_position.distance_to(start) < 0.15 and probe.global_basis.y.angle_to(Vector3.UP) < 0.05, "Finite stabilization restores station and upright orientation")
	check(peak_force <= probe.max_thrust_n + 0.001 and peak_torque <= probe.max_torque_nm + 0.001, "Linear and rotational controllers respect the propulsion envelopes")
	print("Aurora hover drift %.3f m at %.2f N. Impulse displacement %.3f m, tilt %.1f deg, peak %.2f N and %.3f Nm." % [drift, hover_force, peak_displacement, rad_to_deg(peak_tilt), peak_force, peak_torque])

	# Deliberate, close-range contact leaves too little time for ordinary avoidance.
	for test_mass: float in [0.8, 600.0]:
		var body := RigidBody3D.new()
		body.mass = test_mass
		body.gravity_scale = 0
		body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
		body.linear_damp = 0
		var hull := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = 0.20
		hull.shape = shape
		body.add_child(hull)
		body.position = probe.global_position + Vector3.LEFT * 0.48
		body.linear_velocity = Vector3.RIGHT * 1.65
		facility.add_child(body)
		var touched := false
		var probe_speed := 0.0
		var maximum_body_speed := 0.0
		for tick in 32:
			await physics_frame
			touched = touched or probe.get_colliding_bodies().has(body)
			probe_speed = maxf(probe_speed, probe.linear_velocity.length())
			maximum_body_speed = maxf(maximum_body_speed, body.linear_velocity.length())
		check(touched and probe_speed > 0.1, "Physical contact transfers momentum from %.1f kg body" % test_mass)
		check(maximum_body_speed < 2.1, "Collision does not launch %.1f kg stock" % test_mass)
		if test_mass < 1.0:
			check(body.linear_velocity.x < 1.45, "Lightweight colliding bodies exchange momentum in both directions")
		else:
			check(body.linear_velocity.x > 1.55 and absf(body.linear_velocity.y) < 0.04, "Probe cannot arrest or lift heavy moving stock")
		print("Aurora %.1f kg contact: touched=%s, maximum probe speed %.2f m/s, final stock velocity %s." % [test_mass, touched, probe_speed, body.linear_velocity])
		body.queue_free()
		for tick in 240:
			await physics_frame

func moving_load(facility: Node3D, probe: AuroraProbe) -> void:
	var center := Vector3(1.4, 2.2, 12.4)
	probe.global_position = center
	probe.linear_velocity = Vector3.ZERO
	probe.command(&"wait_here")
	var load_body := RigidBody3D.new()
	load_body.mass = 60
	load_body.gravity_scale = 0
	load_body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	load_body.linear_damp = 0
	var hull := CollisionShape3D.new()
	hull.shape = BoxShape3D.new()
	hull.shape.size = Vector3(0.60, 0.70, 0.60)
	load_body.add_child(hull)
	facility.add_child(load_body)
	load_body.global_position = center + Vector3.LEFT * 1.6
	load_body.linear_velocity = Vector3.RIGHT * 0.65
	var closest := INF
	for frame in 300:
		await physics_frame
		closest = minf(closest, probe.global_position.distance_to(load_body.global_position))
	check(closest > 0.6 and load_body.linear_velocity.is_equal_approx(Vector3.RIGHT * 0.65), "Hovering probe gives way to traveling load without applying impulse")
	load_body.queue_free()
	for frame in 480:
		await physics_frame
	check(probe.waiting and probe.desired_position == center and probe.global_position.distance_to(center) < 0.25, "Returns to commanded wait station after load clears")

func tool_rays(facility: Node3D, probe: AuroraProbe) -> void:
	var otis := probe.actor
	var eye := otis.camera.global_position
	var forward := -otis.camera.global_basis.z
	var target := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.6, 0.6, 0.04)
	slab.shape = shape
	target.add_child(slab)
	facility.add_child(target)
	target.global_position = eye + forward * 1.4
	probe.global_position = eye + forward * 0.8
	probe.linear_velocity = Vector3.ZERO
	await physics_frame
	await physics_frame
	check(otis.target_hit().get("collider") == probe and otis.target_hit(false).get("collider") == target, "Context sees Aurora and service rays reach the same work surface beyond her")
	check(facility.fastening.probe(eye, forward, 3, otis).get("a") == target, "Uni-Bolt probing reaches the workpiece behind the physical probe")
	target.queue_free()

func check_legacy_save() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	facility.resume_equipment_checkpoint = true
	facility.equipment_checkpoint_path = "res://tests/fixtures/rd017-loaded-holster.json"
	root.add_child(facility)
	current_scene = facility
	for frame in 5:
		await physics_frame
	var bench: WorkshopEquipmentBench = facility.equipment_bench
	var workshop := bench.equipment.workshop
	var uni := bench.registry[bench.UNI] as FasteningTool
	check(workshop.thigh_socket.storage.items() == [uni] and not bench.packed_belt.mounts.has(workshop.thigh_socket), "Legacy bagged holster migrates once with original tool")
	check(uni.grade_index == 2 and workshop.bindings.get(7) == bench.UNI_HOLSTER and not workshop.bindings.has(2), "Legacy ammunition configuration and custom binding survive")
	var bag := bench.equipment.container.items()
	check(bag.size() == 2 and bag[0].definition.object_id == &"RD016-GAUGE" and bag[1].definition.object_id == &"RD016-SPARE1", "Later bag slots shift after legacy holster migration")
	facility.queue_free()
	await process_frame
