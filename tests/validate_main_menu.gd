extends SceneTree

const MENU := preload("res://scenes/main_menu.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func mount() -> Control:
	var menu := MENU.instantiate() as Control
	root.add_child(menu)
	current_scene = menu
	return menu

func find_button(menu: Control, text: String) -> Button:
	for entry in menu.find_children("*", "Button", true, false):
		if entry.text.begins_with(text):
			return entry
	return null

func run() -> void:
	check(root.title == "Requisition Denied", "Application window identity")
	check(ProjectSettings.get_setting("application/config/version") == "0.16.0-dev", "Application version")
	var menu := mount()
	var resume := find_button(menu, "Continue")
	check(resume != null and resume.disabled != EquipmentCheckpoint.exists(), "Continue is enabled only when a checkpoint exists")
	check(find_button(menu, "Settings").disabled, "Settings directs the player to the Facility terminal")
	check(find_button(menu, "Quit") != null and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Quit control and mouse navigation available")
	find_button(menu, "New Game").pressed.emit()
	await process_frame
	check(current_scene.name == &"Facility" and current_scene.get_node("Otis").position.z < 6.0,
		"New Game starts in the Systems Test Chamber")
	current_scene.queue_free()
	await process_frame

	menu = mount()
	find_button(menu, "Engineering Test Hall").pressed.emit()
	await process_frame
	var facility := current_scene
	check(facility.name == &"Facility" and facility.get_node("Otis").position.z > 6.2
		and facility.get_node("EngineeringTestHall/EquipmentBench") != null,
		"Engineering Test Hall enters the existing Facility directly with the equipment bench")
	facility.queue_free()
	await process_frame
	print("RD-016 application: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
