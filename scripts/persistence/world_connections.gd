class_name WorldConnections
extends RefCounted
## Logical fasteners and crane state. Restore on a newly built, paused Facility,
## after ownership, component mounts and individual body poses have been applied.

static func capture(facility: Node3D) -> Dictionary:
	var data := capture_joints(facility)
	if data.has("error"): return data
	var welding := WorldWelding.capture(facility)
	if welding.has("error"): return welding
	var crane_data := _capture_crane(facility.overhead_crane)
	if crane_data.has("error"): return crane_data
	data.welding = welding
	data.crane = crane_data
	return data

# Builder uses the same joint identities and endpoint checks without the Hall's
# dedicated crane and welding stations. Full v1 worlds still require both.
static func capture_joints(facility: Node3D) -> Dictionary:
	var system: FasteningSystem = facility.fastening
	var records := []
	var latches := []
	for group in system.connections:
		if group.latched:
			latches.append({"group":group.id,"a":WorldEntities.id_for(group.a),"b":WorldEntities.id_for(group.b),
				"root":WorldEntities.id_for(system.physics_root(group.a)),"gone_a":false,"gone_b":false,"broken":false})
		for bolt in group.bolts:
			var row := _bolt(bolt, "")
			var issue := _bolt_issue(row)
			if not issue.is_empty():
				return {"error":issue}
			if not system.record_matches(group, bolt):
				return {"retryable":true, "error": _invalid(row, "membership", group.id, "a stable installed connection. Let the assembly settle and retry")}
			if not _resolved_endpoint(facility, bolt.a) or not _resolved_endpoint(facility, bolt.b):
				return {"error":_invalid(row, "endpoints", [row.a, row.b], "two registered physical surfaces")}
			row.root = WorldEntities.id_for(system.physics_root(bolt.a))
			records.append(row)
	for bolt in system.failed:
		var row := _bolt(bolt, "")
		var issue := _bolt_issue(row)
		if not issue.is_empty():
			return {"error":issue}
		records.append(row)
	return {"latches":latches, "bolts":records, "next_bolt":system._next_bolt, "next_group":system._next_group}

static func _resolved_endpoint(facility: Node, body: PhysicsBody3D) -> bool:
	var id := WorldEntities.id_for(body)
	return not id.is_empty() and WorldEntities.resolve(facility, id) == body

static func _bolt(bolt: InstalledFastener, root: String) -> Dictionary:
	var gone_a := not is_instance_valid(bolt.a) or bolt.a.is_queued_for_deletion()
	var gone_b := not is_instance_valid(bolt.b) or bolt.b.is_queued_for_deletion()
	return {"id": bolt.id, "group": bolt.group_id,
		"a": bolt.failed_a_id if gone_a else WorldEntities.id_for(bolt.a), "gone_a": gone_a,
		"b": bolt.failed_b_id if gone_b else WorldEntities.id_for(bolt.b), "gone_b": gone_b, "root": root,
		"head": InventoryItem.transform_array(Transform3D(bolt.local_orientation, bolt.local_a)),
		"back": InventoryItem.vector_array(bolt.local_b), "grade": FasteningTool.GRADES.find(bolt.grade),
		"broken": bolt.state == InstalledFastener.State.FAILED, "length": bolt.visual_length,
		"load": bolt.load_estimate, "source": bolt.failure_source}

