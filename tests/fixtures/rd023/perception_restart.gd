extends SceneTree

var tests := 0
var failed := 0
var world: Node3D
var probe: AuroraProbe
var sense: AuroraPerception
var seen: Array[Dictionary] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	tests += 1
	if not ok:
		failed += 1
		push_error(label)

func run() -> void:
	var stage := OS.get_cmdline_user_args()[0]
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene = menu
	if stage in ["continue", "legacy"]:
		menu.continue_world(WorldPersistence.PATH)
	else:
		menu.start(true, false)
	for tick in 300:
		await physics_frame
		if current_scene != menu and current_scene != null and current_scene.get("world_ready"):
			break
	world = current_scene as Node3D
	if world == null:
		check(false, "Facility failed to enter " + stage)
	else:
		probe = world.aurora
		sense = probe.cognition.perception
		sense.opportunity.connect(func(event: Dictionary) -> void: seen.append(event))
		match stage:
			"save": await save_stage()
			"continue": await restore_stage()
			"legacy", "new":
				check(sense.memories.is_empty(), stage + " has empty world-local memory")
				check(probe.cognition.recent.is_empty(), stage + " has no prior dialogue")
	print("RD-023 memory ", stage, ": ", tests, " checks, ", failed, " failures")
	quit(1 if failed else 0)

func face(point: Vector3) -> void:
	probe.global_transform = Transform3D(Basis.IDENTITY, point + Vector3(0, 1.4, 1.6)).looking_at(point)
	probe.linear_velocity = Vector3.ZERO
	probe.angular_velocity = Vector3.ZERO
	world.fastening.sync_body_transform(probe)

func events(kind: String) -> Array:
	return seen.filter(func(row: Dictionary) -> bool: return row.category == kind)

func save_stage() -> void:
	var supply: ScrapSupply = world.scrap_supply
	var pad := supply.industrial_delivery_hall.to_global(ScrapSupply.INDUSTRIAL_PAD)
	face(pad)
	var slot := supply.vehicle_catalog.find_custom(func(row: Dictionary) -> bool: return row.kind == "wheel")
	var order := supply.request_delivery(slot, 1, "single", true)
	check(order.ok, "Wheel delivered through the actual stock terminal path")
	if not order.ok: return
	var wheel: VehicleModule = order.parts[0]
	check(events("wheel_dispensed").size() == 1, "Optics witnessed the newly dispensed wheel")
	if events("wheel_dispensed").is_empty(): return
	var record: Dictionary = events("wheel_dispensed").back()
	check(record.source == "seen" and record.entity_id == WorldEntities.id_for(wheel), "Seen wheel retains its actual stock ID")
	check(sense.is_relevant(record.observation_id), "Fresh observation is eligible")
	# Look straight at the source, behind a real static obstruction.
	var blocker := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.4, 1.4, 0.28)
	collision.shape = shape
	blocker.add_child(collision)
	world.add_child(blocker)
	blocker.global_position = (wheel.global_position + probe.chassis.optic.global_position) * 0.5
	world.fastening.sync_body_transform(blocker)
	check(not sense._observe("container_opened", wheel.global_position, wheel), "Occluded silent event leaks no information")
	world.activity.emit("hammer", wheel.global_position)
	check(events("mechanical_noise").size() == 1, "Occluded impact retained as unidentified sound only")
	var auditory: Array = events("mechanical_noise")
	if not auditory.is_empty():
		check(auditory.back().source == "heard" and auditory.back().entity_id == "" and not JSON.stringify(auditory.back().facts).to_lower().contains("hammer"), "No hidden identity or mechanism in heard facts")
	var previous := seen.size()
	world.activity.emit("hammer", Vector3(0, 1, -2))
	check(seen.size() == previous, "Cross-room activity does not reach memory")
	blocker.free()
	# Resolve a second scene activity through a genuine Uni-Bolt between plates.
	var spot := pad + Vector3(0.95,0.35,0.45)
	face(spot)
	var plate := supply.catalog[16]
	var bottom := supply.create_article(plate, supply.next_id, Transform3D(Basis.IDENTITY, spot))
	var top := supply.create_article(plate, supply.next_id, Transform3D(Basis.IDENTITY, spot + Vector3.UP * plate.size.y))
	world.fastening.sync_body_transform(bottom)
	world.fastening.sync_body_transform(top)
	var bolt: InstalledFastener = world.fastening.create_round(FasteningTool.GRADES[1])
	var issue: String = world.fastening.install(bolt, top.global_position + Vector3.UP * 0.15, Vector3.DOWN, 0.5)
	check(issue.is_empty() and events("fastener_installed").size() == 1, "Genuine Uni-Bolt install reaches the optical record: " + issue)
	# The result trial positions are now released to normal simulation.
	await physics_frame
	var battery_slot := supply.vehicle_catalog.find_custom(func(row: Dictionary) -> bool: return row.kind == "battery")
	face(pad)
	order = supply.request_delivery(battery_slot, 1, "single", true)
	check(order.ok and not events("battery_dispensed").is_empty(), "Delivery of a battery observed")
	check(sense._activity_summary("hall").contains("inferred"), "The grouped wheel, bolt and battery sequence is identified as an inference")
	sense.clock += AuroraPerception.RELEVANCE_WINDOW + 1
	check(not sense.is_relevant(record.observation_id), "Stale input becomes ineligible")
	probe.command(&"wait_here")
	for tick in 20: await physics_frame
	var result := WorldPersistence.save(world)
	check(result.ok, "Published a real complete Facility checkpoint: " + String(result.get("error","")))
	if result.ok:
		check(result.data.environment.aurora.cognition.perception.records.size() >= 3, "Perception was included in the ordinary save")
		var malformed: Dictionary = result.data.duplicate(true)
		malformed.environment.aurora.cognition.perception.records[0].opinion = "unsourced claim"
		check(not WorldPersistence.validate(malformed).is_empty(), "A generated claim is an invalid memory field")
	await machinery_stage()
	print("RD023 GAMEPLAY OBSERVATIONS ", JSON.stringify(seen))

