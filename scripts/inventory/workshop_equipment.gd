class_name WorkshopEquipment
extends Node
## Coordinates changes to the equipped belt, its live storage and the active hand.

var equipment: EquipmentController
var belt: WorkshopWearable
var bindings: Dictionary[int, StringName] = {}
var hand_origin: InventoryContainer

func ready_to_transfer() -> bool:
	return not equipment.dumping and not equipment.placing and not equipment.actor.placement.is_active()

func available() -> bool:
	return is_instance_valid(belt)

func find_attachment(id: StringName) -> WorkshopWearable:
	if available():
		for attachment: WorkshopWearable in belt.mounts:
			if attachment.definition.object_id == id:
				return attachment
	return null

func wear(item: WorkshopWearable) -> String:
	if not ready_to_transfer() or available() or not is_instance_valid(item) or item.mounting_cells == 0:
		return "Free the belt position and finish other transfers first."
	var bag := equipment.container
	if item == equipment.held_item():
		equipment.release_hand()
	elif item.storage_owner == bag and bag.accessible and bag.contains(item):
		bag.commit_remove(item)
	else:
		return "Pick up the belt or select it in the satchel first."
	belt = item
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
		equipment.container.changed.emit()
	return issue

func install(item: WorkshopWearable, cell: int, direction: int) -> String:
	if not ready_to_transfer() or not available():
		return "Equip a belt and finish other transfers first."
	var issue := belt.check_mount(item, cell, direction)
	if not issue.is_empty():
		return issue
	var bag := equipment.container
	if item == equipment.held_item():
		equipment.release_hand()
	elif item.storage_owner == bag and bag.accessible and bag.contains(item):
		bag.commit_remove(item)
	else:
		return "Detach and retrieve this attachment before reinstalling it."
	belt.mount(item, cell, direction)
	bag.changed.emit()
	return ""

func detach(item: WorkshopWearable, to_world: bool) -> String:
	if not ready_to_transfer() or not available() or not belt.mounts.has(item):
		return "That attachment is unavailable."
	var issue := move_out(item, to_world)
	if issue.is_empty():
		equipment.container.changed.emit()
	return issue

func move_out(item: WorkshopWearable, to_world: bool) -> String:
	# Admission expects an item in hand or in the world. Restore the stowed
	# state before returning any rejection and commit only after validation.
	var bag := equipment.container
	item.state = InteractableObject.State.HELD
	var destination: Variant = null
	var issue := ""
	if to_world:
		destination = equipment.world_drops.find_pose(equipment.actor, item)
		if destination == null:
			issue = "No clear space to place the item. Move and try again."
	else:
		issue = bag.admission(item)
	item.state = InteractableObject.State.STOWED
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
	elif not available() or not belt.mounts.has(item):
		return "Only mounted attachments can be assigned."
	else:
		bindings[key] = item.definition.object_id
	equipment.changed.emit()
	return ""

func accessible_origin(source: InventoryContainer) -> bool:
	return is_instance_valid(source) and source.accessible and (source == equipment.container or (
		available() and belt.mounts.has(source.get_parent())))

func store_in(item: InteractableObject, attachment: WorkshopWearable) -> String:
	if not ready_to_transfer() or not available() or not belt.mounts.has(attachment):
		return "That attachment is unavailable."
	var bag := equipment.container
	var from_bag := bag.contains(item) and bag.accessible
	if item != equipment.held_item() and not from_bag:
		return "Select an item in your hands or satchel."
	if from_bag:
		item.storage_owner = null
		item.state = InteractableObject.State.HELD
	var issue := attachment.storage.admission(item)
	if from_bag:
		item.storage_owner = bag
		item.state = InteractableObject.State.STOWED
	if not issue.is_empty():
		return issue
	if from_bag:
		bag.commit_remove(item)
	else:
		equipment.release_hand()
	attachment.storage.commit_insert(item)
	attachment.storage.changed.emit()
	bag.changed.emit()
	return ""

func choose(key: int) -> String:
	if key == 1 and equipment.held_item() == null:
		return ""
	var issue := key_issue(key)
	if not issue.is_empty():
		return issue
	var attachment := find_attachment(bindings.get(key, &""))
	if key == 1:
		return stow_hand()
	for item in attachment.storage.items():
		if equipment.equipment_slot(item) == &"tool":
			return retrieve_to_hand(attachment, item)
	if hand_origin == attachment.storage and equipment.held_item() != null:
		return ""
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
	source.changed.emit()
	if source != equipment.container:
		equipment.changed.emit()
	return ""

func retrieve_to_hand(attachment: WorkshopWearable, item: InteractableObject) -> String:
	if not is_instance_valid(item) or not available() or not belt.mounts.has(attachment) or not attachment.storage.contains(item) \
			or equipment.equipment_slot(item) != &"tool" or equipment.dumping or equipment.placing:
		return "Equipment is unavailable."
	if equipment.actor.placement.is_active() and (not equipment.actor.placement.is_grabbing() or not item is FasteningTool):
		return "Finish the current manipulation first."
	var active := equipment.held_item()
	var source := attachment.storage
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
	if active != null and destination != source:
		destination.changed.emit()
	source.changed.emit()
	if active == null or destination != equipment.container:
		equipment.changed.emit()
	return ""

func summary() -> String:
	var active := equipment.held_item()
	var parts := PackedStringArray(["1  " + (active.definition.display_name + " · stow" if is_instance_valid(active) else "Hands")])
	for key in range(2, 10):
		if not bindings.has(key):
			continue
		var attachment := find_attachment(bindings[key])
		var title := "Unavailable"
		if is_instance_valid(attachment):
			var contents := attachment.storage.items()
			title = contents[0].definition.display_name if not contents.is_empty() else "Empty"
			if is_instance_valid(active) and hand_origin == attachment.storage:
				title = "In hand" if contents.is_empty() else title
		parts.append("%d  %s" % [key, title])
	return "   |   ".join(parts)
