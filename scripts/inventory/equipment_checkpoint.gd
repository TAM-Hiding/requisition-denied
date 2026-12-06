class_name EquipmentCheckpoint
extends RefCounted
## A development checkpoint for the authored Hall equipment, not a world save.
const PATH := "user://equipment_checkpoint.json"
const VERSION := 3

static func exists(path := PATH) -> bool:
	return FileAccess.file_exists(path)

static func saved_at(path := PATH) -> String:
	return Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(path)).replace("T", " ") + " UTC" if exists(path) else ""

static func save(bench: WorkshopEquipmentBench, path := PATH) -> String:
	var equipment := bench.equipment
	var workshop := equipment.workshop
	if not workshop.ready_to_transfer():
		return "Finish moving or emptying equipment before saving."
	var definitions := bench.registry
	for attachment: WorkshopWearable in bench.packed_belt.mounts:
		if definitions.get(attachment.definition.object_id) != attachment:
			return "Checkpoint supports registered belt attachments. Remove the demonstration pouch before saving."
	var sources: Array[InventoryContainer] = [equipment.container]
	for item in definitions.values():
		if item is WorkshopWearable and item.storage != null:
			sources.append(item.storage)
	for source in sources:
		for item in source.items():
			if definitions.get(item.definition.object_id) != item:
				return "Checkpoint supports registered Facility tools and Hall bench items only. Remove other items from carried storage first."
	var hand := equipment.held_item()
	if hand != null and definitions.get(hand.definition.object_id) != hand:
		return "Checkpoint supports registered Facility tools and Hall bench items only. Set down other held equipment first."

	var records := {}
	for id: StringName in definitions:
		var item := definitions[id]
		var record := {}
		if item == workshop.thigh_socket:
			record.where = "chassis"
		elif item == hand:
			record.where = "hand"
			var origin := workshop.hand_origin
			if workshop.accessible_origin(origin):
				record.origin = "bag" if origin == equipment.container else String(origin.definition.container_id)
		elif item == workshop.belt:
			record.where = "worn"
		elif item is WorkshopWearable and bench.packed_belt.mounts.has(item):
			var mount := bench.packed_belt.mounts[item as WorkshopWearable]
			record = {"where": "mounted", "cell": mount.x, "direction": mount.y}
		elif item.storage_owner != null:
			var source := item.storage_owner
			if source != equipment.container and resolve_storage(bench, String(source.definition.container_id)) != source:
				return "Return registered equipment from world containers before saving."
			record.where = "bag" if item.storage_owner == equipment.container else String(item.storage_owner.definition.container_id)
			record.order = item.storage_owner.items().find(item)
		elif item.state == InteractableObject.State.WORLD and not item.fastened and not item.has_meta(CraneRigging.ATTACHED_META):
			if item.global_position.y < -1.0:
				return "Recover equipment below the floor before saving."
			var pose := item.global_transform.orthonormalized()
			if not valid_pose(pose):
				return "Return %s to the Facility before saving." % item.definition.display_name
			record = {"where": "world", "pose": InventoryItem.transform_array(pose)}
		else:
			return "Finish handling every bench item before saving."
		if item is FasteningTool:
			record.magazine = tool_state(item)
		records[String(id)] = record
	var bindings := {}
	for key in workshop.bindings:
		var id := workshop.bindings[key]
		if resolve_storage(bench, String(id)) == null:
			return "Clear the binding for the demonstration pouch before saving."
		bindings[str(key)] = String(workshop.bindings[key])
	var data := {"version": VERSION, "equipment": records, "bindings": bindings}
	var plan := validate(bench, data, false)
	if plan.has("issue"):
		return plan.issue
	var temporary := "%s.%d.tmp" % [path, OS.get_process_id()]
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return "Cannot open the equipment checkpoint for writing."
	file.store_string(JSON.stringify(data, "\t", true, true))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK or DirAccess.rename_absolute(temporary, path) != OK:
		DirAccess.remove_absolute(temporary)
		return "Cannot write the equipment checkpoint."
	return ""

