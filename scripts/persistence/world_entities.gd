class_name WorldEntities
extends RefCounted
## Live item identity does not change when the actor picks it up or moves it between containers.
const AUTHORED := &"world_authored_entities"
const SATCHEL := WorldEntitySchema.SATCHEL

static func kind(item: InteractableObject) -> String:
	if item.has_meta(&"oem_cartridge"):
		return "oem_link"
	if item is VehicleModule:
		return "vehicle_module"
	if item is WorkshopWearable:
		if item.integrated:
			return "socket"
		return "belt" if item.mounting_cells > 0 else "pouch"
	if item is PhysicalContainer:
		return "container"
	if item is FasteningTool:
		return "gun"
	return "component" if item is MechanicalComponent else "object"

static func bodies(facility: Node) -> Array[InteractableObject]:
	var result: Array[InteractableObject] = []
	# The fixed satellite display has no inventory, attachment points or
	# independent saved state. Keep pre-robotics authored profiles intact.
	var satellite: Node = facility.get("robotics_kiosk")
	for node in facility.find_children("*", "RigidBody3D", true, false):
		if node == satellite: continue
		if node is InteractableObject and not node.is_queued_for_deletion():
			result.append(node)
	return result

static func register_authored(facility: Node) -> void:
	WorldFixedAnchors.register(facility)
	var known: Dictionary = facility.get_meta(AUTHORED, {})
	for item in bodies(facility):
		if not item.has_meta(ScrapSupply.PROVENANCE) and not item.has_meta(&"oem_cartridge"):
			var id := id_for(item)
			if not known.has(id):
				known[id] = {"body": weakref(item), "kind": kind(item)}
	facility.set_meta(AUTHORED, known)

static func id_for(node: Node) -> String:
	if not is_instance_valid(node) or node.is_queued_for_deletion():
		return ""
	if node is InteractableObject:
		return String(node.definition.object_id) if node.definition != null else ""
	if node.has_meta(WorldFixedAnchors.ID):
		return String(node.get_meta(WorldFixedAnchors.ID))
	if node is MechanicalMount:
		return "mount:" + String(node.definition.mount_id) if node.definition != null else ""
	var parent: Node = node
	while parent != null:
		if parent is LayoutPlaceholder and parent.has_meta("layout_record"):
			var suffix := String(parent.get_path_to(node))
			if node is LockerDoor:
				suffix = "door-%d" % parent.doors.find(node)
			return "layout:" + String(parent.get_meta("layout_record").id) + "/" + suffix
		if parent.has_meta(AUTHORED):
			var path := String(parent.get_path_to(node))
			return "" if path.contains("@") else "node:" + path
		parent = parent.get_parent()
	return ""

static func resolve(facility: Node, id: String) -> Node:
	if id.is_empty():
		return null
	if id.begins_with("fixed:"):
		return WorldFixedAnchors.resolve(facility, id)
	if id.begins_with("node:"):
		var path := id.trim_prefix("node:")
		if path.is_empty() or path.begins_with("/") or path.contains("..") or path.contains(":") or path.contains("@"):
			return null
		return facility.get_node_or_null(NodePath(path))
	if id.begins_with("mount:"):
		for mount in facility.get_tree().get_nodes_in_group(&"mechanical_mounts"):
			if facility.is_ancestor_of(mount) and id_for(mount) == id:
				return mount
		return null
	if id.begins_with("layout:"):
		var path := id.trim_prefix("layout:").split("/", true, 1)
		if path.size() != 2 or path[1].begins_with("/") or path[1].contains("..") or path[1].contains(":") or path[1].contains("@"):
			return null
		var item: LayoutPlaceholder = facility.get_node("InteractionUI").layout_editor.workspace.items.get(path[0])
		if item == null:
			return null
		if path[1].begins_with("door-"):
			var raw := path[1].trim_prefix("door-")
			return item.doors[raw.to_int()] if raw.is_valid_int() and raw.to_int() >= 0 and raw.to_int() < item.doors.size() else null
		return item.get_node_or_null(NodePath(path[1]))
	# Authored items retain identity as their parent changes. Reuse the
	# registered reference before walking every render and physics subtree.
	var authored: Dictionary = facility.get_meta(AUTHORED, {})
	if authored.has(id):
		var candidate: Node = authored[id].body.get_ref()
		if is_instance_valid(candidate) and facility.is_ancestor_of(candidate) and id_for(candidate) == id:
			return candidate
	var serial := WorldEntitySchema.stock_serial(id)
	if serial > 0:
		# Generated workpieces normally keep their factory-assigned node names
		# on the workshop floor. A downstream owner can still reparent them.
		var stock := facility.get_node_or_null("Scrap_%d" % serial) as InteractableObject
		if stock != null and stock.has_meta(ScrapSupply.PROVENANCE) and id_for(stock) == id:
			return stock
	for item in bodies(facility):
		if id_for(item) == id:
			return item
	return null

