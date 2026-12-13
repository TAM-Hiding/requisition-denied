extends SceneTree

const LEGACY := "res://tests/fixtures/rd022/rd021-world-v1.json"
const DIGEST := "cd03d90e6a9d16632ee1ddb3523f595c3902d275ae63ff96333631bb598f9140"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)
	return ok

func fresh(data: Dictionary) -> Node3D:
	var f := preload("res://scenes/facility.tscn").instantiate()
	f.pending_world = data
	root.add_child(f)
	current_scene = f
	for i in 120:
		await physics_frame
		if f.world_ready:
			break
	return f

func run() -> void:
	var old := WorldPersistence.load_candidate(LEGACY)
	if not check(FileAccess.get_sha256(LEGACY) == DIGEST and old.ok and not old.data.has("vehicles"), "Actual RD-021 file validates offline without manufactured modules"):
		quit(1)
		return
	var f := await fresh(old.data)
	if not check(f.world_ready and f.overhead_crane.maintenance.events.size() == 1, "Restore previous operator world including the historical crane failure"):
		quit(1)
		return
	var old_build: Array = old.data.environment.otis.build
	var upgraded_lift := 75.0 * (1.0 + (float(old_build[0]) / 40.0 - 1.0) * 0.5)
	var actor: OtisController = f.get_node("Otis")
	check(is_equal_approx(actor.placement.lift_capacity(), upgraded_lift) and actor.body_mass_kg == old_build[4]
		and actor.chassis.effective(AndroidChassis.Attribute.MANIPULATION_NEWTONS) == 1450.0,
		"The archived chassis upgrades its actuator percentile and keeps its physical mass")
	var rng := RandomNumberGenerator.new()
	rng.seed = 22009
	var expected := {}
	var by_recipe := {}
	var serial: int = f.scrap_supply.next_id
	var index := 0
	for entry: Dictionary in f.scrap_supply.vehicle_catalog:
		var pose := Transform3D(Basis(Vector3.UP, rng.randf_range(-PI,PI)), Vector3(-3 + index % 7, 1.7, 13 + floori(index / 7.0)))
		var part: VehicleModule = f.scrap_supply.create_article(entry, serial + index, pose)
		part.freeze = true
		part.definition.condition = "RD-022 inspection %02d" % index
		part.charge_wh = part.capacity_wh * rng.randf_range(0.1, 0.8)
		var id := WorldEntities.id_for(part)
		expected[id] = {"recipe":entry.recipe, "charge":part.charge_wh, "stage":entry.stage, "hand":entry.handedness, "pose":pose}
		by_recipe[entry.recipe] = id
		index += 1
	var cluster := WorldEntities.resolve(f, by_recipe.veh_cluster) as VehicleModule
	f.vehicle_operation.assign(cluster, "go", Vector3(-2, 0, 14))
	var path := "user://rd022-vehicle-integrity-%d.json" % OS.get_process_id()
	var published := WorldPersistence.save(f, path)
	if not check(published.ok, "Publish generated stock and an assignment to a separately bounded JSON file: " + published.get("error","")):
		quit(1)
		return
	var loaded := WorldPersistence.load_candidate(path)
	if not check(loaded.ok, "Reopen and checksum all module variants"):
		quit(1)
		return
	var snap: Dictionary = loaded.data
	check(snap.environment.otis.build_revision == 2 and is_equal_approx(snap.environment.otis.build[0],upgraded_lift)
		and snap.environment.otis.build[4] == old_build[4], "The checksum-verified disk generation records the upgraded chassis")
	check(snap.vehicles.assignments.size() == 1 and snap.vehicles.assignments[0].cluster == by_recipe.veh_cluster, "Disconnected controller retains its intended assignment")
	var invalid := snap.duplicate(true)
	invalid.erase("vehicles")
	check(not WorldPersistence.validate(invalid).is_empty(), "New module inventory cannot lose its operating table")
	var bid: String = by_recipe.veh_battery_1
	for bad: Variant in [-0.1, 180.001, "full", null]:
		invalid = snap.duplicate(true)
		invalid.entities.records[bid].charge_wh = bad
		check(not WorldPersistence.validate(invalid).is_empty(), "Reject invalid battery energy " + str(bad))
	invalid = snap.duplicate(true)
	invalid.entities.records[bid].erase("charge_wh")
	check(not WorldPersistence.validate(invalid).is_empty(), "Battery energy is required including when empty")
	invalid = snap.duplicate(true)
	invalid.entities.records[by_recipe.veh_eye].charge_wh = 3.0
	check(not WorldPersistence.validate(invalid).is_empty(), "Nonbattery module cannot claim stored energy")
	invalid = snap.duplicate(true)
	invalid.entities.records[bid].kind = "object"
	check(not WorldPersistence.validate(invalid).is_empty(), "Factory discriminator must match recipe")
	invalid = snap.duplicate(true)
	invalid.vehicles.assignments.append(invalid.vehicles.assignments[0].duplicate())
	check(not WorldPersistence.validate(invalid).is_empty(), "One autonomous task per physical controller")
	invalid = snap.duplicate(true)
	invalid.vehicles.assignments[0].target = [0, "bad", 1]
	check(not WorldPersistence.validate(invalid).is_empty(), "Reject malformed autonomous destination")
	invalid = snap.duplicate(true)
	invalid.vehicles.seat = by_recipe.veh_seat
	invalid.vehicles.occupied_cluster = by_recipe.veh_cluster
	check(not WorldPersistence.validate(invalid).is_empty(), "An unbolted seat cannot claim a vehicle relationship")
	# Exercise the operating-state validator on the topology contract provided
	# by WorldConnections. The separate cold driving suite exercises real bolts.
	var edge := {"a":by_recipe.veh_seat,"b":by_recipe.veh_cluster,"root":by_recipe.veh_cluster,"broken":false}
	invalid.connections.bolts.append(edge)
	invalid.vehicles.assignments.clear()
	check(WorldVehicles.validate(invalid).is_empty(), "Rigidly connected seat and controller resolve to the same root")
	edge.broken = true
	check(not WorldVehicles.validate(invalid).is_empty(), "A historical broken bolt cannot establish occupancy")
	edge.broken = false
	invalid.entities.records[by_recipe.veh_cluster].angular_velocity = [0, 1, 0]
	check(not WorldVehicles.validate(invalid).is_empty(), "Reject occupied moving root before presenting Continue")
	f.queue_free()
	await process_frame
	f = await fresh(snap)
	if check(f.world_ready, "Reconstruct bodies and assignments in a newly built Facility"):
		for id: String in expected:
			var part := WorldEntities.resolve(f, id) as VehicleModule
			var wanted: Dictionary = expected[id]
			check(part != null and part.get_meta(&"stock_recipe") == wanted.recipe and part.stage == wanted.stage and part.handedness == wanted.hand and is_equal_approx(part.charge_wh, wanted.charge), "Factory properties and individual energy restore: " + id)
			check(part != null and part.definition.condition.begins_with("RD-022 inspection") and part.global_transform.is_equal_approx(wanted.pose), "Independent condition and physical pose restore: " + id)
		var restored := WorldEntities.resolve(f, by_recipe.veh_cluster) as VehicleModule
		check(f.vehicle_operation.assignments[restored].target == Vector3(-2,0,14) and f.vehicle_operation.keys.is_empty(), "Autonomous destination reconstructed with no held driving keys")
		check(f.scrap_supply.next_id == serial + index, "Manufacturing serial counter stays ahead of every restored module")
	f.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".lock"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	print("RD-022 vehicle persistence: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
