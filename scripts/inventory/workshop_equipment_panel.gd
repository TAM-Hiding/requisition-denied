class_name WorkshopEquipmentPanel
extends VBoxContainer

var screen: InventoryScreen
var source := OptionButton.new()
var mounted := OptionButton.new()
var cell := SpinBox.new()
var orientation := OptionButton.new()
var hotkey := OptionButton.new()
var active_mounts: Array[WorkshopWearable] = []
var choices: Array[InteractableObject] = []
var contents := OptionButton.new()
var cells := HBoxContainer.new()
var description := Label.new()
var readiness := Label.new()
var actions := VBoxContainer.new()
var belt_actions := HBoxContainer.new()
var wear_button: Button
const MOUNT_COLORS := [Color("#344747"), Color("#4e4432"), Color("#394737"), Color("#364454")]

func _ready() -> void:
	var title := InventoryScreen.label("TOOL BELT", 17)
	add_child(title)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(description)
	add_child(cells)
	add_child(source)
	source.item_selected.connect(func(_index: int) -> void: update_details())
	add_child(readiness)
	readiness.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wear_button = button(self, "Wear selected belt", func() -> String:
		return workshop().wear(selected() as WorkshopWearable))
	add_child(belt_actions)
	button(belt_actions, "Belt → satchel", func() -> String: return workshop().take_off(false))
	button(belt_actions, "Belt → floor", func() -> String: return workshop().take_off(true))
	add_child(actions)
	var position_row := HBoxContainer.new()
	actions.add_child(position_row)
	position_row.add_child(InventoryScreen.label("Mount cell", 14))
	cell.min_value = 1
	cell.max_value = 6
	position_row.add_child(cell)
	orientation.add_item("0°", 0)
	orientation.add_item("180°", 180)
	position_row.add_child(orientation)
	button(position_row, "Install", func() -> String:
		return workshop().install(selected() as WorkshopWearable, int(cell.value) - 1, orientation.get_selected_id()))
	actions.add_child(mounted)
	mounted.item_selected.connect(func(_index: int) -> void: update_details())
	var transfer_row := HBoxContainer.new()
	actions.add_child(transfer_row)
	button(transfer_row, "Detach → satchel", func() -> String: return workshop().detach(selected_mount(), false))
	button(transfer_row, "Detach → floor", func() -> String: return workshop().detach(selected_mount(), true))
	button(actions, "Store selected item in attachment", func() -> String:
		return workshop().store_in(selected(), selected_mount()))
	actions.add_child(contents)
	button(actions, "Equip selected attachment item", func() -> String:
		var module := selected_mount()
		var item: InteractableObject = null
		if module != null and contents.selected >= 0 and contents.selected < module.storage.items().size():
			item = module.storage.items()[contents.selected]
		return workshop().retrieve_to_hand(module, item))
	var binding_row := HBoxContainer.new()
	actions.add_child(binding_row)
	for digit in range(2, 10):
		hotkey.add_item(str(digit), digit)
	hotkey.custom_minimum_size.x = 180
	binding_row.add_child(hotkey)
	hotkey.item_selected.connect(func(_index: int) -> void: update_binding_label())
	button(binding_row, "Assign", func() -> String:
		if selected_mount() == null:
			return "Select a mounted attachment first."
		return workshop().assign(hotkey.get_selected_id(), selected_mount()))
	button(binding_row, "Clear", func() -> String: return workshop().assign(hotkey.get_selected_id(), null))
	var checkpoint := Button.new()
	checkpoint.text = "Save Hall equipment checkpoint"
	checkpoint.pressed.connect(func() -> void:
		var bench := screen.actor.get_parent().get("equipment_bench") as WorkshopEquipmentBench
		var issue := "Engineering Test Hall station unavailable." if bench == null else EquipmentCheckpoint.save(bench)
		screen.feedback.text = "Equipment checkpoint saved. Use Continue after launch." if issue.is_empty() else issue)
	add_child(checkpoint)

func button(parent: Control, title: String, operation: Callable) -> Button:
	var control := Button.new()
	control.text = title
	control.pressed.connect(func() -> void:
		var issue: String = operation.call()
		screen.refresh()
		screen.feedback.text = "Equipment updated." if issue.is_empty() else issue)
	parent.add_child(control)
	return control