static func storage_id(source: InventoryContainer, equipment: EquipmentController) -> String:
	if not is_instance_valid(source):
		return ""
	return SATCHEL if source == equipment.container else id_for(source.get_parent())

static func capture(facility: Node, authored_profile: Dictionary = {}) -> Dictionary:
	var known: Dictionary = facility.get_meta(AUTHORED, {})
	var ui := facility.get_node("InteractionUI")
	for view: BagView in [ui.inventory.bag, ui.container_search.bag]:
		if view.active:
			if view.dumping or view.interior.drag_item != null or view.interior.plowing:
				return {"retryable":true, "issue":"Release the item and finish searching the container before saving."}
			view.interior.capture()
	var equipment: EquipmentController = facility.get_node("Otis").equipment
	var shop := equipment.workshop
	if is_instance_valid(shop.belt) and (shop.belt.equipment_owner != equipment.actor or shop.belt.get_parent() != equipment.actor or shop.belt.state != InteractableObject.State.STOWED):
		return {"issue":"Conflicting worn belt ownership."}
	if is_instance_valid(equipment.held_item()) and (equipment.held_item().equipment_owner != equipment or equipment.held_item().state != InteractableObject.State.HELD or equipment.held_item().get_parent() != equipment.anchor):
		return {"issue":"Conflicting active hand ownership."}
	if not shop.ready_to_transfer():
		return {"retryable":true, "issue":"Finish moving or emptying equipment before saving."}
	var data := {"articulation_version":1, "records": {}, "authored": {}, "removed": [], "bindings": {}, "next_scrap_id": facility.scrap_supply.next_id, "hand_origin": storage_id(shop.hand_origin, equipment)}
	if facility.robotics.get_meta(&"grapple_lane",false): data.grapple_lane = true
	for id in known:
		data.authored[id] = known[id].kind
	var all: Array[InteractableObject] = []
	for node: RigidBody3D in facility.find_children("*", "RigidBody3D", true, false):
		if node == facility.robotics_kiosk: continue
		if node.is_queued_for_deletion():
			continue
		if node is InteractableObject:
			all.append(node)
		elif node != facility.welder and node.get_world_3d() == facility.get_world_3d() \
				and (facility.overhead_crane == null or node != facility.overhead_crane.hook):
			return {"issue":"Unsupported physical world body: " + String(node.name)}
	var sources: Array[InventoryContainer] = [equipment.container]
	var storage_entries := {}
	for item in all:
		var source := PhysicalContainer.contents_of(item)
		if source != null:
			sources.append(source)
		if item is WorkshopWearable:
			for attachment in item.mounts:
				if not is_instance_valid(attachment) or attachment.equipment_owner != item or attachment.get_parent() != item:
					return {"issue":"Conflicting mounted attachment ownership on " + id_for(item)}
	for source in sources:
		var order := 0
		for entry: InventoryItem in source.records():
			if not is_instance_valid(entry.body) or entry.body.storage_owner != source or storage_entries.has(entry.body) or entry.body.get_parent() != source:
				return {"issue":"Conflicting inventory ownership in " + storage_id(source, equipment)}
			storage_entries[entry.body] = {"where":"storage", "owner":storage_id(source, equipment), "order":order, "packed":entry.packed, "internal_pose":InventoryItem.transform_array(entry.internal_pose)}
			order += 1
	for item in all:
		var id := id_for(item)
		if id.is_empty() or data.records.has(id):
			return {"issue":"Missing or duplicate world entity identity: " + id}
		var stock := item.has_meta(ScrapSupply.PROVENANCE)
		if not stock and not item.has_meta(&"oem_cartridge") and (not known.has(id) or known[id].body.get_ref() != item):
			return {"issue":"Unsupported world object definition: " + id}
		var row := {}
		row.source = "stock" if stock else "authored"
		row.definition = String(item.get_meta(&"stock_recipe", "")) if stock else id
		row.kind = kind(item)
		if item.has_meta(&"bay_mark"): row.bay_mark = item.get_meta(&"bay_mark")
		if item.has_meta(&"service_mark"): row.service_mark = item.get_meta(&"service_mark")
		if row.kind == "oem_link":
			var cartridge: VehicleModule = item.get_meta(&"oem_cartridge")
			if not is_instance_valid(cartridge) or not cartridge.has_meta(&"oem_rig"):
				return {"issue":"Missing cartridge for actuator link " + id}
			row.source = "link"
			row.definition = "segment"
			row.cartridge = id_for(cartridge)
			row.pivot = cartridge.get_meta(&"oem_rig").joints.find(item)
		if item.storage_owner != null:
			if not storage_entries.has(item) or item.equipment_owner != null or item.state != InteractableObject.State.STOWED:
				return {"issue":"Conflicting container ownership for " + id}
			row.merge(storage_entries[item])
		elif item == equipment.held_item() and item.equipment_owner == equipment and item.state == InteractableObject.State.HELD:
			row.where = "hand"
		elif item == shop.thigh_socket and item.equipment_owner == equipment.actor:
			if item.get_parent() != equipment.actor or item.state != InteractableObject.State.STOWED:
				return {"issue":"Conflicting chassis socket ownership for " + id}
			row.where = "chassis"
		elif item == shop.belt and item.equipment_owner == equipment.actor:
			row.where = "worn"
		elif item.equipment_owner is WorkshopWearable and item.equipment_owner.mounts.has(item):
			if item.state != InteractableObject.State.STOWED or item.get_parent() != item.equipment_owner:
				return {"issue":"Conflicting belt mount ownership for " + id}
			var slot: Vector2i = item.equipment_owner.mounts[item]
			row.merge({"where":"mount", "owner":id_for(item.equipment_owner), "cell":slot.x, "direction":slot.y})
		elif item is MechanicalComponent and is_instance_valid(item.installed_mount):
			if item.installed_mount.occupant != item or item.get_parent() != item.installed_mount:
				return {"issue":"Conflicting mechanical mount for " + id}
			row.merge({"where":"mechanical","owner":id_for(item.installed_mount)})
		elif item.equipment_owner == null and item.state == InteractableObject.State.WORLD:
			row.where = "world"
		else:
			return {"retryable":true, "issue":"Finish handling " + item.definition.display_name + " before saving."}
		row.merge(physical_record(facility, item, row.where))
		if item is WorkshopWearable or item is PhysicalContainer:
			row.tare = item.definition.mass_kg
		if item is WorkshopWearable:
			row.cells = item.mounting_cells if item.mounting_cells > 0 else item.footprint
			row.reversible = item.reversible
		if item is PhysicalContainer:
			row.opened = item.opened
		if item is ObservationProbe:
			row.probe = item.capture_state()
		if item is VehicleModule and String(row.definition).begins_with("oem_"):
			row.oem = {"version":1,"label":item.oem_label,"slot":item.oem_slot,"primary":item.oem_primary,"pose":item.oem_pose}
			if item.module_kind == &"fork": row.oem.fork_locked = item.get_meta(&"oem_rig").locked
			if String(row.definition).begins_with("oem_arm_ga1_"):
				var line := preload("res://scripts/robotics/grapple.gd").capture(item)
				if not line.is_empty(): row.oem.line = line
			if item.module_kind == &"leg":
				var leg: Dictionary = item.get_meta(&"oem_rig")
				if leg.has("leg_angles"):
					row.oem.leg_angles = [leg.leg_angles.x,leg.leg_angles.y,leg.leg_angles.z]
			if item.module_kind == &"arm":
				var rig: Dictionary = item.get_meta(&"oem_rig")
				row.oem.targets = rig.targets.duplicate()
				if rig.has("extension"): row.oem.extension = rig.extension
				if rig.has("swing"):
					row.oem.swing = [rig.swing.x,rig.swing.y,rig.swing.z]
		if item is VehicleModule and item.module_kind == "cluster":
			row.forward_quarters = item.forward_quarters
			if item.pilot_steering>=0: row.pilot_steering = item.pilot_steering
			if facility.vehicle_drive.parking_requested(item):
				row.park_after_stop = true
			row.parking_brake = item.parking_brake
		if item is VehicleModule and item.capacity_wh > 0:
			row.charge_wh = item.charge_wh
			if item.peak_s > 0:
				row.peak_used_s = item.peak_used_s
		if row.definition == "equip_rack":
			row.ammo = {"grade":0,"rounds":[],"reserve":rounds(item,item.rounds)}
		if item is FasteningTool:
			row.ammo = {"grade":item.grade_index, "rounds":rounds(item, item.rounds), "reserve":rounds(item, item.recovered)}
			row.removal = {"behavior":item.removal_behavior, "seconds":item.removal_seconds,
				"removing":item.removing and item.removal_behavior!="Hold", "remaining":item.removal_remaining}
		data.records[id] = row
	for id in known:
		if not data.records.has(id):
			data.removed.append(id)
	for key in shop.bindings:
		data.bindings[str(key)] = String(shop.bindings[key])
	var issue := WorldEntitySchema.validate(data, authored_profile)
	return data if issue.is_empty() else {"issue":issue}

