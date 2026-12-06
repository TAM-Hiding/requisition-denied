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
	probe.rng.seed = 18
	probe.transmission.connect(func(line: String) -> void: lines.append(line))
	var otis := probe.actor
	var socket := otis.equipment.workshop.thigh_socket
	var tool := facility.equipment_bench.registry[WorkshopEquipmentBench.UNI] as FasteningTool
	check(probe.collision_layer == AuroraProbe.SENSOR_LAYER and probe.collision_mask == 0, "Only interaction rays see the flight body")
	check(probe.query_actions().has(&"follow_me") and not probe.query_actions().has(&"pick_up"), "Probe exposes contextual flight commands")
	await physics_frame
	check(probe.target_name == "equipment bench" and probe.behavior != "Follow", "Direct Hall arrival preserves opening activity")
	var start := probe.global_position
	for tick in 90:
		await physics_frame
	check(probe.global_position.distance_to(start) > 0.08 and probe.flight_velocity.length() < 2, "Independent approach accelerates smoothly")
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
	await moving_load(facility, probe)
	facility.queue_free()
	await process_frame
	await check_legacy_save()
	print("RD-018 Aurora and chassis: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func moving_load(facility: Node3D, probe: AuroraProbe) -> void:
	var center := Vector3(1.4, 2.2, 12.4)
	probe.global_position = center
	probe.flight_velocity = Vector3.ZERO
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
