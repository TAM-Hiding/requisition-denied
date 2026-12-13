extends SceneTree

var checks := 0
var failures := 0
var path := "user://rd021-integrity-%d.json" % OS.get_process_id()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)
	return ok

func fresh() -> Node3D:
	var f := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(f)
	current_scene = f
	while not f.world_ready:
		await physics_frame
	return f

func save(f: Node3D) -> bool:
	var result := WorldPersistence.save(f, path)
	return check(result.ok, "Publish and validate a staged JSON checkpoint: " + result.get("error", ""))

func load_fresh(old: Node3D) -> Node3D:
	var read := WorldPersistence.load_candidate(path)
	old.queue_free()
	await process_frame
	var f := await fresh()
	if check(read.ok, "Read actual checksummed world checkpoint"):
		check(WorldPersistence.restore(f, read.data).is_empty(), "Restore checkpoint into a separately constructed Facility")
	return f

func run() -> void:
	var f := await fresh()
	var o := f.get_node("Otis") as OtisController
	var belt: WorkshopWearable = f.equipment_bench.packed_belt
	var shop := o.equipment.workshop
	check(shop.wear(belt, true).is_empty(), "Wear the loaded belt through the operator path")
	for turn in 3000:
		o.locomotion.try_turn(-o.mouse_sensitivity * 4)
	check(o.global_basis.is_equal_approx(o.global_basis.orthonormalized()), "Repeated mouse-look yaw preserves Otis's rigid frame")
	# Simulate legacy drift inherited from the actor and stale frozen-body motion.
	belt.basis = Basis.from_scale(Vector3(0.999979, 1.0, 0.999979))
	belt.angular_velocity = Vector3(1100000, 0, 0)
	var list := WorldEntities.capture(f)
	if not check(list.has("records"), "Irrelevant worn presentation and stale velocity cannot reject valid ownership"):
		quit(1)
		return
	for id in list.records:
		var row: Dictionary = list.records[id]
		if row.where not in ["world", "mechanical"]:
			check(WorldEntitySchema.pose(row.pose) == Transform3D.IDENTITY and WorldEntities.vector(row.angular_velocity) == Vector3.ZERO
				and WorldEntities.vector(row.linear_velocity) == Vector3.ZERO and row.frozen, "Neutral physical fields for owned " + id)
	var crane: BridgeCrane = f.overhead_crane
	var maintenance := crane.maintenance
	maintenance.random.seed = 1203
	for i in maintenance.impact_threshold - 1:
		maintenance.register_impact(&"bridge", -1, 1.5)
	if not save(f):
		quit(1)
		return
	f = await load_fresh(f)
	maintenance = f.overhead_crane.maintenance
	maintenance.random.seed = 1203
	check(maintenance.impact_count == maintenance.impact_threshold - 1 and maintenance.events.is_empty(), "Partial damage counter survives")
	var equipped: WorkshopWearable = f.get_node("Otis").equipment.workshop.belt
	check(equipped != null and equipped.get_parent() == f.get_node("Otis") and equipped.mounts.size() == belt_mount_count(list.records), "Worn belt resolves to its original loaded mounting relationships")
	check(maintenance.register_impact(&"bridge", -1, 1.5), "Next negative endstop impact creates a real maintenance event")
	if not save(f):
		quit(1)
		return
	var staged := WorldPersistence.load_candidate(path)
	var event: Dictionary = staged.data.connections.crane.events[0]
	check(typeof(event.side) == TYPE_FLOAT and event.side == -1.0, "Staged JSON decodes the numeric direction as a float")
	f = await load_fresh(f)
	maintenance = f.overhead_crane.maintenance
	maintenance.random.seed = 2117
	check(not maintenance.motion_allowed(&"bridge", -1) and typeof(maintenance.events[0].side) == TYPE_INT, "Cold restore reconstructs the failed drive and integer side")
	for part: MaintenanceComponent in maintenance.components.values():
		if part.condition != MaintenanceComponent.Condition.OPERATIONAL:
			check(part.repair().is_empty(), "Repair damaged or broken " + part.display_name)
	check(maintenance.motion_allowed(&"bridge", -1), "Repair restores the previously blocked bridge axis")
	for i in maintenance.impact_threshold:
		maintenance.register_impact(&"trolley", 1, 1.26)
	check(not maintenance.motion_allowed(&"trolley", 1), "The new incident disables the trolley")
	if not save(f):
		quit(1)
		return
	f = await load_fresh(f)
	maintenance = f.overhead_crane.maintenance
	check(maintenance.events.size() == 2 and maintenance.events[0].side == -1 and maintenance.events[1].side == 1, "Restored and newly generated history preserve order, signs and distinct incidents")
	var candidate := WorldPersistence.load_candidate(path)
	var data: Dictionary = candidate.data
	var malformed: Dictionary = data.connections.crane.events[0].duplicate(true)
	for direction: Variant in [0, 1.5, -2, "1", true, null]:
		malformed.side = direction
		check(not WorldConnections.validate_service_event(0, malformed).is_empty(), "Malformed endstop direction remains invalid: " + str(direction))
	malformed = data.connections.crane.events[1].duplicate(true)
	malformed.components.append(malformed.components[0])
	check(not WorldConnections.validate_service_event(1, malformed).is_empty(), "Reject duplicate historical component references")
	var socket: MechanicalMount = f.generator.get_node("Assembly").mount(&"access_panel")
	var panel := socket.occupant.service_panel
	panel.configure(0)
	for i in panel.bolts.size():
		panel.take_bolt(i)
	check(socket.remove().is_empty(), "Actually remove the ordinary cover after both retaining bolts come out")
	if not save(f):
		quit(1)
		return
	f = await load_fresh(f)
	var detached := WorldEntities.resolve(f, "RD-GEN-PANEL") as MechanicalComponent
	check(detached.installed_mount == null and detached.service_panel.bolts.all(func(bolt: ServiceFastener) -> bool:
		return bolt.condition == ServiceFastener.Condition.REMOVED), "Disk restore preserves the loose cover and both removed bolts")
	var panel_data: Dictionary = WorldPersistence.load_candidate(path).data
	var wire_panel: Dictionary = panel_data.machinery.panel
	var digest := FileAccess.get_sha256(path)
	for contradictory: Array in [[3.0, 0], [0.0, ServicePanel.MIN_STRIKES]]:
		wire_panel.configuration = contradictory[0]
		wire_panel.initial_bend = contradictory[1]
		var issue := WorldSaveFile.publish(path, panel_data, digest, true, WorldPersistence.validate)
		check(issue.contains("deformation") and FileAccess.get_sha256(path) == digest, "Staged JSON rejects inconsistent panel configuration and bend")
	wire_panel.configuration = 0
	wire_panel.initial_bend = 0
	wire_panel.bolts[0].condition = ServiceFastener.Condition.SEIZED
	check(WorldSaveFile.publish(path, panel_data, digest, true, WorldPersistence.validate).contains("retaining fastener"),
		"Staged JSON rejects a seized retaining bolt on a detached cover")
	var environment: Dictionary = panel_data.environment
	for direction: Variant in [-1, 1.0]:
		environment.aurora.side = direction
		check(WorldEnvironmentState.validate(environment).is_empty(), "Aurora follower side accepts both integral JSON representations")
	for direction: Variant in [0.5, "1"]:
		environment.aurora.side = direction
		check(not WorldEnvironmentState.validate(environment).is_empty(), "Aurora follower side rejects fractional and nonnumeric directions")
	var before := FileAccess.get_sha256(path)
	var previous := FileAccess.get_sha256(path + ".bak")
	var loose := f.get_node("TestWeight") as InteractableObject
	var pose := loose.global_transform
	loose.basis = Basis.from_scale(Vector3(0.6,1,1))
	var rejected := WorldPersistence.save(f, path)
	check(not rejected.ok and rejected.error.contains(String(loose.definition.object_id)) and rejected.error.contains("pose"), "Loose body scale rejection identifies exact field and ID")
	loose.global_transform = pose
	loose.linear_velocity = Vector3(1100000, 0, 0)
	rejected = WorldPersistence.save(f, path)
	check(not rejected.ok and rejected.error.contains("linear_velocity"), "Loose world motion is still validated")
	check(FileAccess.get_sha256(path) == before and FileAccess.get_sha256(path + ".bak") == previous, "Rejected saves preserve bytes of primary and backup")
	f.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".lock"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("RD-021 persistence integrity: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func belt_mount_count(records: Dictionary) -> int:
	var count := 0
	for row: Dictionary in records.values():
		if row.where == "mount" and row.owner == "RD016-BELT":
			count += 1
	return count