static func _capture_crane(crane: BridgeCrane) -> Dictionary:
	var rig := crane.rigging
	if crane.outlet_position().distance_to(crane.hook.global_position) > crane.suspension.length() + 0.5:
		return {"retryable":true, "error": "OC-01 hook is outside its suspended travel. Let the hook settle before saving."}
	var strap := {}
	if rig.is_attached():
		var member := crane._rig_target.get_ref() as RigidBody3D if crane._rig_target != null else null
		if member == null or crane.mass_properties.resolve(member).root != rig.load_body:
			return {"retryable":true, "error": "OC-01 is transferring a strap between components. Try again once the load settles."}
		if rig.hook_point().distance_to(rig.load_point()) > rig.length_m + 0.30:
			return {"retryable":true, "error": "OC-01 strap is overstretched. Settle the load before saving."}
		strap = {"member": WorldEntities.id_for(member), "root": WorldEntities.id_for(rig.load_body),
			"point": InventoryItem.vector_array(crane._rig_point), "hook_point": InventoryItem.vector_array(rig._hook_local),
			"root_point": InventoryItem.vector_array(rig._load_local), "length": rig.length_m,
			"free_lock": rig._original_lock_rotation, "free_center_mode": rig._original_center_mode,
			"free_center": InventoryItem.vector_array(rig._original_center)}
		if rig.second_length_m > 0.0:
			var other := crane._second_target.get_ref() as RigidBody3D if crane._second_target != null else null
			var point := rig.load_body.to_global(rig.second_local)
			if other == null or crane.mass_properties.resolve(other).root != rig.load_body or other.to_global(crane._second_point).distance_to(point) > 0.08:
				return {"retryable":true, "error":"OC-01 is changing the second sling attachment."}
			if point.distance_to(rig.hook_point()) > rig.second_length_m + 0.30:
				return {"retryable":true, "error":"OC-01 second sling is overstretched. Allow the load to settle."}
			strap["additional_legs"] = [{"member":WorldEntities.id_for(other),
				"point":InventoryItem.vector_array(crane._second_point), "root_point":InventoryItem.vector_array(rig.second_local),
				"hook_point":InventoryItem.vector_array(rig._hook_local), "length":rig.second_length_m}]
	var parts := {}
	for id in crane.maintenance.components:
		var part := crane.maintenance.component(id)
		parts[String(id)] = {"condition": part.condition, "fault": part.fault}
	return {"bridge": _axis(crane.bridge), "trolley": _axis(crane.trolley),
		"hoist": [crane.suspension.height, crane.suspension.target, crane.suspension.velocity, crane._hoist_precise],
		"hook": InventoryItem.transform_array(crane.hook.global_transform),
		"linear": InventoryItem.vector_array(crane.hook.linear_velocity),
		"angular": InventoryItem.vector_array(crane.hook.angular_velocity), "strap": strap,
		"impacts": crane.maintenance.impact_count, "parts": parts, "events": crane.maintenance.events.duplicate(true)}

static func _axis(axis: CraneTravelAxis) -> Array:
	return [axis.position, axis.velocity, axis._contact]

static func _number(value: Variant, low: float, high: float) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and value >= low and value <= high

static func _vector_ok(value: Variant, extent: float) -> bool:
	return value is Array and value.size() == 3 and _number(value[0], -extent, extent) \
		and _number(value[1], -extent, extent) and _number(value[2], -extent, extent)

static func _vector(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])

static func _pose_ok(value: Variant, extent: float) -> bool:
	var pose: Variant = InventoryItem.parse_pose(value)
	return pose is Transform3D and pose.basis.is_equal_approx(pose.basis.orthonormalized()) \
		and pose.origin.is_finite() and pose.origin.length() <= extent

static func _body_id(value: Variant, entities: Dictionary) -> bool:
	if not value is String or value.is_empty():
		return false
	if entities.records.has(value):
		return true
	# Steel fabrication tables have validated layout identities.
	return entities.get("layout_anchors",{}).has(value) or WorldFixedAnchors.known(value)

static func _endpoint_ok(id: Variant, gone: Variant, broken: bool, entities: Dictionary) -> bool:
	if not gone is bool or not id is String or id.is_empty():
		return false
	if not gone:
		var endpoint: Dictionary = entities.records.get(id,{})
		if endpoint.get("kind") == "oem_link":
			var recipe: Dictionary = WorldEntitySchema.recipes()[entities.records[endpoint.cartridge].definition]
			if recipe.role == &"arm" and int(endpoint.pivot) == 2: return false # Gripper
			if recipe.role == &"fork": return false # Moving tine
		return _body_id(id, entities)
	if not broken or entities.records.has(id):
		return false
	# A deleted layout table may remain in inert fracture history. It
	# cannot be resolved as a live root without a validated table record.
	if id.begins_with("layout:") and id.ends_with("/PlaceholderCollision"):
		var layout_id: String = id.trim_prefix("layout:").trim_suffix("/PlaceholderCollision")
		return not layout_id.is_empty() and not layout_id.contains("/") and not layout_id.contains("..") and not layout_id.contains("@") and not layout_id.contains(":")
	var serial := WorldEntitySchema.stock_serial(id)
	if serial == 0 and entities.has("articulation_version"):
		var parent := WorldEntitySchema.link_parent(id)
		if not entities.records.has(parent):
			serial = WorldEntitySchema.stock_serial(parent)
	return id in entities.get("removed", []) or (serial > 0 and serial < entities.get("next_scrap_id", 0))

