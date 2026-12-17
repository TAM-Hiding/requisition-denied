extends RefCounted
## InventoryScreen adapter. Slot order is a projection, never a second manifest.
## A drag identifies the actual storage owner, its contents and this UI revision.
const Actions := preload("res://scripts/actions/body_actions.gd")
var screen: InventoryScreen
var pilot: OemPilot
var control: VehicleModule
var slots: Array[InteractableObject] = []
var fittings: Array[InteractableObject] = []
var revision := 0
var _snapshot: Array = []

func open(view: InventoryScreen, operator: OemPilot) -> void:
	screen = view
	pilot = operator
	control = pilot.control
	screen.title.text = "MOUNTED EQUIPMENT  /  %s" % control.definition.object_id
	sync()

func close() -> void:
	pilot.loadout.visible = false
	pilot.loadout._swap = 0
	clear_grid()
	slots.clear()
	fittings.clear()
	_snapshot.clear()
	screen = null
	control = null
	pilot = null

func clear_grid() -> void:
	revision += 1
	for child in screen.grid.get_children():
		screen.grid.remove_child(child)
		child.queue_free()

func _read() -> Array:
	if not pilot or not is_instance_valid(control) or control != pilot.control:
		return []
	var optics: OemOptics = pilot.optics
	if not optics.active():
		return []
	var machine: Dictionary = optics.world.machines.describe(control)
	if not pilot.authorized(machine):
		return []
	var rows: Array[InteractableObject] = pilot.loadout._slots(machine)
	# Detect a disconnect/reconnect even if both happen before mouse-up.
	var state := [control, optics.world.fastening.topology_revision, pilot.arm, pilot.held, pilot.equipped]
	for arm in pilot._arms:
		state.append([arm, pilot.grips[arm].held, pilot.guns[arm].item])
	for row in rows:
		var storage := PhysicalContainer.contents_of(row)
		state.append([row, row.is_queued_for_deletion(), storage, storage.accessible, storage.items()])
	var hardware: Array[InteractableObject] = []
	for part in machine.members:
		if not pilot.loadout._attached(part): continue
		match pilot.loadout._kind(part):
			"equip_rail":
				hardware.append(part)
				state.append([part, part.mounts.duplicate()])
			"equip_rack":
				hardware.append(part)
				state.append([part, part.rounds.duplicate()])
	slots = rows
	fittings = hardware
	return state

func sync() -> void:
	var current := _read()
	if current.is_empty():
		screen.hide_inventory()
		return
	if current == _snapshot: return
	_snapshot = current
	if screen.get_viewport().gui_is_dragging():
		screen.get_viewport().gui_cancel_drag()
		screen.feedback.text = "Equipment changed. Drag cancelled."
	clear_grid()
	screen.selected = null
	screen.details.text = "Select an item to inspect its storage record."
	var hand := "No arm" if not pilot.arm else "Empty"
	if pilot.held:
		hand = pilot.held.definition.display_name if pilot.held is InteractableObject else "Structural grip"
		if not pilot.equipped: hand += " · Grip"
	screen.slot_button.text = "1   ACTIVE HAND\n" + hand
	var load_kg := 0.
	for index in slots.size():
		var row := slots[index]
		var storage := PhysicalContainer.contents_of(row)
		load_kg += storage.mass_kg()
		add_slot(row, index + 2, storage)
	var summary := PackedStringArray(["STORED   %.2f kg" % load_kg, "%d mounted slots" % slots.size()])
	for i in pilot._arms.size():
		var arm: VehicleModule = pilot._arms[i]
		var cargo: PhysicsBody3D = pilot.grips[arm].held
		var label := "Free"
		if is_instance_valid(pilot.guns[arm].item):
			label = EquipmentDiagnostics.short_name(pilot.guns[arm].item)
		elif is_instance_valid(cargo):
			label = "Grip"
		summary.append("Arm %d   %s%s" % [i + 1, label, "  ◀" if pilot.arm == arm else ""])
	screen.load_label.text = "\n".join(summary)
	add_fittings()
	if slots.is_empty():
		screen.feedback.text = "No storage. Fit a dock, secure bin or rail attachment."

func add_fittings() -> void:
	for part in fittings:
		var subtitle := ""
		if part is WorkshopWearable:
			subtitle = "%d attachments" % part.mounts.size()
		else:
			var counts := PackedStringArray()
			for grade in FasteningTool.GRADES:
				var total := 0
				for bolt in part.rounds:
					if bolt.grade == grade: total += 1
				counts.append("%s × %d" % [grade.title, total])
			subtitle = "   ".join(counts)
		var detail := InventoryScreen.label(part.definition.display_name + "\n" + subtitle, 14)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		screen.grid.add_child(detail)

