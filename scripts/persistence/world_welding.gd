class_name WorldWelding
extends RefCounted
## Versioned extension of the RD-019 world. Every issued bead is retained,
## including both material frames after fracture. Strength is derived from
## the measured deposit, never deserialized as a second authoritative value.
const VERSION := 1
const CART_ID := "LF-01"
const TOOL_ID := "LF-01/handpiece"
const MAX_SEGMENTS := 40000

static func capture(facility: Node) -> Dictionary:
	var cart: WelderCart = facility.welder
	if cart.handling or cart.held:
		return {"error":"Release the LF-01 handle and dock the handpiece before saving.", "retryable":true}
	var system: FasteningSystem = facility.fastening
	var rows := []
	for group in system.connections:
		for bead in group.welds:
			if bead.broken or bead.group_id != group.id or not system.usable_body(bead.a) or not system.usable_body(bead.b) \
					or bead.a not in [group.a, group.b] or group.other(bead.a) != bead.b \
					or not WorldConnections._resolved_endpoint(facility, bead.a) or not WorldConnections._resolved_endpoint(facility, bead.b) \
					or not _on_seam(bead):
				return {"error":"Weld #%d group %d has invalid endpoints or lost seam contact." % [bead.id, group.id]}
			rows.append(_record(bead, WorldEntities.id_for(system.physics_root(bead.a))))
	for bead in system.failed_welds:
		if not bead.broken:
			return {"error":"Weld #%d is incorrectly listed as fractured." % bead.id}
		rows.append(_record(bead, ""))
	return {"version":VERSION, "next_weld":system.next_weld, "welds":rows,
		"cart":{"id":CART_ID, "handpiece":TOOL_ID, "parked":cart.parked, "sleeping":cart.sleeping,
			"pose":InventoryItem.transform_array(cart.global_transform),
			"linear":InventoryItem.vector_array(cart.linear_velocity), "angular":InventoryItem.vector_array(cart.angular_velocity)}}

static func _on_seam(bead: WeldSegment) -> bool:
	return WeldSeam.valid_pair(bead.a, bead.b, bead.head()) \
		and WeldSeam.valid_pair(bead.a, bead.b, bead.a.to_global(bead.start)) \
		and WeldSeam.valid_pair(bead.a, bead.b, bead.a.to_global(bead.end))

static func _record(bead: WeldSegment, root: String) -> Dictionary:
	var gone_a := not is_instance_valid(bead.a) or bead.a.is_queued_for_deletion()
	var gone_b := not is_instance_valid(bead.b) or bead.b.is_queued_for_deletion()
	return {"id":bead.id, "group":bead.group_id, "root":root,
		"a":bead.failed_a_id if gone_a else WorldEntities.id_for(bead.a), "gone_a":gone_a,
		"b":bead.failed_b_id if gone_b else WorldEntities.id_for(bead.b), "gone_b":gone_b,
		"start":InventoryItem.vector_array(bead.start), "end":InventoryItem.vector_array(bead.end),
		"back_start":InventoryItem.vector_array(bead.back_start), "back_end":InventoryItem.vector_array(bead.back_end),
		"normal":InventoryItem.vector_array(bead.normal), "broken":bead.broken,
		"load":bead.load_estimate, "source":bead.failure_source}

static func validate(data: Variant, entities: Dictionary) -> String:
	if not data is Dictionary or not WorldPersistence.number(data.get("version"), VERSION, VERSION):
		return "Missing or unsupported welding record version."
	var cart: Variant = data.get("cart")
	if not cart is Dictionary or cart.get("id") != CART_ID or cart.get("handpiece") != TOOL_ID \
			or not cart.get("parked") is bool or not cart.get("sleeping") is bool \
			or WorldEntitySchema.pose(cart.get("pose")) == null or not WorldEntitySchema.valid_vec(cart.get("linear")) \
			or not WorldEntitySchema.valid_vec(cart.get("angular")):
		return "Invalid LF-01 welding cart, docked handpiece or parking state."
	if not data.get("welds") is Array or data.welds.size() > MAX_SEGMENTS \
			or not EquipmentCheckpoint.integer(data.get("next_weld"), 1, MAX_SEGMENTS + 1) or data.next_weld != data.welds.size() + 1:
		return "Missing weld history or invalid next weld serial."
	var issued := {}
	var deposits := {}
	for row in data.welds:
		if not row is Dictionary or not EquipmentCheckpoint.integer(row.get("id"), 1, data.welds.size()) or issued.has(int(row.id)):
			return "Missing or duplicate welding segment serial."
		issued[int(row.id)] = true
		var issue := _segment_issue(row, entities.records, deposits)
		if not issue.is_empty():
			return "Weld #%d group %s [%s -> %s] %s" % [int(row.id), row.get("group"), row.get("a"), row.get("b"), issue]
	return ""

