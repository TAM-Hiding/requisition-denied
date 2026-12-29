extends Control

const FACILITY := preload("res://scenes/facility.tscn")
var menu_page: Control
var settings_page: PanelContainer
var settings_button: Button
var save_path := WorldPersistence.PATH
var legacy_path := EquipmentCheckpoint.PATH
var status := Label.new()
var launching := false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.set_icon(preload("res://icon.svg").get_image())
	var backdrop := ColorRect.new()
	backdrop.color = Color("#142126")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_page = center
	add_child(menu_page)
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
	var primary := WorldPersistence.load_candidate(save_path)
	var backup := WorldPersistence.load_candidate(save_path + ".bak")
	var resume := add_button(menu, "Continue saved world", continue_world.bind(save_path))
	resume.disabled = not primary.ok
	if backup.ok:
		add_button(menu, "Recover previous world", continue_world.bind(save_path + ".bak")).tooltip_text = WorldPersistence.describe(backup)
	if not primary.ok and EquipmentCheckpoint.exists(legacy_path):
		add_button(menu, "Import legacy equipment", start.bind(true, true)).tooltip_text = "Restore equipment in a fresh Facility."
	var recovery_path := save_path + WorldRecovery.SUFFIX
	var recovery := WorldPersistence.load_candidate(recovery_path)
	if recovery.ok:
		var recover := add_button(menu, "Recover development autosave", continue_world.bind(recovery_path))
		recover.tooltip_text = WorldPersistence.describe(recovery)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.text = WorldPersistence.describe(primary)
	if backup.ok:
		status.text += "\nBackup available · " + WorldPersistence.describe(backup)
	elif FileAccess.file_exists(save_path + ".bak"):
		status.text += "\nBackup unavailable · " + String(backup.error)
	if recovery.ok:
		var age := "no manual checkpoint"
		if primary.ok:
			var auto_time := String(recovery.data.saved_utc)
			var manual_time := String(primary.data.saved_utc)
			if auto_time == manual_time:
				age = "same recorded second as manual checkpoint"
				if recovery.data.has("saved_unix_usec") and primary.data.has("saved_unix_usec") and recovery.data.saved_unix_usec != primary.data.saved_unix_usec:
					age = "newer than manual checkpoint" if recovery.data.saved_unix_usec > primary.data.saved_unix_usec else "older than manual checkpoint"
			else:
				age = "newer than manual checkpoint" if auto_time > manual_time else "older than manual checkpoint"
		status.text += "\nDevelopment recovery available · %s · %s" % [WorldPersistence.describe(recovery), age]
	elif FileAccess.file_exists(recovery_path):
		status.text += "\nDevelopment recovery unavailable · " + String(recovery.error)
	menu.add_child(status)
	add_button(menu, "New Game", start.bind(false, false))
	add_button(menu, "Engineering Test Hall", start.bind(true, false)).grab_focus()
	if OS.is_debug_build():
		add_button(menu,"Facility Builder",open_builder).tooltip_text = "Design, try and share a department"
		if OS.get_cmdline_user_args().has("--facility-builder") and not get_tree().has_meta("builder_launch_used"):
			get_tree().set_meta("builder_launch_used",true)
			open_builder.call_deferred()
	settings_button = add_button(menu, "Settings", open_settings)
	add_button(menu, "Quit", func() -> void: get_tree().quit())
	menu.add_child(InventoryScreen.label("BUILD %s  /  DEVELOPMENT" % ProjectSettings.get_setting("application/config/version"), 13))

func open_builder() -> void:
	if launching or not OS.is_debug_build(): return
	launching = true
	_enter_builder.call_deferred()

func _enter_builder() -> void:
	var tree := get_tree()
	var session: Control = load("res://scripts/builder/session.gd").new()
	tree.root.add_child(session)
	tree.current_scene = session
	queue_free()

func add_button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 40
	if action.is_valid():
		button.pressed.connect(action)
	parent.add_child(button)
	return button


func open_settings() -> void:
	menu_page.hide()
	settings_page = PanelContainer.new()
	settings_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_page.offset_left = 48.0
	settings_page.offset_right = -48.0
	settings_page.offset_top = 36.0
	settings_page.offset_bottom = -36.0
	settings_page.add_theme_stylebox_override("panel", InventoryScreen.style(Color("#1c2b30")))
	add_child(settings_page)
	var column := VBoxContainer.new()
	settings_page.add_child(column)
	column.add_child(InventoryScreen.label("FACILITY  /  SETTINGS", 23))
	var controls := MechanicalSettingsPanel.new()
	controls.settings = MechanicalInteractionSettings.new()
	controls.show_scrap_cleanup = false
	controls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var issue := ""
	if FileAccess.file_exists(MechanicalInteractionSettings.FILE_PATH):
		issue = controls.settings.load_file()
	column.add_child(controls)
	if not issue.is_empty():
		controls.message.text = issue
	var picker := FileDialog.new()
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.add_filter("*.json", "Settings snapshot")
	picker.file_selected.connect(controls.import_snapshot)
	controls.browse_requested.connect(func() -> void: picker.popup_centered_ratio(0.7))
	settings_page.add_child(picker)
	var actions := HBoxContainer.new()
	column.add_child(actions)
	add_button(actions, "Save settings", controls.save)
	add_button(actions, "Back", close_settings).grab_focus()

func close_settings() -> void:
	settings_page.queue_free()
	settings_page = null
	menu_page.show()
	settings_button.grab_focus()

func continue_world(path: String) -> void:
	if launching:
		return
	var candidate := WorldPersistence.load_candidate(path)
	if not candidate.ok:
		status.text = candidate.error
		return
	launching = true
	status.text = "Restoring Facility…"
	enter_facility.call_deferred(false, false, candidate.data, path)

func start(hall: bool, resume: bool) -> void:
	if launching:
		return
	launching = true
	enter_facility.call_deferred(hall, resume)

func enter_facility(hall: bool, resume: bool, data: Dictionary = {}, source_path := "") -> void:
	var tree := get_tree()
	var facility := FACILITY.instantiate()
	facility.enter_at_hall = hall
	facility.resume_equipment_checkpoint = resume
	facility.equipment_checkpoint_path = legacy_path
	facility.world_save_path = save_path
	# The authored Hall seeds three locker items before overlaying the saved layout.
	# Bare development Facilities were built without these authored entities.
	if not data.is_empty():
		facility.load_approved_layout = data.entities.authored.has("RD017-TOOLS")
	facility.pending_world = data
	facility.preserve_recovery_copy = source_path == save_path + ".bak"
	if not data.is_empty() or resume:
		facility.world_restored.connect(finish_restore.bind(facility), CONNECT_ONE_SHOT)
	tree.root.add_child(facility)
	if data.is_empty() and not resume:
		tree.current_scene = facility
		queue_free()
	else:
		hide()

func finish_restore(issue: String, facility: Node) -> void:
	if issue.is_empty():
		get_tree().current_scene = facility
		queue_free()
		return
	facility.get_parent().remove_child(facility)
	facility.queue_free()
	launching = false
	status.text = "Restore failed · " + issue
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
