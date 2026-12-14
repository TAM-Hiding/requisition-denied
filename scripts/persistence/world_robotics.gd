class_name WorldRobotics
extends RefCounted

static func validate(data: Dictionary) -> String:
	var enabled := data.has("robotics_version")
	if enabled != data.connections.has("latches") or (enabled and not WorldPersistence.number(data.robotics_version,1,1)):
		return "Incomplete or unsupported robotics extension."
	for id: String in data.entities.records:
		var row: Dictionary = data.entities.records[id]
		if not String(row.definition).begins_with("oem_"):
			if row.has("oem"): return "Unexpected OEM state on " + id
			continue
		var recipe: Dictionary = WorldEntitySchema.recipes().get(row.definition,{})
		if not enabled or not row.get("oem") is Dictionary or not recipe.has("role") or row.kind != "vehicle_module":
			return "Missing OEM hardware record for " + id
		var state: Dictionary = row.oem
		if not WorldPersistence.number(state.get("version"),1,1) or not is_equal_approx(row.mass,recipe.mass):
			return "Invalid OEM version or mass on " + id
		if not state.get("label") is String or state.label.length()>32 or not state.get("primary") is bool or not WorldPersistence.number(state.get("slot"),0,10) or state.slot != int(state.slot):
			return "Invalid optical assignment on " + id
		if not recipe.role in OemCatalog.OPTICAL and (state.primary or state.slot != 0 or not state.label.is_empty()):
			return "Non-optical assignment on " + id
		if not WorldPersistence.number(state.get("pose"),-1,1) or (state.pose != 0 and not recipe.role in OemCatalog.ARTICULATED):
			return "Invalid actuator travel on " + id
	return ""

static func validate_latches(rows: Variant, records: Dictionary, joints: Array) -> String:
	if not rows is Array: return "Missing latch list."
	var occupied := {}
	var groups := {}
	var fixed := {}
	for joint: Dictionary in joints:
		groups[int(joint.group)] = true
		if not joint.broken:
			fixed[joint.a] = true
			fixed[joint.b] = true
	for row in rows:
		if not row is Dictionary or not WorldPersistence.number(row.get("group"),1,9007199254740991) or row.group != int(row.group) or groups.has(int(row.group)):
			return "Invalid or duplicate latch group."
		groups[int(row.group)] = true
		if not row.get("a") is String or not row.get("b") is String or not records.has(row.a) or not records.has(row.b) or row.get("broken") != false or row.get("gone_a") != false or row.get("gone_b") != false:
			return "Invalid socket endpoints."
		if occupied.has(row.a) or occupied.has(row.b) or fixed.has(row.b):
			return "Multiple retention paths at " + row.a
		occupied[row.a] = true
		occupied[row.b] = true
		var a: Dictionary = records[row.a]
		var b: Dictionary = records[row.b]
		var fits := {"oem_socket_vc":"veh_cluster","oem_socket_bp_1":"veh_battery_1","oem_socket_bp_2":"veh_battery_2","oem_socket_bp_3":"veh_battery_3"}
		if fits.get(a.definition) != b.definition: return "Wrong module for " + row.a
		var dock: Transform3D = InventoryItem.parse_pose(a.pose)
		var pack: Transform3D = InventoryItem.parse_pose(b.pose)
		if (dock * RoboticsService.SEAT).distance_to(pack.origin) > .001 or dock.basis.get_rotation_quaternion().angle_to(pack.basis.get_rotation_quaternion()) > .002:
			return "Module out of seat on " + row.a
	return ""