static func rounds(tool: InteractableObject, entries: Array[InstalledFastener]) -> Array:
	var result := []
	for bolt in entries:
		if not tool.system.valid_round(bolt) or bolt.state != InstalledFastener.State.RECOVERED:
			return [{"id":0}]
		result.append({"id":bolt.id, "grade":FasteningTool.GRADES.find(bolt.grade)})
	return result

static func physical_record(facility: Node, item: InteractableObject, where: String) -> Dictionary:
	var system: FasteningSystem = facility.fastening
	var pose := Transform3D.IDENTITY
	var linear := Vector3.ZERO
	var angular := Vector3.ZERO
	var frozen := true
	var sleeping := true
	if where == "world":
		pose = item.global_transform
		# Only project accumulated drift in the snapshot, never move the live body.
		if item.fastened:
			pose.basis = FasteningSystem.rigid_basis(pose.basis)
		frozen = item.freeze
		sleeping = item.sleeping
		linear = item.linear_velocity
		angular = item.angular_velocity
		if item.fastened:
			var root := system.physics_root(item) as RigidBody3D
			frozen = item.mobility() == ObjectDefinition.Mobility.FIXED
			linear = Vector3.ZERO if root == null else root.linear_velocity + root.angular_velocity.cross(pose.origin - root.global_position)
			angular = Vector3.ZERO if root == null else root.angular_velocity
	elif where == "mechanical":
		# Attached workpieces can also be fastener endpoints. Keep the physical
		# mating datum for cross-assembly geometry checks, independent of sleep.
		var part := item as MechanicalComponent
		pose = part.installed_mount.global_transform * part.profile.mating_transform.affine_inverse()
	# Format v1 carries these fields on every row. Owned items use neutral
	# rigid state; slots, packing coordinates and mounting cells own placement.
	return {"pose": InventoryItem.transform_array(pose), "linear_velocity": InventoryItem.vector_array(linear),
		"angular_velocity": InventoryItem.vector_array(angular), "rotation_locked": facility.vehicle_drive.saved_rotation_locked(item), "frozen": frozen, "sleeping": sleeping,
		"condition": item.definition.condition, "base_mobility":item.definition.mobility, "mobility": item._mobility_override, "mass": system.uncombined_mass(item)}