func workshop() -> WorkshopEquipment:
	return screen.actor.equipment.workshop

func selected() -> InteractableObject:
	return choices[source.selected] if source.selected >= 0 and source.selected < choices.size() else null

func selected_mount() -> WorkshopWearable:
	return active_mounts[mounted.selected] if mounted.selected >= 0 and mounted.selected < active_mounts.size() else null

func refresh() -> void:
	var previous_source := selected()
	var previous_mount := selected_mount()
	choices = screen.actor.equipment.container.items()
	var hand := screen.actor.equipment.held_item()
	if hand != null:
		choices.push_front(hand)
	source.clear()
	for item in choices:
		var where := "Hands" if item == hand else "Satchel"
		source.add_item("%s · %s" % [where, item.definition.display_name])
	if choices.is_empty():
		source.add_item("Hands and satchel empty")
	elif choices.has(previous_source):
		source.select(choices.find(previous_source))
	mounted.clear()
	active_mounts.clear()
	for child in cells.get_children():
		cells.remove_child(child)
		child.queue_free()
	var belt := workshop().belt
	var equipped := is_instance_valid(belt)
	wear_button.visible = not equipped
	belt_actions.visible = equipped
	actions.visible = equipped
	description.text = "Pick up a belt or store it in the satchel, then select it here." if not equipped else "%s  ·  %.2f kg loaded" % [belt.definition.display_name, belt.mass]
	if equipped:
		cell.max_value = belt.mounting_cells
		for index in belt.mounting_cells:
			var module := occupant(index)
			var marker := Button.new()
			marker.text = str(index + 1)
			var start := belt.mounts[module].x if module != null else -1
			var color: Color = MOUNT_COLORS[start % MOUNT_COLORS.size()] if module != null else Color("#152126")
			var fill := InventoryScreen.style(color)
			fill.set_content_margin_all(8)
			marker.add_theme_stylebox_override("normal", fill)
			marker.tooltip_text = module.definition.display_name if module != null else "Free mounting cell"
			marker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			marker.pressed.connect(select_cell.bind(index, module))
			cells.add_child(marker)
			if module != null and not active_mounts.has(module):
				active_mounts.append(module)
				mounted.add_item("%d · %s" % [index + 1, module.definition.display_name])
		if active_mounts.is_empty():
			mounted.add_item("No attachments mounted")
		elif active_mounts.has(previous_mount):
			mounted.select(active_mounts.find(previous_mount))
	update_details()

func occupant(index: int) -> WorkshopWearable:
	var belt := workshop().belt
	for module: WorkshopWearable in belt.mounts:
		var start := belt.mounts[module].x
		if index >= start and index < start + module.footprint:
			return module
	return null

func select_cell(index: int, module: WorkshopWearable) -> void:
	cell.value = index + 1
	if module != null:
		mounted.select(active_mounts.find(module))
		update_details()

func update_details() -> void:
	var item := selected() as WorkshopWearable
	readiness.text = "" if item == null or item.footprint == 0 else "%d cells · %s · %.2f kg loaded" % [
		item.footprint, "0° / 180°" if item.reversible else "0° only", item.mass]
	readiness.visible = not readiness.text.is_empty()
	contents.clear()
	var module := selected_mount()
	if module != null:
		var slot := workshop().belt.mounts[module]
		description.text = "%s · %.2f kg   |   %s · %d cells · %d°" % [
			workshop().belt.definition.display_name, workshop().belt.mass, module.definition.display_name,
			module.footprint, slot.y]
		for content in module.storage.items():
			contents.add_item(content.definition.display_name)
	if contents.item_count == 0:
		contents.add_item("Attachment empty")
	update_binding_label()

func update_binding_label() -> void:
	var key := hotkey.get_selected_id()
	var id: StringName = workshop().bindings.get(key, &"")
	var attachment := workshop().find_attachment(id)
	var title := "Unassigned" if id.is_empty() else "Unavailable"
	if attachment != null:
		title = attachment.definition.display_name
	for index in hotkey.item_count:
		hotkey.set_item_text(index, str(hotkey.get_item_id(index)))
	if hotkey.selected >= 0:
		hotkey.set_item_text(hotkey.selected, "%d · %s" % [key, title])
	hotkey.tooltip_text = "Hotkey %d: %s" % [key, title]
