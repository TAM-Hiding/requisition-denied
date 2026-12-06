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
	var skin := facility.generator.get_node("GeneratorCasting") as MeshInstance3D
	var power_mount: MechanicalMount = facility.generator.get_node("Assembly").mount(&"power_module")
	check(skin.mesh is ArrayMesh and skin.mesh.get_surface_count() > 1, "Generator casting batches its manufactured surfaces")
	check(power_mount.occupant.has_node("PowerCartridge") and mount.occupant.has_node("AccessCoverPressings"),
		"Cartridge and cover artwork travel with their mechanical components")
	for config in 4:
		panel.configure(config)
		check((panel.bend > 0) == (config in [2, 3]), "Authored flange condition")
		check((panel.bolts[1].condition == ServiceFastener.Condition.SEIZED) == (config in [1, 3]), "Authored seizure")
		check(not mount.remove().is_empty(), "Attached bolts retain cover")
		if panel.bend > 0:
			panel.take_bolt(0)
			check(panel.bolts[0].retains(), "Bent corner blocks ordinary removal")
	panel.configure(3, 5)
	var bolt := panel.bolts[1]
	var initial_width := bolt.safe_width()
	for step in 60:
		bolt.turn(1.0 / 60, 0)
	check(bolt.effort == 0 and bolt.stress == 0 and absf(bolt.balance) < initial_width,
		"First second allows reading the controls with slow drift and no stress")
	var before_input := bolt.balance
	bolt.turn(1.0 / 60, -1)
	check(bolt.balance < before_input, "Correction takes effect during engagement")
	for step in 135:
		bolt.turn(1.0 / 60, 1 if step < 45 else clampf(-3 * bolt.balance, -1, 1))
	var partial := Vector4(bolt.effort, bolt.stress, bolt.balance, bolt.elapsed)
	await physics_frame
	check(partial.x > 0 and partial.y > 0 and partial == Vector4(bolt.effort, bolt.stress, bolt.balance, bolt.elapsed),
		"Releasing a partially stressed fastener preserves travel, load and engagement time")
	for step in 480:
		bolt.turn(1.0 / 60, clampf(-4 * bolt.balance, -1, 1))
	check(bolt.condition == ServiceFastener.Condition.LOOSE and bolt.retains() and bolt.elapsed >= 5 and bolt.elapsed <= 10,
		"Correction loosens the still-installed bolt within the intended interval")
	check(bolt.safe_width() < initial_width * 0.5, "Final travel has a narrower working region")
	panel.take_bolt(1)
	check(not bolt.retains() and not mount.remove().is_empty(), "Other bolt still retains the panel")
	check(not panel.strike_corner(panel.to_global(ServicePanel.CENTERS[1])) and panel.bend == 5,
		"An impact outside the folded sheet cannot straighten it")
	for remaining in range(5, 0, -1):
		await physics_frame
		var target := panel.flange.to_global(Vector3(-0.037, 0.037, -0.003))
		var ahead := panel.global_basis.z * 0.18
		var ray := PhysicsRayQueryParameters3D.create(target + ahead, target - ahead, 5)
		var hit := panel.get_world_3d().direct_space_state.intersect_ray(ray)
		var cover_body := mount.occupant
		var owner: Object = cover_body.shape_owner_get_owner(cover_body.shape_find_owner(hit.shape)) if hit.get("collider") == cover_body else null
		check(owner == panel.flange_shape or owner == panel.roll_shape,
			"A ray aimed at the current folded face reaches its physical sheet")
		var shielded := panel.take_bolt(0)
		check(hit.has("position") and panel.strike_corner(hit.position) and panel.bend == remaining - 1 and panel.bolts[0].retains()
			and shielded.begins_with("Bent") and panel.flange_shape.transform == panel.flange.transform,
			"Each valid strike changes the collision and rendered fold while the head remains retained")
	panel.take_bolt(0)
	var cover := mount.occupant
	check(mount.remove().is_empty() and cover.installed_mount == null, "Loosening and removing both bolts releases the component")
	mount.seed(cover)
	panel.configure(1)
	for step in 300:
		panel.bolts[1].turn(1.0 / 60, 1)
	panel.update_geometry()
	check(panel.bolts[1].condition == ServiceFastener.Condition.BROKEN and panel.studs[1].visible, "Sustained excess torque shears head and exposes stud")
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
	var door_skin := door.slab.get_node("StampedDoor") as MeshInstance3D
	check(door_skin.mesh is ArrayMesh and door_skin.transform == Transform3D.IDENTITY,
		"Stamped door shares the hinge slab datum")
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
		var model := interior.case_model
		check(is_instance_valid(model) and model != box.case_model and model.get_node("CaseShell").mesh == box.case_model.get_node("CaseShell").mesh,
			"Open search reuses the live toolbox's render meshes")
		check(model.get_node("LidHinge/Lid/PressedLid").mesh == box.lid_visual.get_node("PressedLid").mesh
			and is_equal_approx(model.get_node("LidHinge").rotation.x, box.lid_hinge.rotation.x),
			"Toolbox lid and reinforcing ribs share their world mesh and open pose")
		check(model.get_node("AssetMarking").mesh == box.case_model.get_node("AssetMarking").mesh
			and model.get_node("AssetMarking").mesh.text == box.markings, "The original case marking remains on the search model")
		check(is_equal_approx(model.position.y, interior.extent.y * 0.5) and model.find_children("*", "CollisionObject3D", true, false).is_empty(),
			"Case floor aligns with the original packing floor without adding collision")
		check(interior.find_children("*", "StaticBody3D", true, false).filter(func(wall: StaticBody3D) -> bool: return wall != interior.pusher).size() == 6 and interior.walls.is_empty(),
			"The same fixed walls and extraction gate enclose the physical contents")
		for item: InteractableObject in bench.search_fixtures:
			if not item is PhysicalContainer:
				continue
			var duplicate: Node3D = item.make_search_model()
			check(duplicate.get_node("CaseShell").mesh == item.case_model.get_node("CaseShell").mesh
				and duplicate.has_node("LidHinge") == (item.interior_style != &"bin"), "Shared open model for " + item.definition.display_name)
			duplicate.free()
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
