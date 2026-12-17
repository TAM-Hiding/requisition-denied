class_name InventoryScreen
extends CanvasLayer
signal opening
signal search_requested(item: InteractableObject)
var actor: OtisController
var construct_pilot: OemPilot
var mounted := preload("res://scripts/inventory/mounted_provider.gd").new()
var title: Label
var headers: HBoxContainer
var footer: Label
var active := false
var panel: PanelContainer
var preview: InventoryPreview
var bag: BagView
var bag_panel: VBoxContainer
var view_toggle: Button
var _preview_column: VBoxContainer
var belt_panel: WorkshopEquipmentPanel
var satchel_surface: PanelContainer
var grid_expanded := false
var satchel_drop_tint: StyleBoxFlat
var _dump_sequence := false
var grid: GridContainer
var grid_scroll: ScrollContainer
var collapse: Button
var load_label: Label
var details: Label
var feedback: Label
var slot_button: Button
var popup: PopupMenu
var selected: InteractableObject
var turn_left := false
var turn_right := false
var previous_mouse_mode: int
var previous_suspension := false
var _hud: Control

func _ready() -> void:
	layer = 12
	register_action(&"inventory_toggle", KEY_T)
	register_action(&"inventory_rotate_left", KEY_Q)
	register_action(&"inventory_rotate_right", KEY_E)
	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", style(Color("#101b20"), 0))
	add_child(panel)
	var margin := MarginContainer.new()
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 26)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	margin.add_child(content)
	var header := HBoxContainer.new()
	content.add_child(header)
	title = label("PERSONNEL STORAGE  /  OTIS", 22)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "CLOSE  [T / ESC]"
	close.pressed.connect(hide_inventory)
	header.add_child(close)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 20)
	content.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 210
	left.add_theme_constant_override("separation", 16)
	columns.add_child(left)
	left.add_child(label("EQUIPMENT", 17))
	slot_button = Button.new()
	slot_button.custom_minimum_size = Vector2(210, 64)
	slot_button.gui_input.connect(func(event: InputEvent) -> void:
		if construct_pilot:
			mounted.inspect_hand(event)
		else:
			entry_input(event, actor.equipment.held_item()))
	left.add_child(slot_button)
	slot_button.set_drag_forwarding(held_drag, Callable(), Callable())
	load_label = label("", 15)
	left.add_child(load_label)
	details = label("Select an item to inspect its storage record.", 14)
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.custom_minimum_size.x = 200
	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(details)
	left.add_child(detail_scroll)
	var centre := VBoxContainer.new()
	_preview_column = centre
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_stretch_ratio = 1.1
	columns.add_child(centre)
	preview = InventoryPreview.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	centre.add_child(preview)
	var rotate_hint := label("Q / E   ROTATE CHASSIS", 14)
	centre.add_child(rotate_hint)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 390
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.45
	columns.add_child(right)
	belt_panel = WorkshopEquipmentPanel.new()
	belt_panel.screen = self
	right.add_child(belt_panel)
	headers = HBoxContainer.new()
	right.add_child(headers)
	var satchel_header := label("SATCHEL", 17)
	satchel_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	headers.add_child(satchel_header)
	var checkpoint := Button.new()
	checkpoint.text = "Save equipment"
	checkpoint.tooltip_text = "Legacy equipment export. Save the whole Facility at the administrative terminal."
	checkpoint.pressed.connect(save_checkpoint)
	headers.add_child(checkpoint)
	view_toggle = Button.new()
	view_toggle.text = "Hide bag"
	view_toggle.pressed.connect(toggle_view)
	headers.add_child(view_toggle)
	satchel_surface = PanelContainer.new()
	satchel_surface.size_flags_vertical = Control.SIZE_EXPAND_FILL
	satchel_surface.set_drag_forwarding(Callable(), can_drop_satchel, drop_satchel)
	right.add_child(satchel_surface)
	satchel_drop_tint = style(Color("#182629"))
	satchel_drop_tint.set_content_margin_all(5)
	satchel_surface.add_theme_stylebox_override("panel", satchel_drop_tint)
	var satchel_contents := VBoxContainer.new()
	satchel_surface.add_child(satchel_contents)
	satchel_contents.set_drag_forwarding(Callable(), can_drop_satchel, drop_satchel)
	bag_panel = VBoxContainer.new()
	bag_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_panel.set_drag_forwarding(Callable(), can_drop_satchel, drop_satchel)
	satchel_contents.add_child(bag_panel)
	bag = BagView.new()
	bag.sound_source = actor.equipment.rig().satchel_visual
	bag.container = actor.equipment.container
	bag.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag.custom_minimum_size.y = 116
	bag.item_selected.connect(select_item)
	bag.context_requested.connect(bag_context)
	bag.dump_requested.connect(dump_bag)
	bag.drag_drop_requested.connect(drop_from_opening)
	bag.set_drag_forwarding(Callable(), can_drop_satchel, drop_satchel)
	bag_panel.add_child(bag)
	var idle_hint := "Drag items to the belt  ·  MMB turn bag  ·  RMB actions"
	var bag_hint := label(idle_hint, 12)
	bag.manipulation_changed.connect(func(hint: String) -> void:
		bag_hint.text = idle_hint if hint.begins_with("SELECT AN ITEM") else hint)
	bag_hint.clip_text = true
	bag_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bag_panel.add_child(bag_hint)
	collapse = Button.new()
	collapse.pressed.connect(func() -> void: set_grid_expanded(not grid_expanded))
	satchel_contents.add_child(collapse)
	grid_scroll = ScrollContainer.new()
	grid_scroll.custom_minimum_size.y = 100
	grid_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid_scroll.set_drag_forwarding(Callable(), can_drop_satchel, drop_satchel)
	satchel_contents.add_child(grid_scroll)
	grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	grid.set_drag_forwarding(Callable(), can_drop_satchel, drop_satchel)
	grid_scroll.add_child(grid)
	set_grid_expanded(false)
	feedback = label("Right-click an entry for available actions.", 15)
	content.add_child(feedback)
	footer = label("", 12)
	content.add_child(footer)
	configure_body(false)
	popup = PopupMenu.new()
	popup.id_pressed.connect(perform_action)
	add_child(popup)
	panel.hide()