static func _invalid(bolt: Dictionary, field: String, actual: Variant, expected: String) -> String:
	var label := "Fastener #%s group %s [%s -> %s]" % [
		str(bolt.get("id", "?")).left(20), str(bolt.get("group", "?")).left(20),
		str(bolt.get("a", "?")).left(96), str(bolt.get("b", "?")).left(96)]
	return WorldPersistence.invalid_field("connections", label, field, actual, expected) + " Got " + str(actual).left(280)

static func _bolt_issue(bolt: Dictionary) -> String:
	for key in ["id", "group"]:
		if not EquipmentCheckpoint.integer(bolt.get(key), 1, 2147483647):
			return _invalid(bolt, key, bolt.get(key), "an integer from 1 to 2147483647")
	if not EquipmentCheckpoint.integer(bolt.get("grade"), 0, FasteningTool.GRADES.size()-1):
		return _invalid(bolt, "grade", bolt.get("grade"), "a grade index from 0 to %d" % (FasteningTool.GRADES.size()-1))
	if not bolt.get("broken") is bool:
		return _invalid(bolt, "broken", bolt.get("broken"), "a boolean")
	if not bolt.get("source") is String:
		return _invalid(bolt, "source", bolt.get("source"), "a string")
	if not _number(bolt.get("load"), 0, 1.0e16):
		return _invalid(bolt, "load", bolt.get("load"), "0 to 1e16 N, finite")
	var limit := FasteningSystem.REACH + 0.00001
	if not _number(bolt.get("length"), FasteningSystem.TIP_LENGTH, limit):
		return _invalid(bolt, "length", bolt.get("length"), "%s to %s m, finite" % [FasteningSystem.TIP_LENGTH, limit])
	if not _pose_ok(bolt.get("head"), 200):
		var pose: Variant = InventoryItem.parse_pose(bolt.get("head"))
		if pose is Transform3D and pose.basis.is_equal_approx(pose.basis.orthonormalized()):
			return _invalid(bolt, "head.origin", bolt.head[3], "a finite point within 200 m")
		return _invalid(bolt, "head", bolt.get("head"), "four finite XYZ rows with a right-handed orthonormal basis")
	if not _vector_ok(bolt.get("back"), 200):
		return _invalid(bolt, "back", bolt.get("back"), "three finite coordinates each within ±200 m")
	return ""

static func validate(data: Variant, entities: Dictionary) -> String:
	if not data is Dictionary or not data.get("crane") is Dictionary:
		return "World fastener or crane table is missing or exceeds the format limit."
	var roots := {}
	var issue := validate_joints(data, entities, roots)
	if not issue.is_empty(): return issue
	return _validate_crane(data.crane, entities, roots)