func machinery_stage() -> void:
	var cart := VehicleReference.build(world.scrap_supply)
	check(cart.ok, "Commission an ordinarily fastened wheeled assembly")
	if not cart.ok:
		return
	world.vehicle_drive.refresh()
	var cluster: VehicleModule = cart.cluster
	var chassis := cluster.assembly_root() as RigidBody3D
	var outside := cluster.global_position + Vector3(1.7, 1.2, -1.8)
	probe.global_transform = Transform3D(Basis.IDENTITY, outside).looking_at(cluster.global_position)
	world.fastening.sync_body_transform(probe)
	await physics_frame
	sense._sample_vehicles()
	check(not events("vehicle_seen").is_empty(), "Scene observer identifies the parked assembly")
	var module_poses := {}
	for part: VehicleModule in cart.wheels:
		module_poses[part] = part.global_basis
		part.global_basis = Basis(Vector3.FORWARD, PI) * part.global_basis
	check(sense._vehicle_state(cart.wheels, chassis) == "vehicle_overturned", "Agreement among wheel mounts identifies a tipped chassis")
	for part: VehicleModule in cart.wheels:
		part.global_basis = module_poses[part]
	var selector_basis := cluster.global_basis
	cluster.global_basis = Basis(Vector3.RIGHT, PI / 2) * selector_basis
	check(sense._vehicle_state(cart.wheels, chassis) == "vehicle_seen", "A sideways control cluster on upright wheels cannot identify a rollover")
	cluster.global_basis = selector_basis
	chassis.linear_velocity = Vector3.RIGHT * 0.8
	sense._sample_vehicles()
	var moving := events("vehicle_moving")
	check(not moving.is_empty(), "The same assembly now has observable motion")
	if not moving.is_empty():
		check(sense.is_relevant(moving.back().observation_id), "Moving observation is eligible while the cart is visibly moving")
		chassis.linear_velocity = Vector3.ZERO
		check(not sense.is_relevant(moving.back().observation_id), "Stopping immediately supersedes moving dialogue")
	var crane: BridgeCrane = world.overhead_crane
	face(crane.hook.global_position)
	crane.trolley.velocity = 0.4
	sense._sample_crane()
	var moving_crane := events("crane_moving")
	check(not moving_crane.is_empty(), "Movement of the actual trolley was observed")
	crane.trolley.velocity = 0.0
	if not moving_crane.is_empty():
		check(not sense.is_relevant(moving_crane.back().observation_id), "A stationary crane supersedes unfinished moving-crane speech")
	var impact_site: Vector3 = crane.maintenance.component(&"trolley_drive_b").global_position
	face(impact_site)
	crane.maintenance.impact_threshold = 1
	crane.maintenance.register_impact(&"trolley", 1, 1.25)
	var disturbance := events("crane_failure")
	check(not disturbance.is_empty() and not crane.maintenance.events.is_empty(), "A qualifying end-stop impact produces a disturbance")
	check(not JSON.stringify(disturbance).contains("trolley_drive"), "Service panel diagnostics stay private")

func restore_stage() -> void:
	var retained := sense.memories.filter(func(row: Dictionary) -> bool: return row.kind == "wheel_dispensed")
	check(retained.size() == 1, "Wheel observation survived engine exit and Continue")
	if retained.is_empty(): return
	var id: String = retained[0].entity
	var wheel := WorldEntities.resolve(world, id) as VehicleModule
	check(wheel != null and wheel.module_kind == &"wheel", "Persisted identity resolves to the same wheel")
	check(probe.waiting, "Behavioral assignment survived alongside cognition")
	check(sense._activity_summary("hall").contains("vehicle construction"), "Short-lived activity can be reconstructed from factual memories")
	check(sense.recent.is_empty() and not probe.cognition.generation.active() and not probe.cognition.player.playing, "No previous utterance or pending inference replays")
	face(wheel.global_position)
	sense._delivery(wheel)
	check(not events("wheel_dispensed").is_empty() and events("wheel_dispensed").back().occurrences == 2, "A prior entity is recognized as a repeat after restoration")
	var record := sense.persistent_state()
	record.records[0].entity = "RD-SCRAP-2147483645"
	sense.restore_state(record)
	check(not sense.memories.any(func(row: Dictionary) -> bool: return row.entity == "RD-SCRAP-2147483645"), "Unknown entity references disappear on restoration")
	for i in 100:
		sense.clock += 2
		sense._record("hammer_impact", "test-" + str(i), "seen", "hall")
	check(sense.recent.size() <= AuroraPerception.IMMEDIATE_LIMIT and sense.memories.size() <= AuroraPerception.MEMORY_LIMIT, "Long sessions stay inside memory budgets")
	sense.clock += AuroraPerception.MEMORY_LIFETIME + 1
	sense._physics_process(1.0)
	check(not sense.memories.any(func(row: Dictionary) -> bool: return row.entity.begins_with("test-")), "Old memories expire")
