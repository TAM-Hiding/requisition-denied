extends Control

const FACILITY := preload("res://scenes/facility.tscn")

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.set_icon(preload("res://icon.svg").get_image())
	var backdrop := ColorRect.new()
	backdrop.color = Color("#142126")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", InventoryScreen.style(Color("#1c2b30")))
	center.add_child(panel)
	var strip := HBoxContainer.new()
	strip.add_theme_constant_override("separation", 30)
	panel.add_child(strip)
	var portrait := TextureRect.new()
	portrait.texture = preload("res://icon.svg")
	portrait.custom_minimum_size = Vector2(154, 154)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	strip.add_child(portrait)
	var menu := VBoxContainer.new()
	menu.custom_minimum_size.x = 390
	menu.add_theme_constant_override("separation", 10)
	strip.add_child(menu)
	menu.add_child(InventoryScreen.label("FACILITY  /  PERSONNEL ACCESS", 14))
	menu.add_child(InventoryScreen.label("REQUISITION DENIED", 34))
	var resume := add_button(menu, "Continue equipment checkpoint", start.bind(true, true))
	resume.disabled = not EquipmentCheckpoint.exists()
	resume.tooltip_text = "Save an equipment checkpoint in the Engineering Test Hall to enable Continue."
	add_button(menu, "New Game", start.bind(false, false))
	add_button(menu, "Engineering Test Hall", start.bind(true, false)).grab_focus()
	var settings := add_button(menu, "Settings · in-game Facility terminal", Callable())
	settings.disabled = true
	add_button(menu, "Quit", func() -> void: get_tree().quit())
	menu.add_child(InventoryScreen.label("BUILD %s  /  DEVELOPMENT" % ProjectSettings.get_setting("application/config/version"), 13))

func add_button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 40
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button

func start(hall: bool, resume: bool) -> void:
	for button in find_children("*", "Button", true, false):
		button.disabled = true
	enter_facility.call_deferred(hall, resume)

func enter_facility(hall: bool, resume: bool) -> void:
	var tree := get_tree()
	var facility := FACILITY.instantiate()
	facility.enter_at_hall = hall
	facility.resume_equipment_checkpoint = resume
	tree.root.add_child(facility)
	tree.current_scene = facility
	queue_free()