static func validate_joints(data: Variant, entities: Dictionary, roots: Dictionary = {}) -> String:
	if not data is Dictionary or not data.get("bolts") is Array or data.bolts.size() > 10000 \
			or not entities.get("records") is Dictionary \
			or not EquipmentCheckpoint.integer(data.get("next_bolt"), 1, 2147483647) or not EquipmentCheckpoint.integer(data.get("next_group"), 1, 2147483647):
		return "World fastener or crane table is missing or exceeds the format limit."
	var issued := {}
	for record in entities.records.values():
		if record is Dictionary and record.get("ammo") is Dictionary:
			for list in ["rounds", "reserve"]:
				if not record.ammo.get(list) is Array:
					return "Invalid ammunition table."
				for round_data in record.ammo[list]:
					if not round_data is Dictionary or not EquipmentCheckpoint.integer(round_data.get("id"), 1, 2147483647):
						return "Invalid saved round identity."
					var id := int(round_data.id)
					if issued.has(id):
						return "The same round occurs twice in the saved ammunition."
					issued[id] = true
	var groups := {}
	var pairs := {}
	var edges := {}
	for bolt in data.bolts:
		if not bolt is Dictionary:
			return _invalid({}, "record", bolt, "a fastener dictionary")
		var fault := _bolt_issue(bolt)
		if not fault.is_empty():
			return fault
		var id := int(bolt.id)
		if issued.has(id):
			return _invalid(bolt, "id", id, "a uniquely owned serial")
		issued[id] = true
	var welds := []
	if data.has("welding"):
		var issue := WorldWelding.validate(data.welding, entities)
		if not issue.is_empty():
			return issue
		welds = data.welding.welds
	var latches: Variant = data.get("latches",[])
	var fault := WorldRobotics.validate_latches(latches,entities.records,data.bolts + welds)
	if not fault.is_empty(): return fault
	# All joint types share groups, reachable solver roots and crane constraints.
	# The owning table (never a field from an untrusted record) determines type.
	var index := 0
	for link: Dictionary in data.bolts + welds + latches:
		var non_bolt: bool = index >= data.bolts.size()
		index += 1
		for key in ["a", "b"]:
			if not _endpoint_ok(link.get(key), link.get("gone_" + key), link.broken, entities):
				return _invalid(link, key, [link.get(key), link.get("gone_" + key)], "a registered endpoint or documented fracture removal")
		if link.a == link.b:
			return _invalid(link, "b", link.b, "an endpoint distinct from a")
		var group := int(link.group)
		var pair: Array = [link.a, link.b]
		pair.sort()
		if groups.has(group) and groups[group] != pair:
			return _invalid(link, "group", group, "the endpoints %s" % [groups[group]])
		groups[group] = pair
		if link.broken:
			if link.get("root") != "":
				return _invalid(link, "root", link.get("root"), "an empty root after fracture")
			continue
		if not _body_id(link.get("root"), entities):
			return _invalid(link, "root", link.get("root"), "a registered compound root")
		for endpoint: String in pair:
			if entities.records.has(endpoint) and entities.records[endpoint].get("where") not in ["world", "mechanical"]:
				return "A stored or carried object cannot retain an installed fastener."
		if not non_bolt and entities.records.has(link.a) and entities.records.has(link.b):
			var front_pose: Variant = InventoryItem.parse_pose(entities.records[link.a].get("pose"))
			var back_pose: Variant = InventoryItem.parse_pose(entities.records[link.b].get("pose"))
			var head: Transform3D = InventoryItem.parse_pose(link.head)
			if front_pose == null or back_pose == null or (front_pose * head.origin).distance_to(back_pose * _vector(link.back)) > FasteningSystem.REACH + 0.02:
				return "Saved workpieces cannot be joined at these points."
		if pairs.has(pair) and pairs[pair] != group:
			return "Duplicate attachment group."
		pairs[pair] = group
		for endpoint: String in pair:
			if roots.has(endpoint) and roots[endpoint] != link.root:
				return "Joined components disagree about their solver root."
			roots[endpoint] = link.root
			if not edges.has(endpoint):
				edges[endpoint] = {}
			edges[endpoint][link.b if endpoint == link.a else link.a] = true
	for id in issued:
		if int(id) >= int(data.next_bolt):
			return "Fastener issuance counter would reuse a saved serial."
	for group in groups:
		if int(group) >= int(data.next_group):
			return "Connection counter would reuse a saved group."
	# The root must be reachable within each island, even in disconnected forged graphs.
	var seen := {}
	for member: String in roots:
		if seen.has(member):
			continue
		var queue: Array = [member]
		var found := false
		seen[member] = true
		while not queue.is_empty():
			var node: String = queue.pop_back()
			found = found or node == roots[member]
			for neighbor: String in edges[node]:
				if not seen.has(neighbor):
					seen[neighbor] = true
					queue.append(neighbor)
		if not found:
			return "Missing root in fastened assembly."
	return WorldRobotics.validate_islands(roots,entities.records)

