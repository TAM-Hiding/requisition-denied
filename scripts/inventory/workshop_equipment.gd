class_name WorkshopEquipment
extends Node
## Coordinates changes to the equipped belt, its live storage and the active hand.

var equipment: EquipmentController
var belt: WorkshopWearable
var bindings: Dictionary[int, StringName] = {}
var thigh_socket: WorkshopWearable
var hand_origin: InventoryContainer

func ready_to_transfer() -> bool:
	return not equipment.dumping and not equipment.placing and not equipment.actor.placement.is_active()

func available() -> bool:
	return is_instance_valid(belt)

func find_attachment(id: StringName) -> WorkshopWearable:
	if is_instance_valid(thigh_socket) and thigh_socket.definition.object_id == id:
		return thigh_socket
	if available():
		for attachment: WorkshopWearable in belt.mounts:
			if attachment.definition.object_id == id:
				return attachment
	return null

func can_wear_from_world(item: InteractableObject) -> bool:
	return ready_to_transfer() and not available() and is_instance_valid(item) and item is WorkshopWearable \
		and item.mounting_cells > 0 and item.state == InteractableObject.State.WORLD \
		and item.storage_owner == null and item.equipment_owner == null and not item.fastened \
		and item.mobility() == ObjectDefinition.Mobility.CARRYABLE and not item.has_meta(CraneRigging.ATTACHED_META)

func wear(item: WorkshopWearable, from_world := false) -> String:
	if not ready_to_transfer() or available() or not is_instance_valid(item) or item.mounting_cells == 0:
		return "Free the belt position and finish other transfers first."
	var bag := equipment.container
	if from_world:
		if not can_wear_from_world(item):
			return "This belt is unavailable."
	elif item == equipment.held_item():
		equipment.release_hand()
	elif item.storage_owner == bag and bag.accessible and bag.contains(item):
		bag.commit_remove(item)
	else:
		return "Pick up the belt or select it in the satchel first."
	belt = item
	FacilitySound.play(equipment.actor, &"belt", 0.75, equipment.rig().belt_visual.global_position)
	WorkshopWearable.keep_body(belt, equipment.actor)
	bag.changed.emit()
	return ""

func take_off(to_world: bool) -> String:
	if not ready_to_transfer() or not available():
		return "No belt available to take off."
	var item := belt
	var issue := move_out(item, to_world)
	if issue.is_empty():
		belt = null
		FacilitySound.play(equipment.actor, &"belt", 0.57, equipment.rig().belt_visual.global_position)
		equipment.container.changed.emit()
	return issue

func mount_issue(item: WorkshopWearable, cell: int, direction: int) -> String:
	if not ready_to_transfer() or not available():
		return "Equip a belt and finish other transfers first."
	var issue := belt.check_mount(item, cell, direction)
	if not issue.is_empty():
		return issue
	var bag := equipment.container
	if item == equipment.held_item() or belt.mounts.has(item) or (item.storage_owner == bag and bag.accessible and bag.contains(item)):
		return ""
	return "Take the attachment in hand or from your satchel."

func install(item: WorkshopWearable, cell: int, direction: int) -> String:
	var issue := mount_issue(item, cell, direction)
	if not issue.is_empty():
		return issue
	var bag := equipment.container
	if item == equipment.held_item():
		equipment.release_hand()
	elif item.storage_owner == bag:
		bag.commit_remove(item)
	belt.mount(item, cell, direction)
	bag.changed.emit()
	FacilitySound.play(equipment.actor, &"pouch", 0.65, equipment.rig().worn_anchor(item).global_position)
	return ""

func plan_rearrangement(item: WorkshopWearable, cell: int, direction: int) -> Dictionary:
	if not ready_to_transfer() or not available() or not is_instance_valid(item):
		return {"issue": "Equip a belt and finish other transfers first."}
	var bag := equipment.container
	if item != equipment.held_item() and not belt.mounts.has(item) and (item.storage_owner != bag or not bag.accessible or not bag.contains(item)):
		return {"issue": "Take the attachment in hand or from your satchel."}
	var mounts := BeltArrangement.place(belt, item, cell, direction)
	if mounts.is_empty():
		return {"issue": "No belt arrangement fits at this position."}
	return {"issue": "", "mounts": mounts}

