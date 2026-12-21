class_name ContainerSearch
extends PanelContainer
## World inspection reuses the satchel's isolated physics and extraction gate.
signal opened_container(target: InteractableObject)
var actor: OtisController
var body: InteractableObject
var bag: BagView
var title: Label
var details: Label
var hint: Label
var hover_tip := Label.new()
var feedback: Label
var stored_button: Button
var gameplay_hud: Control
var previous_suspension := false
var previous_mouse := Input.MOUSE_MODE_CAPTURED

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_left = 36
	offset_top = 28
	offset_right = -36
	offset_bottom = -28
	add_theme_stylebox_override("panel", InventoryScreen.style(Color("#142225")))
	var column := VBoxContainer.new()
	add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	title = InventoryScreen.label("", 23)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = "Close [Esc]"
	close.pressed.connect(leave)
	header.add_child(close)
	details = InventoryScreen.label("", 14)
	column.add_child(details)
	bag = BagView.new()
	bag.allow_dump = false
	bag.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag.item_selected.connect(inspect_selection)
	bag.drag_drop_requested.connect(take)
	bag.context_requested.connect(inspect_detail)
	column.add_child(bag)
	hint = InventoryScreen.label("", 13)
	bag.manipulation_changed.connect(func(message: String) -> void: hint.text = message)
	column.add_child(hint)
	var actions := HBoxContainer.new()
	column.add_child(actions)
	var take_button := Button.new()
	take_button.text = "Retrieve lifted item"
	take_button.pressed.connect(func() -> void: take(bag.selected))
	actions.add_child(take_button)
	stored_button = Button.new()
	stored_button.text = "Put held item inside"
	stored_button.pressed.connect(store_held)
	actions.add_child(stored_button)
	feedback = InventoryScreen.label("LMB drag · wheel to lift · RMB plow · MMB orbit", 14)
	column.add_child(feedback)
	hover_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hover_tip.top_level = true
	hover_tip.z_index = 5
	hover_tip.add_theme_stylebox_override("normal", InventoryScreen.style(Color("#18292d")))
	hover_tip.add_theme_font_size_override("font_size", 13)
	add_child(hover_tip)
	hover_tip.hide()
	hide()

func reachable(target: InteractableObject, opening := false) -> bool:
	if PhysicalContainer.contents_of(target) == null:
		return false
	var equipment := actor.equipment
	if target == equipment.held_item():
		return true
	if target.storage_owner == equipment.container and equipment.container.accessible and equipment.container.contains(target):
		return true
	if target.state != InteractableObject.State.WORLD or target.storage_owner != null or target.equipment_owner != null:
		return false
	if target.global_position.distance_to(actor.camera.global_position) > actor.interaction_distance + 0.08:
		return false
	if target.has_meta(&"machine_module"):
		return _accessible_opening(target)
	var query := PhysicsRayQueryParameters3D.create(actor.camera.global_position, target.global_position, 5)
	query.exclude = [actor.get_rid()]
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(query)
	if not opening:
		return not (hit.get("collider") is LockerDoor)
	return hit.is_empty() or hit.collider == target or actor.target_hit().get("collider") == target

# Casting at the center of a case would accept its side wall, even with
# a plate covering the lid. Test the extraction space as well as sight.
func _accessible_opening(target: InteractableObject) -> bool:
	var root := target.assembly_root()
	if not root or root.has_meta(CraneRigging.ATTACHED_META): return false
	if target.get_meta(&"machine_module")=="equip_rack": return false
	var shell: BoxShape3D = target.get_node("CollisionShape3D").shape
	var top := shell.size.y*.5
	var eye := actor.camera.global_position
	if target.to_local(eye).y<=top: return false
	var opening := target.to_global(Vector3.UP*top)
	var sight := PhysicsRayQueryParameters3D.create(eye,opening-target.global_basis.y*.001,7,[actor.get_rid()])
	sight.hit_from_inside = true
	var space := actor.get_world_3d().direct_space_state
	var hit := space.intersect_ray(sight)
	if hit.is_empty() or FasteningSystem.logical_body(hit.collider,hit.shape)!=target or hit.normal.dot(target.global_basis.y)<.95:
		return false
	var clearance := BoxShape3D.new()
	clearance.size = FasteningTool.ENVELOPE if target.get_meta(&"machine_module")=="equip_dock" else target.capacity
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 7
	query.exclude = [actor.get_rid()]
	query.shape = clearance
	if target.get_meta(&"machine_module")=="equip_dock":
		query.transform = target.global_transform * preload("res://scripts/inventory/machine_module.gd").DOCK_POSE.translated_local(FasteningTool.CENTER)
	else:
		query.transform = target.global_transform.translated_local(Vector3.UP*(top+.002+clearance.size.y*.5))
	return space.intersect_shape(query,1).is_empty()