static func _validate_crane(data: Dictionary, entities: Dictionary, roots: Dictionary) -> String:
	for key in ["bridge", "trolley"]:
		var axis: Variant = data.get(key)
		if not axis is Array or axis.size() != 3 or not _number(axis[0], -200, 200) \
				or not _number(axis[1], -10, 10) or not EquipmentCheckpoint.integer(axis[2], -1, 1):
			return "Invalid OC-01 axis position or motion."
	var hoist: Variant = data.get("hoist")
	if not hoist is Array or hoist.size() != 4 or not _number(hoist[0], 0, 100) \
			or not _number(hoist[1], 0, 100) or not _number(hoist[2], -10, 10) or not hoist[3] is bool \
			or not _pose_ok(data.get("hook"), 200) or not _vector_ok(data.get("linear"), 100) or not _vector_ok(data.get("angular"), 100):
		return "Invalid OC-01 hoist or physical hook state."
	var strap: Variant = data.get("strap")
	if not strap is Dictionary:
		return "Missing OC-01 strap table."
	if not strap.is_empty():
		if not entities.records.has(strap.get("member")) or not entities.records.has(strap.get("root")) \
				or (roots.has(strap.member) and roots[strap.member] != strap.root) or not _vector_ok(strap.get("point"), 100) \
				or not _vector_ok(strap.get("root_point"), 100) or not _vector_ok(strap.get("hook_point"), 1) \
				or not _number(strap.get("length"), 0.18, CraneRigging.MAX_LENGTH_M) or not strap.get("free_lock") is bool \
				or not EquipmentCheckpoint.integer(strap.get("free_center_mode"), 0, 1) or not _vector_ok(strap.get("free_center"), 100):
			return "Invalid OC-01 strap endpoint, root or length."
		var member: Dictionary = entities.records[strap.member]
		var root: Dictionary = entities.records[strap.root]
		var member_pose: Variant = InventoryItem.parse_pose(member.get("pose"))
		var root_pose: Variant = InventoryItem.parse_pose(root.get("pose"))
		var hook: Transform3D = InventoryItem.parse_pose(data.hook)
		if member.get("where") not in ["world", "mechanical"] or root.get("where") != "world" or member_pose == null or root_pose == null:
			return "A strap cannot attach to stored, held or missing equipment."
		if member.get("definition") == "veh_eye" and _vector(strap.point).distance_to(VehicleModule.EYE_POINT) > 0.001:
			return "Saved sling missed the lifting-eye aperture."
		var endpoint: Vector3 = root_pose * _vector(strap.root_point)
		if endpoint.distance_to(member_pose * _vector(strap.point)) > 0.08 or endpoint.distance_to(hook * _vector(strap.hook_point)) > float(strap.length) + 0.30:
			return "Saved rigging endpoints have separated."
		var legs: Variant = strap.get("additional_legs", [])
		if not legs is Array or legs.size() > 1:
			return "Invalid OC-01 sling leg count."
		for leg in legs:
			if not leg is Dictionary or not entities.records.has(leg.get("member")) or roots.get(leg.member, leg.member) != strap.root \
					or not _vector_ok(leg.get("point"), 100) or not _vector_ok(leg.get("root_point"), 100) \
					or not _vector_ok(leg.get("hook_point"), 1) or not _number(leg.get("length"), 0.18, CraneRigging.MAX_LENGTH_M):
				return "Invalid second sling member, endpoint or length."
			var other: Dictionary = entities.records[leg.member]
			if other.get("definition") == "veh_eye" and _vector(leg.point).distance_to(VehicleModule.EYE_POINT) > 0.001:
				return "Saved second sling missed the lifting-eye aperture."
			var pose: Variant = InventoryItem.parse_pose(other.get("pose"))
			var second: Vector3 = root_pose * _vector(leg.root_point)
			if roots.get(strap.member, strap.member) != strap.root or other.get("where") != "world" or pose == null \
					or second.distance_to(pose * _vector(leg.point)) > 0.08 \
					or second.distance_to(endpoint) < CraneRigging.MIN_SPREAD - 0.00001 \
					or _vector(leg.hook_point).distance_to(_vector(strap.hook_point)) > 0.00001 \
					or second.distance_to(hook * _vector(leg.hook_point)) > float(leg.length) + 0.30:
				return "Saved bridle points are incompatible or outside their paid lengths."
	if not EquipmentCheckpoint.integer(data.get("impacts"), 0, 30) or not data.get("parts") is Dictionary \
			or data.parts.size() != CraneMaintenance.COMPONENTS.size() or not data.get("events") is Array:
		return "Invalid OC-01 maintenance table."
	for key in CraneMaintenance.COMPONENTS:
		var part: Variant = data.parts.get(key)
		if not part is Dictionary or not EquipmentCheckpoint.integer(part.get("condition"), 0, MaintenanceComponent.Condition.BROKEN) \
				or not part.get("fault") is String:
			return "Invalid OC-01 component condition."
	for index in data.events.size():
		var issue := validate_service_event(index, data.events[index])
		if not issue.is_empty():
			return issue
	return ""

