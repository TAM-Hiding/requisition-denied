extends "res://tests/validate_storage_cells.gd"
## Two processes, one isolated profile. B replaces A and rotates A to backup.
const SLOT := "user://rd030x-storage-cells.json"
const RETIRE := preload("res://tests/fixtures/rd030x/retire.gd")

func run() -> void:
	if "--restore" in OS.get_cmdline_user_args():
		await resume_cell("B", "Continue saved world", SLOT)
		await resume_cell("A", "Recover previous world", SLOT + ".bak")
	else:
		await save_cells()
	print("RD-030X storage checkpoints · %d checks · %d failures" % [checks, failures])
	quit(int(failures != 0))

func save_cells() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 31
	facility.world_save_path = SLOT
	root.add_child(facility)
	current_scene = facility
	hall = facility.get_node("EngineeringTestHall")
	otis = facility.get_node("Otis")
	otis.locomotion.free()
	otis.locomotion = HeadlessLocomotion.new()
	otis.add_child(otis.locomotion)
	await frames(8)
	var room: FacilityRoom = facility.location_at(hall.to_global(Vector3(0, 0, 1.9)))
	check(room != null and room.room_id == "ENG-02" and facility.rooms.size() == 2,
		"Storage retains the existing Hall identity")
	for letter in ["A", "B"]:
		var cell: Node3D = hall.get_node("StorageCells/StorageCell" + letter)
		var seam := 0.144 if letter == "A" else 0.134
		for depth: float in [seam - 0.001, seam, seam + 0.001, seam + 0.12, seam + 0.24, seam + 0.241, 2.5]:
			otis.global_position = cell.to_global(Vector3(0, 0.04, depth))
			var snapshot := WorldPersistence.capture(facility)
			check(facility.location_at(otis.global_position) == room and snapshot.ok
				and snapshot.data.room == "ENG-02" and snapshot.data.environment.otis.room == "ENG-02",
				"Cell %s retains the Hall across depth %.3f" % [letter, depth])
		for point in [Vector3(0.55, 1, seam + 0.12), Vector3(0, 2.20, seam + 0.12),
				Vector3(2.3, 1, 2), Vector3(-2.3, 1, 2), Vector3(0, 1, 5.7),
				Vector3(0, 2.9, 2), Vector3(0, -0.2, 2)]:
			check(facility.location_at(cell.to_global(point)) == null,
				"Cell %s excludes headers, walls and void at %s" % [letter, point])

		otis.global_transform = cell.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.03, -0.8))
		otis.velocity = Vector3.ZERO
		await frames(10)
		var entered := await walk_to(cell, &"move_forward", 2.50, true)
		await frames(15)
		check(entered and otis.is_on_floor() and facility.location_at(otis.global_position) == room,
			"Otis walks into cell " + letter)
		var saved := WorldPersistence.save(facility, SLOT)
		check(saved.ok and saved.data.room == "ENG-02", "Publish cell " + letter + " " + saved.get("error", ""))
		print("Cell ", letter, " saved at ", otis.global_position)
		check(await walk_to(cell, &"move_back", -0.55, false), "Otis walks out of cell " + letter)
	if failures == 0:
		var primary := FileAccess.get_sha256(SLOT)
		var backup := FileAccess.get_sha256(SLOT + ".bak")
		otis.global_position = hall.to_global(Vector3(-11.5, 0.04, 12))
		var denied := WorldPersistence.save(facility, SLOT)
		check(not denied.ok and denied.error == "Otis is outside the mapped Facility.",
			"Exterior void still refuses a save")
		check(primary == FileAccess.get_sha256(SLOT) and backup == FileAccess.get_sha256(SLOT + ".bak"),
			"Refusal preserves both checkpoint generations")
	await RETIRE.unload(self, facility)

func resume_cell(letter: String, action: String, path: String) -> void:
	var original := WorldPersistence.load_candidate(path)
	check(original.ok and original.data.room == "ENG-02", "Validated Hall checkpoint for " + letter)
	if not original.ok:
		return
	var pose: Transform3D = InventoryItem.parse_pose(original.data.environment.otis.pose)
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	menu.save_path = SLOT
	root.add_child(menu)
	current_scene = menu
	# Sample exactly at commit. The first physics step settles the feet
	# by about 1 mm even when restore preserved every saved coordinate.
	var restored: Array[Transform3D] = []
	root.child_entered_tree.connect(observe_restore.bind(restored), CONNECT_ONE_SHOT)
	for button in menu.find_children("*", "Button", true, false):
		if button.text == action and not button.disabled:
			button.pressed.emit()
			break
	for tick in 120:
		await physics_frame
		if current_scene != menu:
			break
	check(current_scene != menu and current_scene.world_ready, action + " accepts " + letter)
	if current_scene == menu:
		menu.queue_free()
		await process_frame
		return
	facility = current_scene
	otis = facility.get_node("Otis")
	var cell: Node3D = facility.get_node("EngineeringTestHall/StorageCells/StorageCell" + letter)
	var room: FacilityRoom = facility.location_at(otis.global_position)
	check(room != null and room.room_id == "ENG-02" and cell.to_local(otis.global_position).z > 2.45,
		action + " keeps the actor inside " + letter)
	check(restored.size() == 1 and restored.front().is_equal_approx(pose),
		action + " keeps the saved pose instead of relocating to a Hall anchor")
	print("Cell ", letter, " saved pose ", pose.origin, " · published ", restored, " · ", action)
	await RETIRE.unload(self, facility)

func observe_restore(scene: Node, restored: Array[Transform3D]) -> void:
	if scene.has_signal("world_restored"):
		scene.world_restored.connect(func(issue: String) -> void:
			if issue.is_empty():
				restored.append(scene.get_node("Otis").global_transform)
		, CONNECT_ONE_SHOT)
