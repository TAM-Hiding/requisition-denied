class_name WorkshopEquipmentPanel
extends VBoxContainer

var screen: InventoryScreen
var socket_button := Button.new()
var caption: Label
var rail: Panel
var status: Label
var cards: Array[Button] = []
var markers: Array[Panel] = []
var highlight: Panel
var displacement: Array[Label] = []
var menu: PopupMenu
var pressed_actions: Dictionary[int, Callable] = {}

func _ready() -> void:
	add_theme_constant_override("separation", 5)
	socket_button.tooltip_text = "Draw, stow or assign the chassis socket."
	socket_button.pressed.connect(socket_menu)
	add_child(socket_button)
	caption = InventoryScreen.label("TOOL BELT", 17)
	caption.mouse_filter = Control.MOUSE_FILTER_PASS
	caption.tooltip_text = "Right-click for belt actions."
	caption.gui_input.connect(rail_input)
	add_child(caption)
	rail = Panel.new()
	rail.custom_minimum_size = Vector2(340, 107)
	rail.add_theme_stylebox_override("panel", InventoryScreen.style(Color("#162428")))
	add_child(rail)
	rail.resized.connect(layout_rail)
	rail.gui_input.connect(rail_input)
	rail.set_drag_forwarding(Callable(), can_rail_drop, drop_on_rail)
	highlight = Panel.new()
	highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	highlight.hide()
	rail.add_child(highlight)
	status = InventoryScreen.label("", 13)
	status.clip_text = true
	add_child(status)
	menu = PopupMenu.new()
	menu.id_pressed.connect(func(id: int) -> void:
		if pressed_actions.has(id):
			finish(pressed_actions[id].call()))
	add_child(menu)

func workshop() -> WorkshopEquipment:
	return screen.actor.equipment.workshop

func refresh() -> void:
	for card in cards:
		rail.remove_child(card)
		card.queue_free()
	cards.clear()
	for marker in markers:
		rail.remove_child(marker)
		marker.queue_free()
	markers.clear()
	highlight.hide()
	clear_displacement()
	var socket := workshop().thigh_socket
	socket_button.visible = is_instance_valid(socket)
	if socket_button.visible:
		var contents := socket.storage.items()
		var keys := workshop().bindings.keys().filter(func(k: int) -> bool: return workshop().bindings[k] == socket.definition.object_id)
		socket_button.text = "Right thigh   /   %s%s" % [contents[0].definition.display_name if not contents.is_empty() else "Empty", "    " + str(keys) if not keys.is_empty() else ""]
	var belt := workshop().belt
	if not is_instance_valid(belt):
		caption.text = "TOOL BELT"
		var held := screen.actor.equipment.held_item() as WorkshopWearable
		status.text = "Drag a belt here to wear it."
		if is_instance_valid(held) and held.mounting_cells > 0:
			var wear := Button.new()
			wear.text = "Wear service belt"
			wear.set_meta(&"rail_position", Vector2i(0, 1))
			wear.set_drag_forwarding(Callable(), can_rail_drop, drop_on_rail)
			wear.pressed.connect(func() -> void: finish(workshop().wear(held)))
			rail.add_child(wear)
			cards.append(wear)
		layout_rail()
		return
	caption.text = "TOOL BELT   /   %.2f kg" % belt.mass
	status.text = "Drag attachments to move them. Right-click for actions."
	for cell in belt.mounting_cells:
		var marker := Panel.new()
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var style := InventoryScreen.style(Color("#1d3033"))
		style.border_color = Color("#344b4f")
		marker.add_theme_stylebox_override("panel", style)
		marker.set_meta(&"rail_position", Vector2i(cell, 1))
		rail.add_child(marker)
		markers.append(marker)
	for attachment: WorkshopWearable in belt.mounts:
		var card := Button.new()
		card.set_meta(&"rail_position", Vector2i(belt.mounts[attachment].x, attachment.footprint))
		var fill := Color("#4a4436") if not attachment.accepted_tools.is_empty() else Color("#34483d")
		card.add_theme_stylebox_override("normal", InventoryScreen.style(fill))
		card.add_theme_stylebox_override("hover", InventoryScreen.style(fill.lightened(0.14)))
		card.add_theme_stylebox_override("pressed", InventoryScreen.style(fill.lightened(0.23)))
		var badge := EquipmentGlyph.new()
		badge.item = attachment
		card.add_child(badge)
		badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		badge.offset_left = -32
		badge.offset_top = -23
		card.tooltip_text = attachment.definition.display_name
		card.gui_input.connect(module_input.bind(attachment))
		card.set_drag_forwarding(module_drag.bind(attachment, card), can_card_drop.bind(card), drop_on_card.bind(card))
		rail.add_child(card)
		cards.append(card)
		var contents := attachment.storage.items()
		var tools := FlowContainer.new()
		tools.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tools.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		tools.offset_top = 23
		card.add_child(tools)
		for item in contents:
			var tool := Button.new()
			tool.custom_minimum_size = Vector2(33, 34)
			tool.tooltip_text = item.definition.display_name
			tools.add_child(tool)
			var glyph := EquipmentGlyph.new()
			glyph.item = item
			tool.add_child(glyph)
			glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			tool.gui_input.connect(tool_input.bind(attachment, item))
			tool.set_drag_forwarding(tool_drag.bind(item), can_card_drop.bind(tool), drop_on_card.bind(tool))
		var kind := "HOLSTER" if not attachment.accepted_tools.is_empty() else "POUCH"
		var keys := PackedStringArray()
		for digit in range(2, 10):
			if workshop().bindings.get(digit) == attachment.definition.object_id:
				keys.append(str(digit))
		var title := InventoryScreen.label(kind if keys.is_empty() else "%s  [%s]" % [kind, "/".join(keys)], 11)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		title.offset_top = 5
		card.add_child(title)
		if contents.is_empty():
			var empty := InventoryScreen.label("EMPTY", 11)
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
			empty.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
			empty.offset_top = 35
			card.add_child(empty)
	rail.move_child(highlight, -1)
	layout_rail()