func add_slot(row: InteractableObject, key_code: int, storage: InventoryContainer) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	screen.grid.add_child(column)
	var header := Button.new()
	var binding := str(key_code) if key_code <= 6 else "T"
	header.text = "%s   %s\n%s   ·   %.2f / %.1f kg" % [binding, row.definition.display_name, row.definition.object_id, storage.mass_kg(), storage.definition.maximum_mass_kg]
	if storage.items().is_empty(): header.text += "   ·   Empty"
	if not storage.accessible: header.text += "   ·   Offline"
	header.tooltip_text = header.text + "\nDrag heading to exchange slot assignments."
	header.custom_minimum_size.y = 62
	header.clip_text = true
	header.add_theme_font_size_override("font_size", 14)
	header.add_theme_color_override("font_color", EquipmentDiagnostics.READY if storage.accessible else EquipmentDiagnostics.DIM)
	header.add_theme_stylebox_override("normal", InventoryScreen.style(Color("#223537")))
	column.add_child(header)
	header.set_drag_forwarding(drag.bind(row, header, row), can_drop.bind(row), drop.bind(row))
	header.pressed.connect(inspect.bind(row))
	for item in storage.items():
		var tile := screen.item_tile(item)
		column.add_child(tile)
		tile.set_drag_forwarding(drag.bind(item, tile, row), can_drop.bind(row), drop.bind(row))
		tile.pressed.connect(inspect.bind(item))

func inspect(item: InteractableObject) -> void:
	if pilot and is_instance_valid(item) and _read() == _snapshot:
		screen.select_item(item)

func inspect_hand(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and pilot.held is InteractableObject:
		inspect(pilot.held)

func key(event: InputEventKey) -> void:
	if _read() != _snapshot or screen.get_viewport().gui_is_dragging(): return
	var digit := Actions.digit(event)
	if event.shift_pressed and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
		var index := Actions.binding(event) - KEY_0
		if index < 2 or index > 6: return
		pilot.loadout.shift(index)
	elif digit == 1:
		pilot.loadout.stow()
	elif digit >= 2 and digit <= 6:
		pilot.loadout.slot(digit)
	else:
		return
	screen.feedback.text = pilot._notice

func drag_hand(at: Vector2) -> Variant:
	return drag(at, pilot.held as InteractableObject, screen.slot_button, null)

func drag(_at: Vector2, item: InteractableObject, button: Button, owner: InteractableObject) -> Variant:
	if not pilot or _read() != _snapshot or not is_instance_valid(item): return null
	var payload: Variant = screen.start_item_drag(item, button)
	if payload != null:
		payload.revision = revision
		payload.owner = owner
	return payload

func issue(data: Variant, target: InteractableObject) -> String:
	if not pilot or not data is Dictionary or data.get("revision") != revision or _read() != _snapshot:
		return "Equipment changed."
	var item := screen.drag_item(data)
	var owner: InteractableObject = data.get("owner")
	if not item or owner == target or (target and target not in slots) or (owner and owner not in slots):
		return "Choose a different mounted slot."
	if item.is_queued_for_deletion() or (owner and owner.is_queued_for_deletion()) or (target and target.is_queued_for_deletion()):
		return "Equipment unavailable."
	if owner and item == owner:
		return "" if target else "Exchange shortcuts by dropping on another slot."
	var source := PhysicalContainer.contents_of(owner)
	if owner:
		if not source.accessible or item.storage_owner != source or not source.contains(item): return "Source unavailable."
	elif pilot.held != item or not pilot.arm:
		return "Hand changed."
	if not target:
		if not pilot.arm: return "No working arm."
		if pilot.held: return "Arm occupied. Close T and select another arm."
		return ""
	if not owner and (pilot.loadout._kind(target) == "equip_dock") != (item == pilot.equipped):
		return "Use a dock for an equipped Uni-Bolt and storage for cargo."
	var destination := PhysicalContainer.contents_of(target)
	return destination.admission(item, null, source, item == pilot.equipped)

func can_drop(_at: Vector2, data: Variant, target: InteractableObject = null) -> bool:
	var reason := issue(data, target)
	if screen:
		if not reason.is_empty():
			screen.feedback.text = "DENIED · " + reason
		elif data.item == data.owner:
			screen.feedback.text = "Release to exchange shortcuts."
		else:
			screen.feedback.text = "Release to transfer."
	return reason.is_empty()

func drop(at: Vector2, data: Variant, target: InteractableObject = null) -> void:
	# Re-read on release, even after successful hover. No yield or signals
	# between removing the record and inserting into the validated destination.
	if not can_drop(at, data, target): return
	var item := screen.drag_item(data)
	var owner: InteractableObject = data.owner
	var to := slots.find(target) + 2
	var from := slots.find(owner) + 2
	if item == owner:
		pilot.loadout._swap = 0
		pilot.loadout.shift(from)
		pilot.loadout.shift(to)
	elif not target:
		pilot.loadout.slot(from, item)
	elif not owner:
		if pilot.equipped: pilot.loadout.stow(target)
		else: pilot.loadout.slot(to)
	else:
		var source := PhysicalContainer.contents_of(owner)
		var destination := PhysicalContainer.contents_of(target)
		source.commit_remove(item)
		destination.commit_insert(item)
		source.changed.emit()
		destination.changed.emit()
		screen.feedback.text = "Stored %s in %s." % [item.definition.display_name, target.definition.object_id]
		return
	screen.feedback.text = pilot._notice