static func validate(data: Dictionary) -> String:
	return WorldEntitySchema.validate(data)

static func vector(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])

static func restore(facility: Node, data: Dictionary, authored_profile: Dictionary = {}) -> String:
	if data.get("grapple_lane",false):
		var bay := preload("res://scripts/scrap/grapple_bay.gd")
		if not bay.install(facility,bay.pose(facility)): return "Could not restore grapple lane"
	var issue := WorldEntitySchema.validate(data, authored_profile)
	if not issue.is_empty():
		return issue
	var known: Dictionary = facility.get_meta(AUTHORED, {})
	if known.size() != data.authored.size():
		return "Authored Facility profile does not match the saved world."
	var objects := {}
	var supply: ScrapSupply = facility.scrap_supply
	for item in bodies(facility):
		var id := id_for(item)
		if objects.has(id):
			return "Duplicate live entity: " + id
		objects[id] = item
	for id in data.authored:
		if not known.has(id) or known[id].kind != data.authored[id] or (objects.has(id) and known[id].body.get_ref() != objects[id]) or (not objects.has(id) and not data.removed.has(id)):
			return "Missing authored Facility definition: " + id
	for id in data.records:
		var row: Dictionary = data.records[id]
		if row.source == "stock":
			if not objects.has(id):
				var catalog: Array[Dictionary] = supply.vehicle_catalog if row.kind == "vehicle_module" else supply.catalog
				if String(row.definition).begins_with("equip_"):
					catalog = supply.equipment_catalog
				elif String(row.definition).begins_with("oem_"):
					catalog = supply.oem_catalog
				elif row.definition == DeliverySkid.ID:
					catalog = [DeliverySkid.recipe()]
				elif row.definition == "op01":
					catalog = [ObservationProbe.recipe()]
				for recipe in catalog:
					if recipe.recipe == row.definition:
						objects[id] = supply.create_article(recipe, WorldEntitySchema.stock_serial(id), InventoryItem.parse_pose(row.pose))
						break
			if not objects.has(id) or objects[id].get_meta(&"stock_recipe","") != row.definition:
				return "Cannot reconstruct stock recipe: " + str(row.definition)
			if row.definition in ["flat_plate_750mm","angle_iron_320mm"] and WorldEntitySchema.integer(row.get("bay_mark"),0,2):
				preload("res://scripts/scrap/walking_bay.gd").mark(objects[id],int(row.bay_mark))
			if row.definition == "flat_plate_750mm" and WorldEntitySchema.integer(row.get("service_mark"),0,2):
				preload("res://scripts/scrap/service_carrier.gd").mark_plate(objects[id],int(row.service_mark))
	# Generated links are owned by the cartridge factory. Resolve them after
	# all stock exists, independently of JSON order, before rebuilding bolts.
	for id in data.records:
		var row: Dictionary = data.records[id]
		if row.source == "link":
			var link: InteractableObject = objects[row.cartridge].get_meta(&"oem_rig").joints[int(row.pivot)]
			if id_for(link) != id:
				return "Incompatible actuator link: " + id
			objects[id] = link
	var equipment: EquipmentController = facility.get_node("Otis").equipment
	var shop := equipment.workshop
	if equipment.held_item() != null:
		equipment.release_hand()
	shop.belt = null
	shop.thigh_socket = null
	shop.hand_origin = null
	# Empty baseline ownership before rebuilding it. Preserve authored parents of independent world fixtures.
	for body: InteractableObject in objects.values():
		if body.storage_owner != null:
			body.storage_owner.commit_remove(body)
		if body is WorkshopWearable and body.mounting_cells > 0:
			body.mounts.clear()
			body.update_envelope()
		if body is MechanicalComponent and is_instance_valid(body.installed_mount):
			body.installed_mount.occupant = null
			body.installed_mount = null
			body.reparent(body.loose_parent if is_instance_valid(body.loose_parent) else facility)
		if body.state != InteractableObject.State.WORLD or body.equipment_owner != null:
			equipment.restore_world(body, body.global_transform, true, facility)
	for body: InteractableObject in objects.values():
		if body is WorkshopWearable:
			body.update_mass()
		elif body is PhysicalContainer:
			body.mass = body.definition.mass_kg
	for id in objects.keys():
		if not data.records.has(id):
			var body: InteractableObject = objects[id]
			if not data.removed.has(id) and not body.has_meta(ScrapSupply.PROVENANCE):
				return "Unexpected authored entity: " + id
			facility.equipment_bench.registry.erase(StringName(id))
			body.get_parent().remove_child(body)
			body.queue_free()
			objects.erase(id)
	for id in data.records:
		var body: InteractableObject = objects[id]
		var row: Dictionary = data.records[id]
		if body.definition.mobility != int(row.base_mobility) or kind(body) != row.kind:
			return "Incompatible gameplay definition: " + id
		if (body is WorkshopWearable or body is PhysicalContainer) and not is_equal_approx(row.tare, body.definition.mass_kg):
			return "Incompatible container tare mass: " + id
		if body is WorkshopWearable and (int(row.cells) != (body.mounting_cells if body.mounting_cells > 0 else body.footprint) or row.reversible != body.reversible):
			return "Incompatible belt mounting definition: " + id
		if row.where in ["world", "mechanical"]:
			body.global_transform = InventoryItem.parse_pose(row.pose)
		body._mobility_override = int(row.mobility)
		if body.definition.condition != row.condition:
			body.definition = body.definition.duplicate()
			body.definition.condition = row.condition
		body.freeze = true
		body.lock_rotation = row.rotation_locked
		if row.has("oem"):
			body.oem_label = row.oem.label
			body.oem_slot = int(row.oem.slot)
			body.oem_primary = row.oem.primary
			body.pose_goal = float(row.oem.pose)
			if body.has_meta(&"oem_rig"):
				body.oem_pose = body.pose_goal
				if data.has("articulation_version"):
					var rig: Dictionary = body.get_meta(&"oem_rig")
					if row.oem.has("fork_locked"): rig.locked = row.oem.fork_locked
					if row.oem.has("line"): facility.robotics.grapples.restore(body,row.oem.line)
					rig.targets = row.oem.get("targets",[]).duplicate()
					if row.oem.has("leg_angles"):
						rig.leg_angles = vector(row.oem.leg_angles)
						OemLimbs.rebind(body,null)
					if row.oem.has("extension"): OemLimbs.restore_extension(body,row.oem.extension)
					if row.oem.has("swing"):
						rig.swing = vector(row.oem.swing)
						rig.actual_swing = Vector3.ZERO
						# A loose cartridge may have no graph rebuild during restore.
						# Its joints still need the saved trunnion and wrist frames.
						OemLimbs.rebind(body,null)
				else:
					# RD-030A encoded one scalar pose and total cartridge mass.
					OemLimbs.pose(body,body.pose_goal,true)
			else:
				OemCatalog.pose(body,body.pose_goal)
		if body is VehicleModule and body.module_kind == "cluster":
			body.forward_quarters = int(row.get("forward_quarters",0))
			body.pilot_steering = int(row.get("pilot_steering",-1))
			body.parking_brake = row.get("parking_brake",false)
			body.park_on_commission = false
		if body is VehicleModule and body.capacity_wh > 0:
			body.charge_wh = float(row.charge_wh)
			body.peak_used_s = float(row.get("peak_used_s",0.))
		if body is PhysicalContainer:
			body.set_opened(row.opened)
			if row.definition=="equip_rack": restore_ammo(body,row.ammo)
		elif body is FasteningTool:
			restore_ammo(body, row.ammo)
			if row.has("removal"):
				var mode: Dictionary = row.removal
				body.configure_removal(mode.behavior,mode.seconds)
				body.removing = mode.removing and mode.behavior!="Hold"
				body.removal_remaining = mode.remaining
		if PhysicalContainer.contents_of(body) == null and not body is WorkshopWearable:
			body.mass = body.definition.mass_kg if body.has_meta(&"oem_rig") else row.mass
	var children := {}
	var roots: Array = []
	for id in data.records:
		var row: Dictionary = data.records[id]
		if row.where in ["storage", "mount"]:
			var owner: String = row.owner
			if not children.has(owner):
				children[owner] = []
			children[owner].append(id)
		else:
			roots.append(id)
	for owner in children:
		children[owner].sort_custom(func(a: String, b: String) -> bool:
			return int(data.records[a].get("order", 0)) < int(data.records[b].get("order", 0)))
	roots.append_array(children.get(SATCHEL, []))
	for id in roots:
		issue = restore_owner(id, data.records, objects, equipment, children)
		if not issue.is_empty():
			return issue
	# Later inserts repack the whole container. Apply each saved physical arrangement last.
	for id in data.records:
		var row: Dictionary = data.records[id]
		var body: InteractableObject = objects[id]
		if row.where == "storage":
			var entry := body.storage_owner.records()[int(row.order)]
			var saved_pose: Transform3D = InventoryItem.parse_pose(row.internal_pose)
			if row.packed and not ContainerPacking.inside(ContainerPacking.bounds(entry, saved_pose), body.storage_owner.definition.packing_dimensions(), ContainerInterior.packing_tolerance(facility.get_world_3d())):
				return "Invalid packed pose in " + row.owner + ": " + id
			entry.internal_pose = saved_pose
			entry.packed = row.packed
		if row.where in ["world", "mechanical"]:
			body.freeze = row.frozen
			body.linear_velocity = vector(row.linear_velocity)
			body.angular_velocity = vector(row.angular_velocity)
			body.sleeping = row.sleeping
		if (body is WorkshopWearable or body is PhysicalContainer) and not is_equal_approx(body.mass, row.mass):
			return "Loaded mass disagrees with contents: " + id
	supply.next_id = int(data.next_scrap_id)
	shop.hand_origin = source_for(data.hand_origin, objects, equipment)
	shop.bindings.clear()
	for key in data.bindings:
		shop.bindings[int(key)] = StringName(data.bindings[key])
	equipment.changed.emit()
	return ""