func layout_rail() -> void:
	var belt := workshop().belt
	var count := belt.mounting_cells if is_instance_valid(belt) else 1
	var width := (rail.size.x - 8.0) / count
	for node in markers:
		var offset: Vector2i = node.get_meta(&"rail_position")
		node.position = Vector2(4.0 + offset.x * width, 5)
		node.size = Vector2(width - 3.0, rail.size.y - 10)
	for node in cards:
		var offset: Vector2i = node.get_meta(&"rail_position")
		node.position = Vector2(4.0 + offset.x * width, 5)
		node.size = Vector2(width * offset.y - 3.0, rail.size.y - 10)

func tool_drag(_at: Vector2, item: InteractableObject) -> Variant:
	return screen.start_item_drag(item, self)

func module_drag(at: Vector2, item: WorkshopWearable, card: Button) -> Variant:
	var offset := clampi(floori(at.x / maxf(card.size.x, 1) * item.footprint), 0, item.footprint - 1)
	return screen.start_item_drag(item, self, offset)

func can_card_drop(at: Vector2, data: Variant, card: Control) -> bool:
	return can_rail_drop(card.global_position + at - rail.global_position, data)

func drop_on_card(at: Vector2, data: Variant, card: Control) -> void:
	drop_on_rail(card.global_position + at - rail.global_position, data)

func rail_cell(at: Vector2) -> int:
	return clampi(floori((at.x - 4) / maxf(rail.size.x - 8, 1) * workshop().belt.mounting_cells), 0, workshop().belt.mounting_cells - 1)

func occupant(cell: int) -> WorkshopWearable:
	var belt := workshop().belt
	for attachment: WorkshopWearable in belt.mounts:
		var start := belt.mounts[attachment].x
		if cell >= start and cell < start + attachment.footprint:
			return attachment
	return null

func destination(at: Vector2, data: Variant) -> Dictionary:
	var item := screen.drag_item(data)
	if item == null:
		return {}
	if not workshop().available():
		if item is WorkshopWearable and item.mounting_cells > 0:
			return {"issue": "", "cell": 0, "footprint": 1, "action": workshop().wear.bind(item)}
		return {"issue": "Wear a service belt first.", "cell": 0, "footprint": 1}
	var belt := workshop().belt
	var cell := rail_cell(at)
	if item is WorkshopWearable and item.footprint > 0:
		var module := item as WorkshopWearable
		var direction := belt.mounts[module].y if belt.mounts.has(module) else 0
		var start := cell - int(data.get("offset", 0))
		var plan := workshop().plan_rearrangement(module, start, direction)
		plan.merge({"cell": start, "footprint": module.footprint, "action": workshop().rearrange.bind(module, start, direction)})
		return plan
	var attachment := occupant(cell)
	if attachment == null:
		return {"issue": "No pouch or holster at this position.", "cell": cell, "footprint": 1}
	return {"issue": workshop().storage_issue(item, attachment.storage),
		"cell": belt.mounts[attachment].x, "footprint": attachment.footprint,
		"action": workshop().store_in.bind(item, attachment)}