func rearrange(item: WorkshopWearable, cell: int, direction: int) -> String:
	var proposal := plan_rearrangement(item, cell, direction)
	if not proposal.issue.is_empty():
		return proposal.issue
	var bag := equipment.container
	if item == equipment.held_item():
		equipment.release_hand()
	elif item.storage_owner == bag:
		bag.commit_remove(item)
	var changed_mounts: bool = belt.mounts != proposal.mounts
	belt.apply_mounts(proposal.mounts)
	bag.changed.emit()
	if changed_mounts:
		FacilitySound.play(equipment.actor, &"pouch", 0.65, equipment.rig().worn_anchor(item).global_position)
	return ""

func detach(item: WorkshopWearable, to_world: bool) -> String:
	if not ready_to_transfer() or not available() or not belt.mounts.has(item):
		return "That attachment is unavailable."
	var socket_point := equipment.rig().worn_anchor(item).global_position
	var issue := move_out(item, to_world)
	if issue.is_empty():
		FacilitySound.play(equipment.actor, &"pouch", 0.55, socket_point)
		equipment.container.changed.emit()
	return issue

func move_out(item: WorkshopWearable, to_world: bool) -> String:
	var bag := equipment.container
	var destination: Variant = null
	var issue := ""
	if to_world:
		destination = equipment.world_drops.find_pose(equipment.actor, item)
		if destination == null:
			issue = "No clear space to place the item. Move and try again."
	else:
		issue = bag.admission(item, null, null, true)
	if not issue.is_empty():
		return issue
	if item != belt:
		belt.unmount(item)
	item.equipment_owner = null
	if to_world:
		equipment.restore_world(item, destination, true)
		equipment.world_drops.remember(item, destination)
	else:
		bag.commit_insert(item)
	return ""

func assign(key: int, item: WorkshopWearable) -> String:
	if key < 2 or key > 9:
		return "Select a hotkey from 2 to 9."
	if item == null:
		bindings.erase(key)
	elif item != thigh_socket and (not available() or not belt.mounts.has(item)):
		return "Only mounted attachments can be assigned."
	else:
		bindings[key] = item.definition.object_id
	equipment.changed.emit()
	return ""

func accessible_origin(source: InventoryContainer) -> bool:
	return is_instance_valid(source) and source.accessible and (source == equipment.container or source.get_parent() == thigh_socket or (
		available() and belt.mounts.has(source.get_parent())))

func storage_issue(item: InteractableObject, destination: InventoryContainer, during_grab := false) -> String:
	if not ready_to_transfer() and not (during_grab and equipment.actor.placement.is_grabbing() and not equipment.placing and not equipment.dumping):
		return "Finish the current manipulation first."
	if not is_instance_valid(item) or not accessible_origin(destination):
		return "Storage unavailable."
	var source := item.storage_owner
	if source == null and item != equipment.held_item():
		return "Item is neither in hand nor in accessible storage."
	if source != null and not accessible_origin(source):
		return "Item is in inaccessible storage."
	return destination.admission(item, null, source)

func transfer(item: InteractableObject, destination: InventoryContainer, during_grab := false) -> String:
	var issue := storage_issue(item, destination, during_grab)
	if not issue.is_empty():
		return issue
	var source := item.storage_owner
	if source == null:
		equipment.release_hand()
	else:
		source.commit_remove(item)
	destination.commit_insert(item)
	storage_sound(item, destination, false)
	if source != null:
		source.changed.emit()
	destination.changed.emit()
	if source != equipment.container and destination != equipment.container:
		equipment.changed.emit()
	return ""

func store_in(item: InteractableObject, attachment: WorkshopWearable) -> String:
	if not is_instance_valid(attachment):
		return "That attachment is unavailable."
	return transfer(item, attachment.storage)

func satchel_issue(item: InteractableObject) -> String:
	if item is WorkshopWearable and available() and belt.mounts.has(item):
		if not ready_to_transfer():
			return "Finish the current manipulation first."
		# Mounted modules have no independent storage owner until the transaction commits.
		return equipment.container.admission(item, null, null, true)
	return storage_issue(item, equipment.container)

func to_satchel(item: InteractableObject) -> String:
	if item is WorkshopWearable and available() and belt.mounts.has(item):
		return detach(item, false)
	return transfer(item, equipment.container)