static func source_for(id: String, objects: Dictionary, equipment: EquipmentController) -> InventoryContainer:
	if id == SATCHEL:
		return equipment.container
	return PhysicalContainer.contents_of(objects.get(id))

static func restore_owner(id: String, records: Dictionary, objects: Dictionary, equipment: EquipmentController, children: Dictionary) -> String:
	var body: InteractableObject = objects[id]
	# Pack from the leaves inward, so a loaded belt enters its parent at its final mass and size.
	for child in children.get(id, []):
		var issue := restore_owner(child, records, objects, equipment, children)
		if not issue.is_empty():
			return issue
	var row: Dictionary = records[id]
	match row.where:
		"storage":
			var source := source_for(row.owner, objects, equipment)
			var issue := source.admission(body)
			if not issue.is_empty():
				return "Cannot restore " + id + " in " + row.owner + ": " + issue
			source.commit_insert(body)
			source.changed.emit()
		"mount":
			var belt := objects[row.owner] as WorkshopWearable
			var issue := belt.check_mount(body, int(row.cell), int(row.direction))
			if not issue.is_empty():
				return issue
			belt.mount(body, int(row.cell), int(row.direction))
		"worn", "chassis":
			WorkshopWearable.keep_body(body, equipment.actor)
			if row.where == "worn":
				equipment.workshop.belt = body
			else:
				equipment.workshop.thigh_socket = body
		"hand":
			if not body.can_hand_carry():
				return "Active hand contains incompatible equipment: " + id
			equipment.equip_from_storage(body)
	return ""

static func restore_ammo(tool: InteractableObject, ammo: Dictionary) -> void:
	var rack := tool is PhysicalContainer
	var previous: Array = tool.rounds if rack else tool.rounds + tool.recovered
	for bolt in previous:
		if tool.system.valid_round(bolt):
			tool.system._issued.erase(bolt.id)
	tool.rounds.clear()
	if not rack:
		tool.recovered.clear()
		tool.grade_index = int(ammo.grade)
	for group in ["rounds","reserve"]:
		for entry in ammo[group]:
			var bolt := InstalledFastener.new()
			bolt.id = int(entry.id)
			bolt.grade = FasteningTool.GRADES[int(entry.grade)]
			tool.system._issued[bolt.id] = weakref(bolt)
			tool.system._next_bolt = maxi(tool.system._next_bolt, bolt.id + 1)
			if group == "rounds" or rack:
				tool.rounds.append(bolt)
			else:
				tool.recovered.append(bolt)