func enter(target: InteractableObject, hud: Control) -> String:
	if visible or not reachable(target, true) or not actor.equipment.workshop.ready_to_transfer():
		return "Container is out of reach or currently being moved."
	body = target
	bag.sound_source = body
	if body.storage_owner == actor.equipment.container:
		bag.sound_source = actor.equipment.rig().satchel_visual
	elif body == actor.equipment.held_item():
		bag.sound_source = actor.equipment.rig().right_grip()
	bag.container = PhysicalContainer.contents_of(body)
	bag.selected = null
	var issue := bag.open()
	if not issue.is_empty():
		body = null
		return issue
	if body is PhysicalContainer:
		if not body.opened and body.interior_style != &"bin":
			FacilitySound.play(bag.sound_source, &"latch", 0.65)
			if body.lid_hinge != null:
				FacilitySound.play(bag.sound_source, &"hinge", 0.43)
		body.set_opened(true)
	elif body is WorkshopWearable:
		FacilitySound.play(bag.sound_source, &"pouch", 0.42)
	gameplay_hud = hud
	previous_suspension = actor.placement.input_suspended
	previous_mouse = Input.mouse_mode
	actor.set_tool_aiming(false)
	actor.placement.set_input_suspended(true)
	actor.controls_enabled = false
	actor.equipment.presentation.set_station_active(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.hide()
	show()
	feedback.text = "LMB drag · wheel to lift · RMB plow · MMB orbit"
	refresh_header()
	opened_container.emit(body)
	return ""

func refresh_header() -> void:
	title.text = body.definition.display_name
	details.text = PhysicalContainer.exterior(body)
	stored_button.disabled = actor.equipment.held_item() == null or actor.equipment.held_item() == body

func inspect_selection(item: InteractableObject) -> void:
	if is_instance_valid(item):
		feedback.text = "%s · %.2f kg" % [item.definition.display_name, item.mass]

func inspect_detail(item: InteractableObject) -> void:
	if body == null or not bag.container.contains(item):
		return
	var info := item.inspection_information()
	var mm := InventoryItem.from_body(item).dimensions() * 1000
	details.text = "%s  ·  %s  ·  %.2f kg  ·  %s\n%.0f × %.0f × %.0f mm\n%s" % [
		info.name, item.definition.object_id, item.mass, item.definition.condition,
		mm.x, mm.y, mm.z, str(info.description).strip_edges()]

func take(item: InteractableObject) -> void:
	if not visible or not reachable(body) or not is_instance_valid(item) or item.storage_owner != bag.container:
		feedback.text = "DENIED · Item unavailable."
		return
	if not bag.interior.can_extract(item):
		feedback.text = "DENIED · Lift the whole item through the opening first."
		return
	var equipment := actor.equipment
	var source := bag.container
	var into_hand := equipment.held_item() == null and item.can_hand_carry()
	if not into_hand:
		var issue := equipment.container.admission(item, null, source)
		if not issue.is_empty():
			feedback.text = "DENIED · " + issue
			return
	bag.close()
	source.commit_remove(item)
	if into_hand:
		equipment.equip_from_storage(item)
	else:
		equipment.container.commit_insert(item)
	source.changed.emit()
	if not into_hand:
		equipment.container.changed.emit()
	equipment.changed.emit()
	FacilitySound.play(bag.sound_source, &"pickup", 0.48)
	reopen("Retrieved %s." % item.definition.display_name)

func store_held() -> void:
	if not visible or not reachable(body):
		return
	var equipment := actor.equipment
	var item := equipment.held_item()
	if item == null or item == body:
		return
	var destination := bag.container
	var issue := destination.admission(item)
	if issue.is_empty() and body.storage_owner == equipment.container \
			and equipment.container.mass_kg() + item.mass > equipment.container.definition.maximum_mass_kg + 0.000001:
		issue = "Satchel structural mass rating exceeded."
	if not issue.is_empty():
		feedback.text = "DENIED · " + issue
		return
	bag.close()
	equipment.release_hand()
	destination.commit_insert(item)
	destination.changed.emit()
	equipment.changed.emit()
	FacilitySound.play(bag.sound_source, &"place", 0.48)
	reopen("Stored %s." % item.definition.display_name)

func reopen(message: String) -> void:
	bag.selected = null
	var issue := bag.open()
	if not issue.is_empty():
		leave()
		return
	refresh_header()
	feedback.text = message

func route(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"inventory_toggle"):
		leave()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventAction:
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not event.pressed and not bag.get_global_rect().has_point(event.position):
		if event.button_index == MOUSE_BUTTON_RIGHT:
			bag.release_right(false)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			bag.finish_pointer_drag()
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			bag.orbiting = false

func _process(_delta: float) -> void:
	if not visible:
		return
	if not reachable(body):
		leave()
		return
	var pointer := bag.get_local_mouse_position()
	if not bag.active or not Rect2(Vector2.ZERO, bag.size).has_point(pointer) or bag._dragging or bag.interior.plowing or bag.orbiting:
		hover_tip.hide()
		return
	var item := bag.interior.pick(bag.camera, pointer).get("item") as InteractableObject
	if item == null:
		hover_tip.hide()
		return
	hover_tip.text = "%s  ·  %.2f kg\n%s  ·  RMB inspect" % [item.definition.display_name, item.mass, item.definition.condition]
	hover_tip.reset_size()
	hover_tip.global_position = (get_global_mouse_position() + Vector2(14, 18)).min(get_viewport_rect().size - hover_tip.size)
	hover_tip.show()

func leave() -> void:
	if not visible:
		return
	hover_tip.hide()
	bag.close()
	if is_instance_valid(body) and body is PhysicalContainer:
		if body.opened and body.interior_style != &"bin":
			FacilitySound.play(bag.sound_source, &"latch", 0.51)
		body.set_opened(body.interior_style == &"bin")
	body = null
	hide()
	gameplay_hud.show()
	actor.controls_enabled = true
	actor.placement.set_input_suspended(previous_suspension)
	actor.equipment.presentation.set_station_active(false)
	Input.mouse_mode = previous_mouse