static func load_into(bench: WorkshopEquipmentBench, path := PATH) -> String:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > 262144:
		return "Missing or oversized checkpoint."
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not data is Dictionary or not integer(data.get("version"), 1, VERSION) or not data.get("equipment") is Dictionary or not data.get("bindings") is Dictionary:
		return "Unsupported checkpoint format."
	var migrated: bool = data.version < VERSION
	if migrated:
		var old: Variant = data.equipment.get(String(WorkshopEquipmentBench.UNI_HOLSTER))
		if not old is Dictionary or old.get("where") not in ["bag", "world", "mounted", "hand", "chassis"]:
			return "Invalid legacy Uni-Bolt holster."
		if old.where == "bag":
			if not integer(old.get("order"), 0, data.equipment.size() - 1):
				return "Invalid legacy holster order."
			for entry in data.equipment.values():
				if entry is Dictionary and entry.get("where") == "bag" and integer(entry.get("order"), 0, data.equipment.size() - 1) and entry.order > old.order:
					entry.order = int(entry.order) - 1
		data.equipment[String(WorkshopEquipmentBench.UNI_HOLSTER)] = {"where": "chassis"}
	var plan := validate(bench, data)
	var recovered_name := ""
	if plan.has("legacy_unpack"):
		var item: InteractableObject = plan.legacy_unpack
		var recovery: Variant = recovery_pose(bench, plan.recovery_envelope, data.equipment, plan.planned_mounts)
		if recovery != null:
			var moved: Dictionary = data.duplicate(true)
			var id := String(item.definition.object_id)
			var old_order: int = int(moved.equipment[id].order)
			for entry: Dictionary in moved.equipment.values():
				if entry.get("where") == "bag" and int(entry.get("order", -1)) > old_order:
					entry.order = int(entry.order) - 1
			moved.equipment[id] = {"where": "world", "pose": InventoryItem.transform_array(recovery)}
			plan = validate(bench, moved)
			recovered_name = item.definition.display_name
	if plan.has("issue"):
		return plan.issue

	var equipment := bench.equipment
	var belt := bench.packed_belt
	var workshop := equipment.workshop
	for source in plan.contents:
		if source != equipment.container:
			restore_contents(source, plan.contents[source])
	for item in plan.mounts:
		var mount: Vector2i = plan.mounts[item]
		belt.mount(item, mount.x, mount.y)
	if plan.contents.has(equipment.container):
		restore_contents(equipment.container, plan.contents[equipment.container])
	if plan.worn:
		workshop.belt = belt
		WorkshopWearable.keep_body(belt, equipment.actor)
	for item in plan.world:
		equipment.restore_world(item, plan.world[item], true, bench)
	if plan.hand != null:
		equipment.equip_from_storage(plan.hand)
		workshop.hand_origin = plan.origin
	for item in plan.tools:
		restore_tool(item, plan.tools[item])
	workshop.bindings = plan.bindings
	equipment.container.changed.emit()
	var report := "CHECKPOINT RESTORED · " + saved_at(path)
	if migrated:
		report += "\nUni-Bolt holster and its contents moved to the right thigh socket."
	if not recovered_name.is_empty():
		report += "\n%s is beside the bench because its updated size exceeds the old satchel packing." % recovered_name
	equipment.feedback.emit(report)
	return ""

static func recovery_pose(bench: WorkshopEquipmentBench, envelope: AABB, records: Dictionary, mounts: Dictionary) -> Variant:
	var occupied: Array[AABB] = []
	for id in records:
		var record: Variant = records[id]
		if not record is Dictionary or record.get("where") != "world":
			continue
		var item := bench.registry.get(StringName(id)) as InteractableObject
		var pose: Variant = InventoryItem.parse_pose(record.get("pose"))
		if item != null and pose != null:
			var bounds := bench.packed_belt.envelope(mounts) if item == bench.packed_belt else ContainerPacking.local_bounds(item)
			occupied.append(pose * bounds)
	var shape := BoxShape3D.new()
	shape.size = envelope.size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1 | 2 | 16
	for offset: Vector3 in [Vector3(1.45, 0, 1.75), Vector3(1.75, 0, 2.20), Vector3(2.1, 0, 1.55)]:
		var origin := bench.to_global(offset + Vector3.UP * (0.05 - envelope.position.y))
		query.transform = Transform3D(Basis.IDENTITY, origin + envelope.get_center())
		var candidate := AABB(origin + envelope.position, envelope.size).grow(0.005)
		if bench.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty() 				and not occupied.any(func(box: AABB) -> bool: return candidate.intersects(box)):
			return Transform3D(Basis.IDENTITY, origin)
	return null

