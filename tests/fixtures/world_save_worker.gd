extends SceneTree
## One Godot process per worker. The shell barrier synchronizes separate
## engines that hold independent Facility scenes and write the same file.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var directory := args[0]
	var worker := args[1]
	var facility := preload("res://scenes/facility.tscn").instantiate()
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
	var result: Dictionary = api.save(facility, directory.path_join("facility_world.json"))
	var output := FileAccess.open(directory.path_join("result-" + worker + ".json"), FileAccess.WRITE)
	output.store_string(JSON.stringify({"ok":result.ok, "error":result.get("error", "")}))
	output.close()
	facility.queue_free()
	await process_frame
	quit()