static func register_action(action: StringName, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)

static func style(color: Color, border: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = Color("#526467")
	box.set_border_width_all(border)
	box.set_content_margin_all(12)
	return box

static func label(text: String, size: int) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_size_override("font_size", size)
	result.add_theme_color_override("font_color", Color("#c9d8d4"))
	return result

func configure_body(machine: bool) -> void:
	title.text = "MOUNTED EQUIPMENT" if machine else "PERSONNEL STORAGE  /  OTIS"
	footer.text = "Drag a slot heading onto another to exchange shortcuts.   1  Hands    2–6  Draw" if machine else "PERSONAL STORAGE IS A PRIVILEGE. CONTAINER RATINGS ARE ENFORCED."
	for control: Control in [_preview_column, belt_panel, headers, collapse]:
		control.visible = not machine
	if machine:
		bag_panel.hide()
		slot_button.set_drag_forwarding(mounted.drag_hand, mounted.can_drop, mounted.drop)
	else:
		slot_button.set_drag_forwarding(held_drag, Callable(), Callable())
	grid.columns = 2 if machine else 3
	set_grid_expanded(machine)
	selected = null
	details.text = "Select an item to inspect its storage record."
	feedback.text = "Drag items between slots or to the active hand." if machine else "Right-click an entry for available actions."

func show_construct(pilot: OemPilot, hud: Control) -> void:
	if active or not is_instance_valid(pilot.control):
		return
	pilot.pause_input()
	construct_pilot = pilot
	pilot.loadout.visible = true
	pilot.loadout._swap = 0
	_hud = hud
	opening.emit()
	previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	active = true
	configure_body(true)
	panel.show()
	hud.hide()
	mounted.open(self, pilot)

func show_inventory(hud: Control) -> bool:
	if active or not actor.controls_enabled or actor.equipment.dumping or _dump_sequence:
		return false
	_hud = hud
	opening.emit()
	previous_mouse_mode = Input.mouse_mode
	previous_suspension = actor.placement.input_suspended
	actor.set_tool_aiming(false)
	actor.placement.set_input_suspended(true)
	actor.controls_enabled = false
	actor.equipment.presentation.set_station_active(true)
	active = true
	panel.show()
	_hud.hide()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()
	open_bag()
	return true

func hide_inventory(force := false) -> void:
	if _dump_sequence and not force:
		return
	if not active:
		return
	if get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
	if construct_pilot:
		mounted.close()
		construct_pilot = null
		configure_body(false)
		active = false
		panel.hide()
		_hud.show()
		Input.mouse_mode = previous_mouse_mode
		return
	bag.close()
	bag_panel.hide()
	_preview_column.show()
	set_grid_expanded(false)
	view_toggle.text = "Hide bag"
	belt_panel.menu.hide()
	active = false
	turn_left = false
	turn_right = false
	popup.hide()
	panel.hide()
	_hud.show()
	actor.controls_enabled = true
	actor.placement.set_input_suspended(previous_suspension)
	actor.equipment.presentation.set_station_active(false)
	Input.mouse_mode = previous_mouse_mode

func route(event: InputEvent) -> void:
	if not active:
		return
	if construct_pilot:
		construct_pilot.optics._inputs.capture(event)
		if event.is_action_pressed("inventory_toggle") or event.is_action_pressed("ui_cancel"):
			hide_inventory()
		elif event is InputEventKey and event.pressed and not event.echo:
			mounted.key(event)
		elif event is InputEventMouse:
			return # Let Control handle clicks and drag-and-drop.
		get_viewport().set_input_as_handled()
		return
	if _dump_sequence:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and bag.active and not get_viewport().gui_is_dragging() and not bag.get_global_rect().has_point(event.position):
		var outgoing := bag.take_pointer_transfer()
		if outgoing != null:
			bag.force_drag({"item": outgoing, "offset": 0}, drag_preview(outgoing))
	# Finish drops here before the embedded 3D viewport consumes the release.
	if event is InputEventMouse and bag.active and bag.get_global_rect().has_point(event.position) and get_viewport().gui_is_dragging():
		var data: Variant = get_viewport().gui_get_drag_data()
		if drag_item(data) != null:
			var allowed := can_drop_satchel(Vector2.ZERO, data)
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
				if allowed:
					drop_satchel(Vector2.ZERO, data)
				get_viewport().gui_cancel_drag()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
		if not bag.get_global_rect().has_point(event.position):
			bag.release_right(false)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if not bag.get_global_rect().has_point(event.position) and not get_viewport().gui_is_dragging():
			bag.finish_pointer_drag()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed:
		bag.orbiting = false
	if event.is_action_pressed("inventory_toggle") or event.is_action_pressed("ui_cancel"):
		if not event.is_echo():
			hide_inventory()
		get_viewport().set_input_as_handled()
	elif event.is_action("inventory_rotate_left"):
		turn_left = event.is_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action("inventory_rotate_right"):
		turn_right = event.is_pressed()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventAction:
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if construct_pilot:
		mounted.sync()
		return
	if active:
		preview.pivot.rotation.y += (float(turn_right) - float(turn_left)) * delta * 1.6
		if not get_viewport().gui_is_dragging() or not satchel_surface.get_global_rect().has_point(satchel_surface.get_global_mouse_position()):
			satchel_drop_tint.border_color = Color("#526467")

func set_grid_expanded(expanded: bool) -> void:
	grid_expanded = expanded
	grid_scroll.visible = expanded
	collapse.text = "Item grid  ▾" if expanded else "Item grid  ▸"

func open_bag() -> void:
	bag.selected = selected if actor.equipment.container.contains(selected) else null
	var issue := bag.open()
	bag_panel.visible = issue.is_empty()
	view_toggle.text = "Hide bag" if bag.active else "Show bag"
	if not issue.is_empty():
		feedback.text = "DENIED · " + issue
		set_grid_expanded(true)

func toggle_view() -> void:
	if _dump_sequence:
		return
	if bag.active:
		bag.close()
		bag_panel.hide()
		view_toggle.text = "Show bag"
		set_grid_expanded(true)
	else:
		set_grid_expanded(false)
		open_bag()

func drag_item(data: Variant) -> InteractableObject:
	if not data is Dictionary:
		return null
	var item: Variant = data.get("item")
	return item if item is InteractableObject and is_instance_valid(item) else null

func drag_preview(item: InteractableObject) -> Control:
	var tile := HBoxContainer.new()
	var glyph := EquipmentGlyph.new()
	glyph.item = item
	glyph.custom_minimum_size = Vector2(54, 37)
	tile.add_child(glyph)
	tile.add_child(label(item.definition.display_name, 14))
	return tile

func start_item_drag(item: InteractableObject, source: Control, offset := 0) -> Variant:
	if not is_instance_valid(item) or _dump_sequence:
		return null
	source.set_drag_preview(drag_preview(item))
	return {"item": item, "offset": offset}

func held_drag(_at: Vector2) -> Variant:
	return start_item_drag(actor.equipment.held_item(), slot_button)

func grid_drag(_at: Vector2, item: InteractableObject, button: Button) -> Variant:
	return start_item_drag(item, button)

func can_drop_satchel(_at: Vector2, data: Variant) -> bool:
	if construct_pilot: return false
	var item := drag_item(data)
	if item == null:
		return false
	var issue := actor.equipment.workshop.satchel_issue(item)
	satchel_drop_tint.border_color = Color("#8ad6af") if issue.is_empty() else Color("#f08e7c")
	feedback.text = "Release to store in satchel." if issue.is_empty() else "DENIED · " + issue
	return issue.is_empty()

func drop_satchel(_at: Vector2, data: Variant) -> void:
	if construct_pilot: return
	var item := drag_item(data)
	if item != null:
		transfer_finished.call_deferred(actor.equipment.workshop.to_satchel(item))

func transfer_finished(issue: String) -> void:
	if not issue.is_empty():
		feedback.text = "DENIED · " + issue
		return
	actor.equipment.presentation.set_station_active(true)
	refresh()
	feedback.text = "Equipment updated."

func save_checkpoint() -> void:
	var bench := actor.get_parent().get("equipment_bench") as WorkshopEquipmentBench
	var path: String = actor.get_parent().equipment_checkpoint_path
	var issue := "Engineering Test Hall station unavailable." if bench == null else EquipmentCheckpoint.save(bench, path)
	feedback.text = "CHECKPOINT SAVED · %s · Import legacy equipment from the menu" % EquipmentCheckpoint.saved_at(path) if issue.is_empty() else "SAVE DENIED · " + issue

func select_item(item: InteractableObject) -> void:
	selected = item
	if not construct_pilot: bag.selected = item
	if bag.active:
		bag.interior.selected = item if bag.container.contains(item) else null
		bag.interior.highlight()
	var record := InventoryItem.from_body(item)
	var size := record.dimensions()
	details.text = "%s\n%s\n\n%s\n%.2f kg · %.2f L\n%.0f × %.0f × %.0f mm" % [
		item.definition.display_name, item.definition.object_id, item.definition.condition,
		item.mass, record.volume_m3() * 1000, size.x * 1000, size.y * 1000, size.z * 1000]
	if item is FasteningTool:
		details.text += "\n\n%s\nMAGAZINE %d / %d\nRESERVE %d\n%s MODE" % [
			item.GRADES[item.grade_index].title, item.rounds.size(), item.CAPACITY, item.recovered.size(),
			"REMOVE" if item.removing else "INSTALL"]
	else:
		for key in item.definition.properties.keys().slice(0, 5):
			if key != "inventory_icon":
				details.text += "\n%s  %s" % [key, str(item.definition.properties[key]).left(100)]

func refresh() -> void:
	if construct_pilot:
		mounted.sync()
		return
	var reopen := bag.active
	if reopen:
		bag.close()
	var equipment := actor.equipment
	var container := equipment.container
	var mass := actor.carrying_loads()
	load_label.text = "CARRIED  %.2f kg\nLIFT RATING  %.2f kg\nCENTER LIFT  %.2f kg\nINVENTORY  %.2f kg\nEQUIPPED  %.2f kg\nEXTERNAL HOLD  %.2f kg\n\nVOLUME  %.1f / %.1f L\nCONTAINER RATING  %.1f kg" % [
		mass.total, actor.placement.lift_capacity(), actor.placement.available_capacity(), mass.inventory, mass.equipped, mass.external,
		container.volume_m3() * 1000, container.definition.effective_capacity_m3() * 1000, container.definition.maximum_mass_kg]
	load_label.text += "\nNOMINAL  %.0f L%s" % [container.definition.capacity_m3 * 1000,
		" · EXPANDED" if container.volume_m3() > container.definition.capacity_m3 else ""]
	var held := equipment.held_item()
	var hand_title := "CARRYING" if held != null and held.compatible_equipment_slots().has(&"carry") else "TOOL SLOT"
	slot_button.text = hand_title + "\n" + (held.definition.display_name if held != null else "Empty")
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for item in container.items():
		var button := item_tile(item)
		button.gui_input.connect(entry_input.bind(item))
		button.set_drag_forwarding(grid_drag.bind(item, button), can_drop_satchel, drop_satchel)
		grid.add_child(button)
	preview.refresh(actor)
	belt_panel.refresh()
	if reopen:
		bag.selected = selected if actor.equipment.container.contains(selected) else null
		var issue := bag.open()
		if not issue.is_empty():
			feedback.text = issue

func item_tile(item: InteractableObject) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(98, 77)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = "%s · %.2f kg" % [item.definition.display_name, item.mass]
	button.add_theme_stylebox_override("normal", style(Color("#243439")))
	var glyph := EquipmentGlyph.new()
	glyph.item = item
	glyph.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	glyph.offset_bottom = 42
	button.add_child(glyph)
	var name_label := label(item.definition.display_name, 11)
	name_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	name_label.offset_top = 43
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(name_label)
	return button

func entry_input(event: InputEvent, item: InteractableObject) -> void:
	if not event is InputEventMouseButton or not event.pressed or not is_instance_valid(item):
		return
	select_item(item)
	if event.button_index != MOUSE_BUTTON_RIGHT:
		return
	popup.clear()
	if PhysicalContainer.contents_of(item) != null:
		popup.add_item("Open / search", 6)
	if item is WorkshopWearable and item.mounting_cells > 0:
		popup.add_item("Wear belt", 5)
	if actor.equipment.held_item() == item:
		popup.add_item("Stow", 1)
		popup.add_item("Drop into world", 2)
	else:
		if actor.equipment.equipment_slot(item) != &"":
			popup.add_item("Equip", 0)
		elif item.can_hand_carry():
			popup.add_item("Carry in hand", 7)
		popup.add_item("Retrieve into world", 2)
	popup.position = Vector2i(get_viewport().get_mouse_position())
	popup.popup()

func perform_action(id: int) -> void:
	if not is_instance_valid(selected) or _dump_sequence:
		return
	if id == 3:
		select_item(selected)
		feedback.text = "Inspection displayed."
		return
	if id == 4:
		return
	if id == 6:
		var target := selected
		hide_inventory()
		search_requested.emit(target)
		return
	if id == 5:
		transfer_finished(actor.equipment.workshop.wear(selected as WorkshopWearable))
		return
	var reopen := bag.active
	if reopen:
		bag.close()
	var equipment := actor.equipment
	var result := {"ok": false, "message": "Item unavailable."}
	if id == 0:
		result = equipment.equip_item(selected)
	elif id == 7:
		result = equipment.carry_item(selected)
	elif id == 1 and selected == equipment.held_item():
		result = equipment.stow()
	elif id == 2:
		result = equipment.drop() if selected == equipment.held_item() else equipment.retrieve(selected)
	feedback.text = result.message
	# A newly equipped item remains hidden behind the interface.
	equipment.presentation.set_station_active(true)
	refresh()
	if reopen:
		bag.selected = selected if equipment.container.contains(selected) else null
		var issue := bag.open()
		if not issue.is_empty():
			feedback.text = issue


func bag_context(item: InteractableObject) -> void:
	if not actor.equipment.container.contains(item):
		return
	select_item(item)
	popup.clear()
	if PhysicalContainer.contents_of(item) != null:
		popup.add_item("Open / search", 6)
	if item is WorkshopWearable and item.mounting_cells > 0:
		popup.add_item("Wear belt", 5)
	if actor.equipment.equipment_slot(item) != &"":
		popup.add_item("Equip", 0)
	elif item.can_hand_carry():
		popup.add_item("Carry in hand", 7)
	popup.add_item("Drop", 2)
	popup.add_item("Inspect", 3)
	popup.add_item("Cancel", 4)
	popup.position = Vector2i(get_viewport().get_mouse_position())
	popup.popup()

func drop_from_opening(item: InteractableObject) -> void:
	if not bag.active or not bag.interior.can_extract(item):
		return
	select_item(item)
	# Same collision-safe, transactional transfer as context-menu Drop.
	perform_action(2)

func dump_bag() -> void:
	if _dump_sequence:
		return
	_dump_sequence = true
	feedback.text = "Emptying satchel…"
	if is_instance_valid(bag.interior):
		var tween := create_tween().set_parallel()
		for body: RigidBody3D in bag.interior.proxies.values():
			tween.tween_property(body, "position", body.position + Vector3.UP * 0.04, 0.22)
		await tween.finished
	hide_inventory(true)
	var result: Dictionary = await actor.equipment.dump_container()
	_dump_sequence = false
	get_parent().call("show_feedback", result.message)