static func validate_service_event(index: int, event: Variant) -> String:
	var id := "OC-01 service event %d" % (index + 1)
	if not event is Dictionary:
		return WorldPersistence.invalid_field("crane", id, "record", event, "a service event dictionary")
	if event.get("axis") not in ["bridge", "trolley"]:
		return WorldPersistence.invalid_field("crane", id, "axis", event.get("axis"), "bridge or trolley")
	# JSON decodes integers as floats; Array.has uses type-sensitive equality.
	var side: Variant = event.get("side")
	if not EquipmentCheckpoint.integer(side, -1, 1) or int(side) == 0:
		return WorldPersistence.invalid_field("crane", id, "side", side, "a signed endstop direction (−1 or +1)")
	if not _number(event.get("speed"), 0, 10):
		return WorldPersistence.invalid_field("crane", id, "speed", event.get("speed"), "a finite impact magnitude in [0, 10] m/s")
	if not event.get("fault") is String:
		return WorldPersistence.invalid_field("crane", id, "fault", event.get("fault"), "a fault description")
	var components: Variant = event.get("components")
	if not components is Array or components.is_empty() or components.size() > CraneMaintenance.COMPONENTS.size():
		return WorldPersistence.invalid_field("crane", id, "components", components, "a list of affected components")
	var seen := {}
	for component in components:
		if not (component is String or component is StringName) or not CraneMaintenance.COMPONENTS.has(component) or seen.has(component):
			return WorldPersistence.invalid_field("crane", id, "components", component, "a distinct OC-01 component identifier")
		seen[component] = true
	return ""

static func restore(facility: Node3D, data: Dictionary) -> String:
	var crane: BridgeCrane = facility.overhead_crane
	if crane.rigging.is_attached():
		return "World connections require a fresh staging Facility."
	var issue := restore_joints(facility, data)
	if not issue.is_empty(): return issue
	return _restore_crane(facility, crane, data.crane)

