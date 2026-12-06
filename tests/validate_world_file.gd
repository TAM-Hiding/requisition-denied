extends SceneTree
## Tests use an isolated location and the same terminal publication and menu admission code.
var count := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	count += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var folder := "user://rd019-" + Crypto.new().generate_random_bytes(10).hex_encode()
	DirAccess.make_dir_absolute(folder)
	var path := folder.path_join("Facility state.json")
	var scene := preload("res://scenes/facility.tscn").instantiate()
	scene.world_save_path = path
	root.add_child(scene)
	current_scene = scene
	for frame in 8:
		await physics_frame
	var admin: AdministrativeSession = scene.administration
	admin.submit(&"tool", &"Personnel")
	admin.read_message("MSG-001")
	var first_report: String = scene.save_world()
	check(first_report.begins_with("FACILITY STATE SAVED") and first_report.contains(ProjectSettings.globalize_path(path)), "Terminal reports publication and resolved path: " + first_report)
	var first := WorldPersistence.load_candidate(path)
	if not first.ok:
		quit(1)
		return
	var first_digest := FileAccess.get_sha256(path)
	admin.submit(&"access", &"Personnel")
	check(scene.save_world().begins_with("FACILITY STATE SAVED"), "Repeat save succeeds")
	var second_digest := FileAccess.get_sha256(path)
	check(second_digest != first_digest and FileAccess.get_sha256(path + ".bak") == first_digest, "Previous generation is preserved byte for byte")
	scene.world_ready = false
	var denied: String = scene.save_world()
	check(denied.begins_with("SAVE DENIED") and denied.contains("PREVIOUS CHECKPOINT PRESERVED") and FileAccess.get_sha256(path) == second_digest, "Rejected save leaves primary intact and reports recovery")
	scene.world_ready = true
	var stale := WorldSaveFile.publish(path, first.data, first_digest, true, WorldPersistence.validate)
	check(not stale.is_empty() and FileAccess.get_sha256(path) == second_digest and FileAccess.get_sha256(path + ".bak") == first_digest, "Stale publisher cannot replace a newer generation")
	for invalid in ["version", "physical identity", "administration"]:
		var data: Dictionary = first.data.duplicate(true)
		match invalid:
			"version": data.version += 1
			"physical identity": data.entities.records.erase(data.entities.records.keys()[0])
			"administration": data.administration.messages[0].read = []
		check(not WorldPersistence.validate(data).is_empty(), "Reject malformed " + invalid)
	var broken := FileAccess.open(path, FileAccess.WRITE)
	broken.store_string("{broken")
	broken.close()
	check(not WorldPersistence.load_candidate(path).ok and WorldPersistence.load_candidate(path + ".bak").ok, "Corrupt current save and usable backup are distinguished")
	scene.queue_free()
	await process_frame
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	menu.save_path = path
	menu.legacy_path = folder.path_join("absent.json")
	root.add_child(menu)
	current_scene = menu
	var buttons := {}
	for button: Button in menu.find_children("*", "Button", true, false):
		buttons[button.text] = button
	check(buttons["Continue saved world"].disabled and buttons.has("Recover previous world") and menu.status.text.contains("Backup available"), "Menu offers explicit recovery with diagnostics")
	buttons["Recover previous world"].pressed.emit()
	for frame in 10:
		await physics_frame
	var loaded := current_scene
	check(loaded != menu and loaded.name == &"Facility" and loaded.world_ready, "Backup opens a complete Facility")
	if loaded != menu:
		check(loaded.administration.requests().size() == 1 and loaded.administration.unread_count() == 2, "Earlier requisition and message history restored")
		check(loaded.save_world().begins_with("FACILITY STATE SAVED") and FileAccess.get_sha256(path + ".bak") == first_digest and WorldPersistence.load_candidate(path).ok, "Saving after recovery repairs current and protects the known good backup")
	loaded.queue_free()
	await process_frame
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	print("RD-019 world publication and recovery: %d checks, %d failures" % [count, failures])
	quit(1 if failures else 0)
