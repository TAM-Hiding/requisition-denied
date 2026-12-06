extends SceneTree

const FACILITY := preload("res://scenes/facility.tscn")

var failures := 0
var checks := 0
var graphical := DisplayServer.get_name() != "headless"
var checkpoint := "user://belt-acquisition-%d.json" % OS.get_process_id()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func tap_e(ui: CanvasLayer, options := false) -> void:
	if not graphical:
		ui.interact_with_target(options)
		return
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.shift_pressed = options
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)

func photograph(name: String) -> void:
	var directory := OS.get_environment("RD018A_EQUIPMENT_CAPTURES")
	if graphical and not directory.is_empty():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_webp(directory.path_join(name + ".webp"), true, 0.9) == OK, "Write " + name)

func button_with_text(control: Node, title: String) -> Button:
	for button: Button in control.find_children("*", "Button", true, false):
		if button.text.begins_with(title):
			return button
	return null

func run() -> void:
	var scene := FACILITY.instantiate()
	scene.enter_at_hall = true
	scene.equipment_checkpoint_path = checkpoint
	root.add_child(scene)
	current_scene = scene
	var ui := scene.get_node("InteractionUI")
	var actor: OtisController = scene.get_node("Otis")
	var bench: WorkshopEquipmentBench = scene.equipment_bench
	var workshop := bench.equipment.workshop
	var belt := bench.packed_belt
	for i in 8: await physics_frame
	actor.set_physics_process(false)
	actor.camera.top_level = true
	var belt_position := belt.global_position
	actor.camera.global_position = belt_position + Vector3(0, 0.48, 1.0)
	actor.camera.look_at(belt_position)
	for i in 4: await process_frame
	check(ui.target == belt, "World ray selects the loaded service belt on the bench")
	check(workshop.choose(2).is_empty(), "Draw a tool before wearing the belt")
	var held := actor.equipment.held_item()
	await photograph("belt-prompt")
	tap_e(ui, true)
	check(ui.menu_open and ui.menu_actions.has(&"inspect") and ui.menu_actions.has(&"pick_up"), "Shift+E opens normal belt options")
	ui.close_menu()
	actor.camera.rotate_y(PI)
	ui.target = belt
	tap_e(ui)
	check(not workshop.available(), "A stale target cannot equip a belt outside the current line of sight")
	actor.camera.look_at(belt.global_position)
	for i in 2: await process_frame
	tap_e(ui)
	check(workshop.belt == belt and belt.equipment_owner == actor and not ui.menu_open, "Tap E wears the world belt directly")
	check(ui.status.text == "Equipped Service belt.", "Direct equip confirms success")
	check(actor.equipment.held_item() == held and belt.mounts.size() == 3, "Equipping keeps the active hand and all mounted attachments")
	var rig: WayfarerRig = actor.get_node("ICF01_Wayfarer")
	check(rig.belt_visual.get_child_count() > 0, "Worn belt projection updates")
	for i in 3: await process_frame
	await photograph("belt-equipped")
	var other := bench.wearable(&"TEST-BELT", "Second belt", 0.8, belt.empty_size, bench.to_local(belt_position), 0)
	other.mounting_cells = 6
	other.freeze = true
	bench.registry.erase(other.definition.object_id)
	for i in 4: await physics_frame
	check(ui.target == other, "World ray selects a second belt")
	tap_e(ui)
	check(workshop.belt == belt and other.state == InteractableObject.State.WORLD and ui.menu_open and ui.menu_target == other,
		"Tap E on a second belt opens its options and preserves both physical items")
	ui.close_menu()
	other.queue_free()
	check(workshop.choose(3).is_empty() and actor.equipment.held_item() == bench.registry[bench.WRENCH], "Belt hotkeys work immediately")
	check(workshop.assign(8, workshop.thigh_socket).is_empty() and workshop.assign(2, null).is_empty(), "Assign and clear chassis bindings")
	check(workshop.choose(8).is_empty(), "Return wrench to holster and draw active Uni-Bolt")
	ui.inventory.show_inventory(ui.hud)
	await process_frame
	var wrench_glyph_visible := false
	for control in ui.inventory.belt_panel.find_children("*", "Control", true, false):
		if control is EquipmentGlyph and control.item == bench.registry[bench.WRENCH]:
			wrench_glyph_visible = control.is_visible_in_tree() and control.size.x >= 30 and control.size.y >= 30
	check(wrench_glyph_visible, "Loaded wrench has a visible icon at normal belt-card size")
	var save := button_with_text(ui.inventory, "Save equipment")
	save.pressed.emit()
	check(ui.inventory.feedback.text.begins_with("CHECKPOINT SAVED") and ui.inventory.feedback.text.contains("Import legacy equipment"), "Inventory save confirms success and identifies the legacy import")
	var snapshot := FileAccess.get_file_as_bytes(checkpoint)
	check(not snapshot.is_empty(), "Checkpoint created")
	await photograph("wrench-inventory")
	var unsupported: InteractableObject = bench.new_item(&"TEST-BLOCK", "Test block", 0.05, Vector3.ONE * 0.025, Vector3.UP)
	bench.registry.erase(unsupported.definition.object_id)
	check(bench.equipment.store_world(unsupported).ok, "Place an unregistered item in the satchel")
	save.pressed.emit()
	check(ui.inventory.feedback.text.begins_with("SAVE DENIED") and ui.inventory.feedback.text.contains("Remove other items"), "Rejected save explains corrective action")
	check(FileAccess.get_file_as_bytes(checkpoint) == snapshot, "Rejected save preserves previous checkpoint byte for byte")
	await photograph("checkpoint-denied")
	scene.queue_free()
	await process_frame
	await check_continue(checkpoint, false)
	for version in [1, 2]:
		await check_continue("res://tests/fixtures/rd018a-equipment-v%d.json" % version, true)
	DirAccess.remove_absolute(checkpoint)
	print("RD-018A belt and checkpoint: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func check_continue(path: String, legacy: bool) -> void:
	var scene := FACILITY.instantiate()
	scene.enter_at_hall = true
	scene.resume_equipment_checkpoint = true
	scene.equipment_checkpoint_path = path
	root.add_child(scene)
	current_scene = scene
	for i in 6: await physics_frame
	var bench: WorkshopEquipmentBench = scene.equipment_bench
	var workshop := bench.equipment.workshop
	var pouch := bench.registry[bench.LARGE] as WorkshopWearable
	check(workshop.belt == bench.packed_belt and workshop.belt.mounts.has(pouch) and pouch.storage.items() == [bench.registry[bench.HAMMER]], "Continue restores belt, pouch and hammer: " + path)
	check(workshop.thigh_socket.equipment_owner == bench.equipment.actor and not workshop.belt.mounts.has(workshop.thigh_socket), "Chassis socket has one owner: " + path)
	check(workshop.bindings.get(8) == bench.UNI_HOLSTER and not workshop.bindings.has(2), "Continue preserves configured and cleared hotkeys: " + path)
	var wrench_holster := bench.registry[bench.WRENCH_HOLSTER] as WorkshopWearable
	if legacy:
		check(workshop.thigh_socket.storage.items() == [bench.registry[bench.UNI]] and bench.equipment.held_item() == bench.registry[bench.WRENCH] and workshop.hand_origin == wrench_holster.storage,
			"Mounted legacy holster migrates with its contents and the active wrench retains its origin: " + path)
	else:
		check(bench.equipment.held_item() == bench.registry[bench.UNI] and workshop.hand_origin == workshop.thigh_socket.storage and wrench_holster.storage.items() == [bench.registry[bench.WRENCH]],
			"Last valid save restores the active Uni-Bolt and holstered wrench")
	scene.queue_free()
	await process_frame