static func restore_joints(facility: Node3D, data: Dictionary) -> String:
	var system: FasteningSystem = facility.fastening
	if not system.connections.is_empty() or not system.failed.is_empty() or not system.failed_welds.is_empty():
		return "World connections require a fresh staging Facility."
	var groups := {}
	var preferred_roots := {}
	for row in data.bolts:
		var a := WorldEntities.resolve(facility, row.a) as PhysicsBody3D if not row.gone_a else null
		var b := WorldEntities.resolve(facility, row.b) as PhysicsBody3D if not row.gone_b else null
		if (a == null and not row.gone_a) or (b == null and not row.gone_b) or (a != null and a == b):
			return "Cannot resolve fastener #%d endpoints." % int(row.id)
		var id := int(row.id)
		if system._issued.has(id) and system._issued[id].get_ref() != null:
			return "Installed fastener #%d is also held elsewhere." % id
		var pose: Transform3D = InventoryItem.parse_pose(row.head)
		var back := _vector(row.back)
		if not row.broken and (not system.compatible(a) or not system.compatible(b) \
				or system.anchored(a) and system.anchored(b) \
				or a.to_global(pose.origin).distance_to(b.to_global(back)) > FasteningSystem.REACH + 0.02):
			return "Fastener #%d has incompatible or separated workpieces." % id
		var bolt := InstalledFastener.new()
		bolt.id = id
		bolt.grade = FasteningTool.GRADES[int(row.grade)]
		bolt.group_id = int(row.group)
		bolt.a = a
		bolt.b = b
		bolt.local_a = pose.origin
		bolt.local_b = back
		bolt.local_orientation = pose.basis
		bolt.visual_length = float(row.length)
		bolt.load_estimate = float(row.load)
		bolt.failure_source = row.source
		system._issued[id] = weakref(bolt)
		system._next_bolt = maxi(system._next_bolt, id + 1)
		system._next_group = maxi(system._next_group, bolt.group_id + 1)
		if row.broken:
			bolt.state = InstalledFastener.State.FAILED
			bolt.failed_a_id = row.a
			bolt.failed_b_id = row.b
			system.failed.append(bolt)
			system.last_failed_group = bolt.group_id
		else:
			bolt.state = InstalledFastener.State.INSTALLED
			var group := groups.get(bolt.group_id) as FastenerConnection
			if group == null:
				group = FastenerConnection.new()
				group.id = bolt.group_id
				group.a = a
				group.b = b
				group.created_revision = system.topology_revision + 1
				system.connections.append(group)
				groups[group.id] = group
			group.bolts.append(bolt)
			system._installed[id] = bolt
			var root := WorldEntities.resolve(facility, row.root) as PhysicsBody3D
			if root == null:
				return "Fastened assembly root is unavailable."
			preferred_roots[root] = root.sleeping if root is RigidBody3D else false
		if a != null:
			system.attach_visual(bolt, system.make_bolt_visual(bolt))
	if data.has("welding"):
		var issue := WorldWelding.restore(facility, data.welding, groups, preferred_roots)
		if not issue.is_empty():
			return issue
	for row: Dictionary in data.get("latches",[]):
		var link := FastenerConnection.new()
		link.id = int(row.group)
		link.a = WorldEntities.resolve(facility,row.a) as VehicleModule
		link.b = WorldEntities.resolve(facility,row.b) as VehicleModule
		var root := WorldEntities.resolve(facility,row.root) as PhysicsBody3D
		if not link.a or not link.b or not root: return "Missing socket hardware."
		RoboticsService.lock_link(link)
		system.connections.append(link)
		groups[link.id] = link
		preferred_roots[root] = root.sleeping if root is RigidBody3D else false
	system._next_bolt = maxi(system._next_bolt, int(data.next_bolt))
	system._next_group = maxi(system._next_group, int(data.next_group))
	if not groups.is_empty():
		system.rebuild(preferred_roots)
		for preferred in preferred_roots:
			if system.physics_root(preferred) != preferred:
				return "Saved assembly root conflicts with its fixed support."
			if preferred is RigidBody3D and not preferred.freeze:
				preferred.sleeping = preferred_roots[preferred]
		for part in facility.get_tree().get_nodes_in_group(&"vehicle_modules"):
			if facility.is_ancestor_of(part) and part.module_kind==&"fork":
				preload("res://scripts/scrap/fork_carrier.gd").restore(facility.scrap_supply)
				break
	return ""