func choose(key: int) -> String:
	if key == 1 and equipment.held_item() == null:
		return ""
	var issue := key_issue(key)
	if not issue.is_empty():
		return issue
	var attachment := find_attachment(bindings.get(key, &""))
	if key == 1:
		return stow_hand()
	if equipment.held_item() != null and hand_origin == attachment.storage:
		return transfer(equipment.held_item(), attachment.storage, true)
	var item := attachment.quick_draw_item()
	if item != null:
		return retrieve_to_hand(attachment, item)
	if attachment.storage.items().is_empty() and equipment.held_item() != null:
		return transfer(equipment.held_item(), attachment.storage, true)
	return "The assigned attachment contains no accessible equipment."

func key_issue(key: int) -> String:
	var placement := equipment.actor.placement
	if equipment.dumping or equipment.placing or placement.is_seating() or (placement.is_active() and not placement.is_grabbing()):
		return "Finish the current manipulation first."
	if key != 1 and find_attachment(bindings.get(key, &"")) == null:
		return "Hotkey %d has no available attachment." % key
	return ""

func stow_hand() -> String:
	var held := equipment.held_item()
	var source := hand_origin if accessible_origin(hand_origin) else equipment.container
	var issue := source.admission(held)
	if not issue.is_empty() and source != equipment.container:
		source = equipment.container
		issue = source.admission(held)
	if not issue.is_empty():
		return "Cannot stow active equipment. " + issue
	equipment.release_hand()
	source.commit_insert(held)
	storage_sound(held, source, false)
	source.changed.emit()
	if source != equipment.container:
		equipment.changed.emit()
	return ""

func retrieve_to_hand(attachment: WorkshopWearable, item: InteractableObject) -> String:
	if not is_instance_valid(attachment) or find_attachment(attachment.definition.object_id) != attachment:
		return "Attachment unavailable."
	return equip_stored(attachment.storage, item)

func equip_stored(source: InventoryContainer, item: InteractableObject, carrying := false) -> String:
	if not is_instance_valid(item) or not accessible_origin(source) or not source.contains(item) or item.storage_owner != source \
			or not item.can_hand_carry() or (not carrying and equipment.equipment_slot(item) != &"tool") or equipment.dumping or equipment.placing:
		return "Equipment is unavailable."
	if equipment.actor.placement.is_active() and (not equipment.actor.placement.is_grabbing() or not item is FasteningTool):
		return "Finish the current manipulation first."
	var active := equipment.held_item()
	var destination := hand_origin if accessible_origin(hand_origin) else equipment.container
	if active != null:
		var issue := destination.admission(active, item if destination == source else null)
		if not issue.is_empty() and destination != equipment.container:
			destination = equipment.container
			issue = destination.admission(active)
		if not issue.is_empty():
			return "Cannot stow active equipment. " + issue
	# Complete both transfers before publishing either storage change.
	source.commit_remove(item)
	if active != null:
		equipment.release_hand()
		destination.commit_insert(active)
	equipment.equip_from_storage(item)
	hand_origin = source
	if active != null:
		storage_sound(active, destination, false)
	storage_sound(item, source, true)
	if active != null and destination != source:
		destination.changed.emit()
	source.changed.emit()
	if active == null or destination != equipment.container:
		equipment.changed.emit()
	return ""

func storage_sound(item: InteractableObject, slot: InventoryContainer, drawn: bool) -> void:
	var docked := is_instance_valid(thigh_socket) and slot == thigh_socket.storage and item is FasteningTool
	var cue := (&"dock_out" if drawn else &"dock_in") if docked else (&"tool_draw" if drawn else &"tool_stow")
	var weight := clampf(0.48 + 0.12 * item.mass, 0.48, 0.78)
	var rig := equipment.rig()
	var mount := rig.satchel_visual if slot == equipment.container else rig.worn_anchor(slot.get_parent() as WorkshopWearable)
	FacilitySound.play(equipment.actor, cue, weight, mount.global_position)

func summary() -> String:
	var active := equipment.held_item()
	var parts := PackedStringArray(["1  " + (active.definition.display_name + " · stow" if is_instance_valid(active) else "Hands")])
	for key in range(2, 10):
		if not bindings.has(key):
			continue
		var attachment := find_attachment(bindings[key])
		var title := "Unavailable"
		if is_instance_valid(attachment):
			var contents := attachment.quick_draw_item()
			title = contents.definition.display_name if contents != null else "Empty"
			if is_instance_valid(active) and hand_origin == attachment.storage:
				title = "In hand"
		parts.append("%d  %s" % [key, title])
	return "   |   ".join(parts)
