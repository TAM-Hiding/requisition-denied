extends SceneTree
## One Godot process per worker. The shell barrier synchronizes separate
## engines that hold independent Facility scenes and write the same file.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var directory := args[0]
	var worker := args[1]
	var path := directory.path_join("facility_world.json")
	if worker == "continue":
		var menu := preload("res://scenes/main_menu.tscn").instantiate()
		menu.save_path = path
		menu.legacy_path = directory.path_join("absent.json")
		root.add_child(menu)
		current_scene = menu
		for button: Button in menu.find_children("*", "Button", true, false):
			if button.text == "Continue saved world" and not button.disabled:
				button.pressed.emit()
				break
		for frame in 120:
			await physics_frame
			if current_scene != menu and current_scene.world_ready:
				var restored: OtisController = current_scene.get_node("Otis")
				if absf(restored.global_position.x - 0.35) < 0.05 and current_scene.world_save_path == path:
					if current_scene.save_world().begins_with("FACILITY STATE SAVED"):
						print("Continued and re-saved worker 1")
						quit()
						return
				break
		quit(1)
		return
	var facility := preload("res://scenes/facility.tscn").instantiate()
	facility.world_save_path = path
	root.add_child(facility)
	current_scene = facility
	for i in 12:
		await physics_frame
	var actor: OtisController = facility.get_node("Otis")
	actor.global_position = Vector3(0.35 * worker.to_int(), 0.015, -4.0)
	var signal_file := FileAccess.open(directory.path_join("ready-" + worker), FileAccess.WRITE)
	signal_file.close()
	while not FileAccess.file_exists(directory.path_join("go")):
		OS.delay_msec(5)
	var api = load("res://scripts/persistence/world_persistence.gd")
	var result: Dictionary = api.save(facility, path)
	var output := FileAccess.open(directory.path_join("result-" + worker + ".json"), FileAccess.WRITE)
	output.store_string(JSON.stringify({"ok":result.ok, "error":result.get("error", "")}))
	output.close()
	facility.queue_free()
	await process_frame
	quit()