static func restore_contents(source: InventoryContainer, items: Array) -> void:
	for item in items:
		source.commit_insert(item)
	source.changed.emit()

static func validate(bench: WorkshopEquipmentBench, data: Dictionary, require_fresh := true) -> Dictionary:
	var equipment := bench.equipment
	var belt := bench.packed_belt
	var registry := bench.registry
	var plan := {"mounts": {}, "world": {}, "contents": {}, "tools": {}, "hand": null,
		"origin": null, "worn": false, "bindings": equipment.workshop.bindings.duplicate()}

	var occupied := {}
	var order := {}
	var legacy_catalog: bool = data.get("version") == 1 and data.equipment.size() == registry.size() - 1 and not data.equipment.has(String(WorkshopEquipmentBench.DEEP))
	if (data.equipment.size() != registry.size() and not legacy_catalog) or (require_fresh and (equipment.held_item() != null \
			or equipment.workshop.available() or belt.mounts.size() > 0 or not equipment.container.items().is_empty())):
		return {"issue": "Checkpoint requires a fresh equipment station with the same item catalog."}
	for id: StringName in registry:
		# RD-016 checkpoints predate the deep pouch. Keep it on the authored bench.
		if legacy_catalog and id == WorkshopEquipmentBench.DEEP:
			continue
		var item := registry[id]
		var entry: Variant = data.equipment.get(String(id))
		if not entry is Dictionary or not entry.get("where") is String or (require_fresh and item != equipment.workshop.thigh_socket and item.state != InteractableObject.State.WORLD):
			return {"issue": "Missing or conflicting item record."}
		var location: String = entry.where
		if (location == "chassis") != (item == equipment.workshop.thigh_socket):
			return {"issue": "Invalid integrated thigh socket location."}
		match location:
			"chassis":
				continue
			"world":
				var pose: Variant = InventoryItem.parse_pose(entry.get("pose"))
				if pose == null or not valid_pose(pose):
					return {"issue": "Invalid equipment position."}
				plan.world[item] = pose
			"worn":
				if item != belt:
					return {"issue": "Only a belt may occupy the worn slot."}
				plan.worn = true
			"hand":
				if plan.hand != null or equipment.equipment_slot(item) != &"tool":
					return {"issue": "Conflicting active equipment."}
				plan.hand = item
				var origin: Variant = entry.get("origin", "")
				if not origin is String:
					return {"issue": "Invalid return location."}
				plan.origin = resolve_storage(bench, origin)
				if origin != "" and plan.origin == null:
					return {"issue": "Invalid return location."}
			"mounted":
				var attachment := item as WorkshopWearable
				if not integer(entry.get("cell"), 0, belt.mounting_cells) or not integer(entry.get("direction"), 0, 180):
					return {"issue": "Invalid attachment position."}
				var cell := int(entry.cell)
				var direction := int(entry.direction)
				var issue := belt.check_mount(attachment, cell, direction)
				if not issue.is_empty():
					return {"issue": issue}
				for index in range(cell, cell + attachment.footprint):
					if occupied.has(index):
						return {"issue": "Overlapping belt attachments."}
					occupied[index] = true
				plan.mounts[attachment] = Vector2i(cell, direction)
			_:
				var storage := resolve_storage(bench, location)
				if storage == null or not integer(entry.get("order"), 0, registry.size() - 1):
					return {"issue": "Unknown container or slot."}
				var record := InventoryItem.from_body(item)
				if storage.packing_validator.is_valid() and not storage.packing_validator.call(record).is_empty():
					return {"issue": "Invalid storage nesting or incompatible holster."}
				if not plan.contents.has(storage):
					plan.contents[storage] = []
				plan.contents[storage].append(item)
				order[item] = int(entry.order)
		if item is FasteningTool:
			var magazine: Variant = entry.get("magazine")
			if not valid_tool_state(magazine):
				return {"issue": "Invalid Uni-Bolt magazine."}
			plan.tools[item] = magazine
	if plan.origin != null and plan.origin != equipment.container and plan.origin.get_parent() != equipment.workshop.thigh_socket and (not plan.worn or not plan.mounts.has(plan.origin.get_parent())):
		return {"issue": "Return attachment is unavailable."}
	for storage in plan.contents:
		var candidates: Array[InventoryItem] = []
		var placed: Array = plan.contents[storage]
		placed.sort_custom(func(a: InteractableObject, b: InteractableObject) -> bool: return order[a] < order[b])
		var mass_kg := 0.0
		var volume := 0.0
		for index in placed.size():
			var item: InteractableObject = placed[index]
			if order[item] != index:
				return {"issue": "Invalid item order."}
			var record := InventoryItem.from_body(item)
			if item == belt:
				record.planned_envelope = belt.envelope(plan.mounts)
			candidates.append(record)
			mass_kg += final_mass(item, plan)
			volume += record.volume_m3()
		var spec: ContainerDefinition = storage.definition
		if mass_kg > spec.maximum_mass_kg + 0.000001 or volume > spec.effective_capacity_m3() + 0.000001 \
				or ContainerPacking.plan(candidates, spec.packing_dimensions()).size() != candidates.size():
			var failure := {"issue": "Stored equipment exceeds physical container capacity."}
			if data.get("version") == 1 and storage == equipment.container:
				failure.planned_mounts = plan.mounts
				var long_pouch := registry.get(WorkshopEquipmentBench.LARGE) as WorkshopWearable
				if placed.has(long_pouch):
					failure.legacy_unpack = long_pouch
					var size := InventoryItem.from_body(long_pouch).dimensions()
					failure.recovery_envelope = AABB(-size / 2.0, size)
				elif placed.has(belt) and plan.mounts.has(long_pouch):
					failure.legacy_unpack = belt
					failure.recovery_envelope = belt.envelope(plan.mounts)
			return failure
	plan.bindings.clear()
	for key in data.bindings:
		if key not in ["2", "3", "4", "5", "6", "7", "8", "9"] or not data.bindings[key] is String:
			return {"issue": "Invalid hotkey binding."}
		var attachment := registry.get(StringName(data.bindings[key])) as WorkshopWearable
		if attachment == null or attachment.storage == null:
			return {"issue": "Unrecognized attachment binding."}
		plan.bindings[int(key)] = attachment.definition.object_id
	return plan