static func _restore_crane(facility: Node3D, crane: BridgeCrane, data: Dictionary) -> String:
	for axis_record in [[crane.bridge, data.bridge, crane.bridge_speed], [crane.trolley, data.trolley, crane.trolley_speed]]:
		var axis := axis_record[0] as CraneTravelAxis
		var row: Array = axis_record[1]
		if not _number(row[0], axis.lower - 0.0001, axis.upper + 0.0001) or absf(row[1]) > float(axis_record[2]) + 0.001:
			return "Saved OC-01 travel exceeds the installed rail limits."
		axis.position = clampf(row[0], axis.lower, axis.upper)
		axis.velocity = row[1]
		axis._contact = int(row[2])
	var motor := crane.suspension
	var minimum := motor.outlet_height - motor.maximum_length
	var maximum := motor.outlet_height - motor.minimum_length
	if not _number(data.hoist[0], minimum - 0.0001, maximum + 0.0001) or not _number(data.hoist[1], minimum - 0.0001, maximum + 0.0001) \
			or absf(data.hoist[2]) > crane.hoist_speed + 0.001:
		return "Saved hoist is outside its travel or speed limits."
	motor.height = clampf(data.hoist[0], minimum, maximum)
	motor.request_height(data.hoist[1])
	motor.velocity = data.hoist[2]
	crane._hoist_precise = data.hoist[3]
	var hook_pose: Transform3D = InventoryItem.parse_pose(data.hook)
	if crane.outlet_position().distance_to(hook_pose.origin) > motor.length() + 0.5:
		return "Saved hook lies beyond its paid-out suspension."
	crane.hook.global_transform = hook_pose
	crane.hook.linear_velocity = _vector(data.linear)
	crane.hook.angular_velocity = _vector(data.angular)
	crane.fastening_system.sync_body_transform(crane.hook)
	crane.maintenance.impact_count = int(data.impacts)
	crane.maintenance.restore_history(data.events)
	for key in data.parts:
		var part := crane.maintenance.component(key)
		var row: Dictionary = data.parts[key]
		part.apply_damage(int(row.condition), row.fault)
	crane._present()
	var strap: Dictionary = data.strap
	if strap.is_empty():
		return ""
	var member := WorldEntities.resolve(facility, strap.member) as RigidBody3D
	var root := WorldEntities.resolve(facility, strap.root) as RigidBody3D
	if member == null or root == null or crane.mass_properties.resolve(member).root != root or root.freeze:
		return "Saved strap needs an available, movable assembly."
	root.lock_rotation = strap.free_lock
	if int(strap.free_center_mode) == RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM:
		root.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		root.center_of_mass = _vector(strap.free_center)
	else:
		root.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_AUTO
	var info := crane.mass_properties.resolve(member)
	var local_point := _vector(strap.point)
	var load_point := root.to_global(_vector(strap.root_point))
	var hook_point := crane.hook.to_global(_vector(strap.hook_point))
	if not info.is_liftable() or member.to_global(local_point).distance_to(load_point) > 0.08 \
			or hook_point.distance_to(load_point) > float(strap.length) + 0.30:
		return "Saved strap cannot reach its original attachment points."
	var issue := crane.rigging.restore_connection(crane.hook, hook_point, root, load_point, info.mass_kg, info.local_center, strap.length)
	if issue.is_empty():
		crane.rigging.first_limit_n = BridgeCrane.leg_capacity(member)
		var legs: Array = strap.get("additional_legs", [])
		if not legs.is_empty():
			var leg: Dictionary = legs[0]
			var other := WorldEntities.resolve(facility, leg.member) as RigidBody3D
			if other == null or crane.mass_properties.resolve(other).root != root:
				crane.rigging.detach()
				return "Saved second sling lost its assembly."
			var second := root.to_global(_vector(leg.root_point))
			issue = crane.rigging.add_leg(second, leg.length, BridgeCrane.leg_capacity(other), true)
			if not issue.is_empty():
				crane.rigging.detach()
				return issue
			crane._second_target = weakref(other)
			crane._second_point = _vector(leg.point)
		crane._rig_target = weakref(member)
		crane._rig_point = local_point
		crane._rig_revision = crane.fastening_system.topology_revision
		# Older saves rated only the attachment island. Restore those exact
		# endpoints first, then recheck the entire mechanism before the first
		# strap impulse. Overloads release with the usual in-world feedback.
		crane._rig_refresh_time = 0.0
	return issue