func can_rail_drop(at: Vector2, data: Variant) -> bool:
	var target := destination(at, data)
	if target.is_empty():
		return false
	var count := workshop().belt.mounting_cells if workshop().available() else 1
	var cell_width := (rail.size.x - 8.0) / count
	var valid: bool = target.issue.is_empty()
	var first := clampi(target.cell, 0, count - 1)
	var last := clampi(target.cell + target.footprint, first + 1, count)
	highlight.position = Vector2(4 + first * cell_width, 5)
	highlight.size = Vector2((last - first) * cell_width - 3, rail.size.y - 10)
	var frame := InventoryScreen.style(Color("#50765f54") if valid else Color("#9b493c60"))
	frame.border_color = Color("#8ad6af") if valid else Color("#f08e7c")
	frame.set_border_width_all(2)
	highlight.add_theme_stylebox_override("panel", frame)
	highlight.show()
	clear_displacement()
	if valid and target.has("mounts"):
		for module: WorkshopWearable in target.mounts:
			var next: Vector2i = target.mounts[module]
			if not workshop().belt.mounts.has(module) or workshop().belt.mounts[module] == next:
				continue
			if module == screen.drag_item(data):
				continue
			var outline := InventoryScreen.label(module.definition.display_name, 11)
			outline.clip_text = true
			outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
			outline.position = Vector2(4 + next.x * cell_width, rail.size.y - 29)
			outline.size = Vector2(module.footprint * cell_width - 3, 24)
			var planned := InventoryScreen.style(Color("#3e585c"))
			planned.set_content_margin_all(4)
			outline.add_theme_stylebox_override("normal", planned)
			rail.add_child(outline)
			displacement.append(outline)
	status.text = "Release to place." if valid else "DENIED · " + target.issue
	return valid

func drop_on_rail(at: Vector2, data: Variant) -> void:
	var target := destination(at, data)
	if not target.is_empty() and target.issue.is_empty():
		var issue: String = target.action.call()
		screen.transfer_finished.call_deferred(issue)

func clear_displacement() -> void:
	for label in displacement:
		rail.remove_child(label)
		label.queue_free()
	displacement.clear()

func _process(_delta: float) -> void:
	if highlight.visible and (not get_viewport().gui_is_dragging() or not rail.get_global_rect().has_point(get_global_mouse_position())):
		highlight.hide()
		clear_displacement()
		if workshop().available():
			status.text = "Drag attachments to move them. Right-click for actions."

func socket_menu() -> void:
	var socket := workshop().thigh_socket
	menu.clear()
	pressed_actions.clear()
	for item in socket.storage.items():
		add_action("Draw " + item.definition.display_name, workshop().retrieve_to_hand.bind(socket, item))
	var held := screen.actor.equipment.held_item()
	if held != null:
		add_action("Dock held item", workshop().store_in.bind(held, socket))
	binding_actions(socket)
	open_menu()

func module_input(event: InputEvent, attachment: WorkshopWearable) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	screen.select_item(attachment)
	status.text = "%s · %d cell(s) · %.2f kg" % [attachment.definition.display_name, attachment.footprint, attachment.mass]
	if event.button_index != MOUSE_BUTTON_RIGHT:
		return
	menu.clear()
	pressed_actions.clear()
	var held := screen.actor.equipment.held_item()
	if is_instance_valid(held) and not held is WorkshopWearable:
		add_action("Store held item here", workshop().store_in.bind(held, attachment))
	add_action("Move to satchel", workshop().detach.bind(attachment, false))
	add_action("Place on floor", workshop().detach.bind(attachment, true))
	if attachment.reversible:
		var place := workshop().belt.mounts[attachment]
		add_action("Reverse orientation", workshop().install.bind(attachment, place.x, 180 - place.y))
	binding_actions(attachment)
	open_menu()

func binding_actions(attachment: WorkshopWearable) -> void:
	menu.add_separator()
	for digit in range(2, 10):
		var assigned: bool = workshop().bindings.get(digit) == attachment.definition.object_id
		add_action(("Clear " if assigned else "Assign ") + str(digit), workshop().assign.bind(digit, null if assigned else attachment))

func tool_input(event: InputEvent, attachment: WorkshopWearable, item: InteractableObject) -> void:
	if not event is InputEventMouseButton or not event.pressed:
		return
	screen.select_item(item)
	if event.button_index != MOUSE_BUTTON_RIGHT:
		return
	menu.clear()
	pressed_actions.clear()
	add_action("Draw tool", workshop().retrieve_to_hand.bind(attachment, item))
	add_action("Move to satchel", workshop().to_satchel.bind(item))
	open_menu()

func add_action(title: String, action: Callable) -> void:
	var id := pressed_actions.size()
	pressed_actions[id] = action
	menu.add_item(title, id)

func open_menu() -> void:
	menu.position = Vector2i(get_viewport().get_mouse_position())
	menu.popup()

func finish(issue: String) -> void:
	screen.transfer_finished(issue)

func rail_input(event: InputEvent) -> void:
	if not workshop().available() or not event is InputEventMouseButton or not event.pressed or event.button_index != MOUSE_BUTTON_RIGHT:
		return
	menu.clear()
	pressed_actions.clear()
	add_action("Take off belt into satchel", workshop().take_off.bind(false))
	add_action("Place belt on floor", workshop().take_off.bind(true))
	open_menu()