static func valid_pose(pose: Transform3D) -> bool:
	return pose.origin.is_finite() and pose.origin.length() < 200.0 and pose.origin.y >= -1.0 \
		and absf(pose.basis.determinant() - 1.0) < 0.001 and pose.basis.is_equal_approx(pose.basis.orthonormalized())

static func integer(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= low and value <= high and value == floorf(float(value))

static func resolve_storage(bench: WorkshopEquipmentBench, id: String) -> InventoryContainer:
	if id == "bag":
		return bench.equipment.container
	var attachment := bench.registry.get(StringName(id)) as WorkshopWearable
	return attachment.storage if attachment != null else null

static func final_mass(item: InteractableObject, plan: Dictionary) -> float:
	if not item is WorkshopWearable:
		return item.mass
	var total: float = item.definition.mass_kg
	if item.storage != null:
		for content in plan.contents.get(item.storage, []):
			total += content.mass
	else:
		for attachment in plan.mounts:
			total += final_mass(attachment, plan)
	return total

static func tool_state(tool: FasteningTool) -> Dictionary:
	var rounds := []
	var reserve := []
	for bolt in tool.rounds:
		rounds.append(tool.GRADES.find(bolt.grade))
	for bolt in tool.recovered:
		reserve.append(tool.GRADES.find(bolt.grade))
	return {"grade": tool.grade_index, "rounds": rounds, "reserve": reserve}

static func valid_tool_state(data: Variant) -> bool:
	var max_grade := FasteningTool.GRADES.size() - 1
	if not data is Dictionary or not integer(data.get("grade"), 0, max_grade) \
			or not data.get("rounds") is Array or not data.get("reserve") is Array \
			or data.rounds.size() > FasteningTool.CAPACITY or data.reserve.size() > 10000:
		return false
	for grade in data.rounds + data.reserve:
		if not integer(grade, 0, max_grade):
			return false
	return true

static func restore_tool(tool: FasteningTool, data: Dictionary) -> void:
	tool.grade_index = int(data.grade)
	tool.rounds.clear()
	tool.recovered.clear()
	for grade in data.rounds:
		tool.rounds.append(tool.system.create_round(tool.GRADES[int(grade)]))
	for grade in data.reserve:
		tool.recovered.append(tool.system.create_round(tool.GRADES[int(grade)]))
