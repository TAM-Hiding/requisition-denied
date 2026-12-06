extends SceneTree

const CHECKPOINT := "user://rd017-regression-checkpoint.json"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	for step in 5:
		await physics_frame
	var bench: WorkshopEquipmentBench = facility.equipment_bench
	var mount: MechanicalMount = facility.generator.get_node("Assembly").mount(&"access_panel")
	var panel := mount.occupant.service_panel
	for config in 4:
		panel.configure(config)
		check((panel.bend > 0) == (config in [2, 3]), "Authored flange condition")
		check((panel.bolts[1].condition == ServiceFastener.Condition.SEIZED) == (config in [1, 3]), "Authored seizure")
		check(not mount.remove().is_empty(), "Attached bolts retain cover")
		if panel.bend > 0:
			panel.take_bolt(0)
			check(panel.bolts[0].retains(), "Bent corner blocks ordinary removal")
	panel.configure(1)
	var bolt := panel.bolts[1]
	for step in 45:
		bolt.turn(1.0 / 60, -1 if bolt.balance > 0.12 else 0)
	var effort := bolt.effort
	await physics_frame
	check(effort > 0 and bolt.effort == effort, "Letting go retains effort")
	for step in 180:
		bolt.turn(1.0 / 60, -1 if bolt.balance > 0.12 else 0)
	check(bolt.condition == ServiceFastener.Condition.LOOSE and bolt.retains(), "Loosened bolt still physically installed")
	panel.take_bolt(1)
	check(not bolt.retains() and not mount.remove().is_empty(), "Other bolt still retains the panel")
	panel.configure(1)
	for step in 240:
		panel.bolts[1].turn(1.0 / 60, 1)
	panel.update_geometry()
	check(panel.bolts[1].condition == ServiceFastener.Condition.BROKEN and panel.studs[1].visible, "Stress shears head and exposes stud")
	panel.take_bolt(0)
	check(mount.remove().is_empty() and panel.studs[1].get_parent() == mount, "Stud stays at mount after cover release")
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 17
	var test_bolt := ServiceFastener.new()
	test_bolt.roll_condition(rnd, 1.0)
	for step in 10:
		test_bolt.retains()
	check(test_bolt.condition == ServiceFastener.Condition.SEIZED, "Inspections preserve assigned wear")

	var actor := bench.equipment.actor
	var locker: LayoutPlaceholder = facility.get_node("InteractionUI").layout_editor.workspace.items["99067a5f1e59612450e2360676c29aec"]
	var door := locker.doors[0]
	var box := bench.search_fixtures.back() as PhysicalContainer
	actor.set_physics_process(false)
	actor.global_position += locker.to_global(Vector3(-0.25, 1.10, -1.15)) - actor.camera.global_position
	actor.camera.look_at(box.global_position)
	await physics_frame
	var search: ContainerSearch = facility.get_node("InteractionUI").container_search
	check(actor.target_hit().get("collider") == door and not search.reachable(box, true), "Closed door intercepts world search")
	door.toggle()
	for step in 100:
		await physics_frame
	check(is_equal_approx(door.rotation.y, deg_to_rad(115)) and actor.target_hit().get("collider") == box, "Open door admits shelf ray")
	check(search.enter(box, facility.get_node("InteractionUI").hud).is_empty(), "Open loaded shelf toolbox in place")
	if search.visible:
		var interior := search.bag.interior
		for step in 5:
			await physics_frame
		check(interior.walls.all(func(wall: Node3D) -> bool: return wall.position == wall.get_meta("rest_position")), "Rigid walls retain fixed dimensions")
		search.leave()
	door.toggle()
	for step in 100:
		await physics_frame
	check(is_zero_approx(door.rotation.y) and not box.opened and box.storage.items().size() == 1, "Locker closes and contents retain ownership")

	var plug := bench.registry[&"RD016-PLUG"]
	check(EquipmentCheckpoint.save(bench, CHECKPOINT).is_empty(), "Create equipment checkpoint")
	var valid_bytes := FileAccess.get_file_as_bytes(CHECKPOINT)
	plug.global_position = Vector3(210, 1, 0)
	check(not EquipmentCheckpoint.save(bench, CHECKPOINT).is_empty(), "Reject pose that Continue cannot restore")
	check(FileAccess.get_file_as_bytes(CHECKPOINT) == valid_bytes, "Failed save preserves previous checkpoint")
	DirAccess.remove_absolute(CHECKPOINT)
	facility.queue_free()
	await process_frame
	print("RD-017 maintenance: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
