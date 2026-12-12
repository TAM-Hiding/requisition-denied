extends SceneTree
## Run once to construct and autosave, then in a fresh process with -- --restore.
## Only stock placement is scripted. Installation, breakage and removal use
## the live fastening system, including compound rebuilds and probe resolution.

const PATH := "user://rd027b-complex.json"
const Builder := preload("res://tests/fixtures/rd022b/custom_vehicle.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> bool:
	checks += 1
	if not ok:
		push_error(what)
		failures += 1
	return ok

func construct(world: Node) -> void:
	var hall: Node3D = world.get_node("EngineeringTestHall")
	var fixture := Builder.new()
	var cart := await fixture.build(world, hall.to_global(Vector3(2, .015, 5.0)))
	if not check(cart.ok, "Fabricate vehicle " + cart.error): return
	check(cart.groups.detached_member and cart.groups.detached_deck, "Rebuild deck and crossmember")
	if not await build_plates(fixture): return
	await checkpoint(world)

func build_plates(fixture: Builder) -> bool:
	var fastener := fixture.fastener
	var tilt := Basis.from_euler(Vector3(.37, .54, -.23))
	var center := Vector3(-2, 1.0, 0)
	var plates: Array[InteractableObject] = []
	for i in 3:
		var plate := await fixture.collect("flat_plate_500mm", center + tilt.y * (.018 * i), tilt * Basis(Vector3.UP, .39 * i))
		if not check(plate != null, "Plate delivery " + fixture.error): return false
		plates.append(plate)
	for i in 3:
		fixture.present(plates[i])
		plates[i].freeze = false
		if i == 0: continue
		var ray := fixture.origin + center + tilt.y * .09 + tilt.x * (.08 * (i - 2))
		# Repeated reparenting of the bottom follower at varying orientations
		# accumulated enough float drift on RD-027 to invalidate its next bolt.
		var cycles := 256 if i == 2 else 1
		for cycle in cycles:
			if i == 2:
				tilt = Basis.from_euler(Vector3(.37, .54 + cycle * .094, -.23))
				for j in [1, 2]:
					plates[j].global_transform = Transform3D(tilt * Basis(Vector3.UP, .39 * j), fixture.origin + center + tilt.y * .018 * j)
					fastener.sync_body_transform(plates[j])
				ray = fixture.origin + center + tilt.y * .09 + tilt.x * (.07 if cycle else 0)
			var bolt := fastener.create_round(FasteningTool.GRADES[0 if i == 1 else 2])
			var issue := fastener.install(bolt, ray, -tilt.y, .15)
			if not check(issue.is_empty(), "Install %d/%d %s" % [i, cycle, issue]): return false
			check(bolt.a == plates[i] and bolt.b == plates[i - 1], "Plate pair")
			if cycle < cycles - 1:
				if cycle == 0 and i == 2:
					fastener.apply_structural_load(plates[i], ray, tilt.y * 1.0e7)
					check(bolt.state == InstalledFastener.State.FAILED, "Broken bolt")
				else:
					check(fastener.remove(bolt), "Separate and rebuild")
	var extra := fastener.create_round(FasteningTool.GRADES[0])
	var underside := fixture.origin + center - tilt.y * .09 + tilt.z * .09
	var result := fastener.install(extra, underside, tilt.y, .15)
	if not check(result.is_empty(), "Fasten from underside " + result): return false
	check(extra.a == plates[0] and extra.b == plates[1], "Underside addresses the follower")
	# Present the whole assembly at another orientation. The fastener's head
	# stays relative to the lower follower, independent of its current pose.
	plates[1].global_basis = Basis.from_euler(Vector3(.73, .71, -.14)) * Basis(Vector3.UP, .39)
	fastener.sync_body_transform(plates[1])
	return true

func checkpoint(world: Node) -> void:
	var manual := WorldPersistence.save(world, PATH)
	if not check(manual.ok, "Manual save " + manual.get("error","")): return
	var original := WorldPersistence.load_candidate(PATH)
	if not check(original.ok, "Reopen manual checkpoint"): return
	check(original.data.connections.bolts.size() == 25, "21 vehicle bolts, three plate bolts and one fracture")
	var grades := {}
	for bolt in original.data.connections.bolts:
		if not bolt.broken: grades[int(bolt.grade)] = true
	check(grades.has_all([0, 1, 2]), "All three installed grades persisted")
	var settings: MechanicalInteractionSettings = world.get_node("Otis").placement.mechanical_settings
	var prefs := settings.values.duplicate(true)
	prefs.recovery = {"autosave_enabled":true, "autosave_minutes":1}
	var recovery: WorldRecovery = world.recovery
	if not check(settings.apply(prefs).is_empty() and recovery.is_processing(), "Enable recovery"): return
	var digest := FileAccess.get_sha256(PATH)
	recovery._process(61.0)
	if not check(recovery._writer.is_started(), "Start recovery " + recovery.status): return
	for tick in 350:
		if not recovery._writer.is_started(): break
		await create_timer(.02).timeout
	var recovered := WorldPersistence.load_candidate(PATH + WorldRecovery.SUFFIX)
	if not check(recovered.ok and recovery.status.contains("UTC"), "Read autosave " + recovery.status): return
	check(FileAccess.get_sha256(PATH) == digest, "Recovery preserves manual save")
	compare_bolts(original.data, recovered.data)

func compare_bolts(before: Dictionary, after: Dictionary) -> void:
	# Both snapshots are read back from disk. Ignore group traversal order.
	var rows := {}
	for bolt in after.connections.bolts:
		rows[int(bolt.id)] = bolt
	check(rows.size() == before.connections.bolts.size(), "Unique serial count preserved")
	for bolt in before.connections.bolts:
		check(rows.get(int(bolt.id)) == bolt, "Full connection record preserved for #%d" % bolt.id)

func restore() -> void:
	var original := WorldPersistence.load_candidate(PATH)
	if not check(original.ok, "Load checkpoint from previous process"): return
	var digest := FileAccess.get_sha256(PATH)
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	menu.save_path = PATH
	root.add_child(menu)
	current_scene = menu
	for node in menu.find_children("*", "Button", true, false):
		if node.text == "Continue saved world":
			node.pressed.emit()
			break
	for tick in 120:
		await physics_frame
		if current_scene != null and current_scene != menu and current_scene.world_ready: break
	var world := current_scene
	if not check(world != null and world != menu and world.world_ready, "Cold Continue"): return
	var fastener: FasteningSystem = world.fastening
	check(fastener.installed_count() == 24 and fastener.failed.size() == 1, "Retained and fractured counts")
	var cluster: VehicleModule
	var plates: Array[InteractableObject] = []
	for id in original.data.entities.records:
		var row: Dictionary = original.data.entities.records[id]
		if row.definition == "veh_cluster": cluster = WorldEntities.resolve(world, id)
		if row.definition == "flat_plate_500mm": plates.append(WorldEntities.resolve(world, id))
	if not check(cluster != null and plates.size() == 3, "Restored vehicle and angled plate stock"): return
	var config: Dictionary = world.vehicle_drive.configuration(cluster)
	check(config.wheels.size() == 4 and config.batteries.size() == 1, "Powered custom cart after Continue")
	check(fastener.connected_members(plates[0]).size() == 3, "Independent three-plate compound restored")
	var records: Dictionary = original.data.entities.records
	var anchor: Transform3D = InventoryItem.parse_pose(records[WorldEntities.id_for(plates[0])].pose)
	for part in plates:
		var saved_pose: Transform3D = InventoryItem.parse_pose(records[WorldEntities.id_for(part)].pose)
		var expected := anchor.affine_inverse() * saved_pose
		var actual := plates[0].global_transform.affine_inverse() * part.global_transform
		check(actual.origin.distance_to(expected.origin) < .00025 and
			actual.basis.orthonormalized().get_rotation_quaternion().angle_to(
				expected.basis.orthonormalized().get_rotation_quaternion()) < .002, "Relative plate mount")
	for bolt in original.data.connections.bolts:
		if not bolt.broken:
			var solver := WorldEntities.resolve(world, bolt.root)
			for id in [bolt.a, bolt.b]:
				check(fastener.physics_root(WorldEntities.resolve(world, id)) == solver, "Restored solver for " + id)
	var saved := WorldPersistence.save(world, PATH)
	if not check(saved.ok, "Re-save " + saved.get("error","")): return
	check(FileAccess.get_sha256(PATH + ".bak") == digest, "Previous generation backed up")
	var reopened := WorldPersistence.load_candidate(PATH)
	if check(reopened.ok, "Read re-saved world"): compare_bolts(original.data, reopened.data)

func run() -> void:
	if "--restore" in OS.get_cmdline_user_args():
		await restore()
		if failures == 0:
			for suffix in ["", ".bak", WorldRecovery.SUFFIX, WorldRecovery.SUFFIX + ".bak"]:
				if FileAccess.file_exists(PATH + suffix):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))
	else:
		var world := preload("res://scenes/facility.tscn").instantiate()
		world.world_save_path = PATH
		root.add_child(world)
		current_scene = world
		for tick in 120:
			await physics_frame
			if world.world_ready: break
		if check(world.world_ready, "Ready"): await construct(world)
	# Release ambient playback before shutting down the headless audio driver.
	if current_scene != null: current_scene.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("RD027B COMPLEX checks=", checks, " failures=", failures)
	quit(int(failures > 0))