static func _segment_issue(row: Dictionary, records: Dictionary, deposits: Dictionary) -> String:
	if not EquipmentCheckpoint.integer(row.get("group"), 1, 2147483647) or not row.get("broken") is bool \
			or not WorldPersistence.number(row.get("load"), 0, 1.0e16) or not row.get("source") is String:
		return "requires a group, fracture flag, finite nonnegative load and source."
	for side in ["a", "b"]:
		if not row.get(side) is String or (WorldEntitySchema.stock_serial(row[side]) == 0 and WorldEntitySchema.link_parent(row[side]).is_empty()):
			return "requires two physical stock serials."
	for key in ["start", "end", "back_start", "back_end", "normal"]:
		if not WorldConnections._vector_ok(row.get(key), 200):
			return "requires a finite local vector for " + key
	var p := WorldEntities.vector(row.start)
	var q := WorldEntities.vector(row.end)
	var r := WorldEntities.vector(row.back_start)
	var s := WorldEntities.vector(row.back_end)
	var length := p.distance_to(q)
	if length < 0.0005 or length > WeldSegment.MAX_LENGTH + 0.0001 or absf(length - r.distance_to(s)) > 0.0001 \
			or not is_equal_approx(WorldEntities.vector(row.normal).length(), 1.0):
		return "requires matching 0.5–12 mm material spans and a unit normal."
	if row.broken:
		return ""
	var front: Variant = InventoryItem.parse_pose(records.get(row.a, {}).get("pose"))
	var back: Variant = InventoryItem.parse_pose(records.get(row.b, {}).get("pose"))
	if front == null or back == null or (front * p).distance_to(back * r) > 0.001 or (front * q).distance_to(back * s) > 0.001:
		return "lost agreement between the two local material frames."
	# Key by the same member even when the second stroke was traced in reverse.
	var u := p if row.a < row.b else r
	var v := q if row.a < row.b else s
	# Check nearby spans in one material frame. Splitting, reversing or
	# shifting a serialized stroke must not multiply its rated strength.
	var group := int(row.group)
	if not deposits.has(group):
		deposits[group] = {}
	var cells: Dictionary = deposits[group]
	var cell := Vector3i(((u + v) * 0.5 / 0.016).floor())
	var axis := u.direction_to(v)
	for x in range(-1,2):
		for y in range(-1,2):
			for z in range(-1,2):
				for prior: PackedVector3Array in cells.get(cell + Vector3i(x,y,z), []):
					var a := prior[0] - u
					var b := prior[1] - u
					if a.cross(axis).length() > .0002 or b.cross(axis).length() > .0002:
						continue
					var lo := minf(a.dot(axis), b.dot(axis))
					var hi := maxf(a.dot(axis), b.dot(axis))
					if minf(hi, u.distance_to(v)) - maxf(lo, 0.0) > .0001:
						return "overlaps an existing weld segment."
	if not cells.has(cell):
		cells[cell] = []
	cells[cell].append(PackedVector3Array([u,v]))
	return ""

## Called after bolt reconstruction, before the single common island rebuild.
static func restore(facility: Node, data: Dictionary, groups: Dictionary, roots: Dictionary) -> String:
	var system: FasteningSystem = facility.fastening
	var cart: WelderCart = facility.welder
	cart.global_transform = InventoryItem.parse_pose(data.cart.pose)
	cart.parked = data.cart.parked
	cart.linear_velocity = WorldEntities.vector(data.cart.linear)
	cart.angular_velocity = WorldEntities.vector(data.cart.angular)
	cart.sleeping = data.cart.sleeping
	system.next_weld = int(data.next_weld)
	for row in data.welds:
		var bead := WeldSegment.new()
		bead.id = int(row.id)
		bead.group_id = int(row.group)
		bead.a = WorldEntities.resolve(facility, row.a) as PhysicsBody3D if not row.gone_a else null
		bead.b = WorldEntities.resolve(facility, row.b) as PhysicsBody3D if not row.gone_b else null
		if (bead.a == null and not row.gone_a) or (bead.b == null and not row.gone_b):
			return "Cannot resolve weld #%d endpoints." % bead.id
		bead.start = WorldEntities.vector(row.start)
		bead.end = WorldEntities.vector(row.end)
		bead.back_start = WorldEntities.vector(row.back_start)
		bead.back_end = WorldEntities.vector(row.back_end)
		bead.normal = WorldEntities.vector(row.normal)
		bead.broken = row.broken
		bead.failure_source = row.source
		bead.load_estimate = row.load
		bead.failed_a_id = row.a
		bead.failed_b_id = row.b
		if bead.broken:
			system.failed_welds.append(bead)
			system.last_failed_group = bead.group_id
		else:
			if not system.compatible(bead.a) or not system.compatible(bead.b) or not _on_seam(bead):
				return "Weld #%d has incompatible or separated mounting surfaces." % bead.id
			var group := groups.get(bead.group_id) as FastenerConnection
			if group == null:
				group = FastenerConnection.new()
				group.id = bead.group_id
				group.a = bead.a
				group.b = bead.b
				group.created_revision = system.topology_revision + 1
				system.connections.append(group)
				groups[group.id] = group
			group.welds.append(bead)
			var root := WorldEntities.resolve(facility, row.root) as PhysicsBody3D
			if root == null:
				return "Weld #%d has no solver root." % bead.id
			roots[root] = root.sleeping if root is RigidBody3D else false
		bead.show_bead(false)
	return ""
