class_name WorldRobotics
extends RefCounted

static func validate(data: Dictionary) -> String:
	if not data.entities.get("grapple_lane",false) is bool: return "Invalid grapple lane"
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
		var split: bool = data.entities.has("articulation_version") and recipe.role in [&"arm",&"leg",&"fork"]
		if state.has("fork_locked") != (split and recipe.role==&"fork") or not state.get("fork_locked",false) is bool:
			return "Invalid fork lock on "+id
		if state.has("extension") != (split and String(row.definition).begins_with("oem_arm_ra1_")) or not WorldPersistence.number(state.get("extension",0),0,1):
			return "Invalid reach stroke on "+id
		if state.has("line"):
			if not String(row.definition).begins_with("oem_arm_ga1_") or not state.line is Dictionary or not preload("res://scripts/robotics/grapple.gd").valid(state.line):
				return "Invalid grapple on "+id
		if state.has("leg_angles") and not (split and recipe.role==&"leg"):
			return "Unexpected leg bearing command on " + id
		if state.has("swing") and not (split and recipe.role == &"arm"):
			return "Unexpected arm bearing command on " + id
		if state.has("targets") != (split and recipe.role == &"arm"):
			return "Unexpected actuator target state on " + id
		if not WorldPersistence.number(state.get("version"),1,1) or (not split and not is_equal_approx(row.mass,recipe.mass)):
			return "Invalid OEM version or mass on " + id
		if not state.get("label") is String or state.label.length()>32 or not state.get("primary") is bool or not WorldPersistence.number(state.get("slot"),0,10) or state.slot != int(state.slot):
			return "Invalid optical assignment on " + id
		if not recipe.role in OemCatalog.OPTICAL and (state.primary or state.slot != 0 or not state.label.is_empty()):
			return "Non-optical assignment on " + id
		if not WorldPersistence.number(state.get("pose"),-1,1) or (state.pose != 0 and not recipe.role in OemCatalog.ARTICULATED):
			return "Invalid actuator travel on " + id
	return ""

# Each recipe and pivot index names one immutable hinge configuration.
# Validate complete, contiguous chains before resolving connection endpoints.
static func validate_links(records: Dictionary) -> String:
	var expected := {}
	for id: String in records:
		var row: Dictionary = records[id]
		var recipe: Dictionary = WorldEntitySchema.recipes().get(row.definition,{})
		if recipe.get("role")==&"fork":
			if not OemCatalog.Fork.valid_links(records,id): return "Invalid FL-3 mast or tine on "+id
			expected[id+"-L0"] = true
			continue
		if recipe.get("role") not in [&"arm",&"leg"]: continue
		var arm: bool = recipe.role == &"arm"
		var tier: int = recipe.stage
		var masses := OemLimbs.masses(tier,arm,recipe.mass)
		if row.where != "world" or not is_equal_approx(row.mass,masses[0]):
			return "Invalid cartridge ownership or mass on " + id
		var targets: Variant = row.oem.get("targets") if row.get("oem") is Dictionary else null
		if arm and (not targets is Array or targets.size() not in [0,masses.size()-1]):
			return "Invalid arm target count on " + id
		# B.7.1 and earlier chains have only the three original hinge
		# commands. Preserve their narrower limits and validation unchanged.
		var stance: bool = not arm and row.get("oem") is Dictionary and row.oem.has("leg_angles")
		if stance:
			var bearings: Variant = row.oem.leg_angles
			if not bearings is Array or bearings.size()!=3: return "Invalid leg bearings on " + id
			for j in 3:
				var stop := OemLimbs.leg_stops(recipe.get("leg_family",""))[j]
				if not WorldPersistence.number(bearings[j],-stop,stop):
					return "Invalid leg bearing command on " + id
		var spatial: bool = arm and row.oem.has("swing")
		if spatial:
			if not row.oem.swing is Array or row.oem.swing.size()!=3: return "Invalid arm bearings on " + id
			for j in 3:
				var stop := OemLimbs.EXTRA_STOPS[j]
				if not WorldPersistence.number(row.oem.swing[j],-stop,stop):
					return "Invalid bearing command on " + id
		var previous: Transform3D = InventoryItem.parse_pose(row.pose)
		var axis := Vector3.FORWARD*float(recipe.hand) if arm else Vector3.RIGHT
		for i in masses.size()-1:
			var key := "%s-L%d" % [id,i]
			var link: Dictionary = records.get(key,{})
			if link.get("kind") != "oem_link" or not is_equal_approx(link.mass,masses[i+1]):
				return "Missing link or invalid mass on " + key
			expected[key] = true
			var limits := OemLimbs.span(row.oem,tier,i) if spatial and i!=1 else OemLimbs.limits(tier,arm,i)
			if arm and not targets.is_empty() and not WorldPersistence.number(targets[i],limits.x,limits.y):
				return "Invalid joint command on " + key
			var frame := previous*OemLimbs.anchor(tier,arm,i)
			if i==2 and row.oem.has("extension"): frame.origin += frame.basis.y*OemLimbs.REACH_STROKE*row.oem.extension
			var pose: Transform3D = InventoryItem.parse_pose(link.pose)
			var angle := rad_to_deg(frame.basis.y.signed_angle_to(pose.basis.y,frame.basis*axis))
			# Allow bounded solver compliance under contact and load.
			var invalid := (pose.basis*axis).angle_to(frame.basis*axis)>deg_to_rad(10.) or angle<limits.x-10. or angle>limits.y+10.
			if stance and (i==0 or i==masses.size()-2):
				var angles := (frame.basis.inverse()*pose.basis).get_euler(EULER_ORDER_YZX)*180./PI
				var roll := OemLimbs.LEG_LIMIT.x if i==0 else OemLimbs.LEG_LIMIT.z
				var yaw := OemLimbs.LEG_LIMIT.y if i==0 else 0.
				invalid = absf(angles.y)>yaw+10. or absf(angles.z)>roll+10. or angles.x<limits.x-10. or angles.x>limits.y+10.
			if spatial and i!=1:
				# Wrist has all three axes. A motor can be deflected past
				# its requested travel under load. Check the physical yoke.
				var euler := (frame.basis.inverse()*pose.basis).get_euler(EULER_ORDER_ZXY)*180./PI
				invalid = i==0 and (absf(euler.y)>10. or absf(euler.x)>82. or absf(euler.z)>92.)
			if pose.origin.distance_to(frame.origin) > .03 or invalid:
				return "Invalid hinge pose on %s (offset %.4f m, angle %.2f degrees)" % [key,pose.origin.distance_to(frame.origin),angle]
			previous = pose
	for id: String in records:
		if records[id].source == "link" and not expected.has(id):
			return "Orphan actuator link " + id
	return ""

# A moving island has one hinge body as its solver root. A rigid path
# back to its own cartridge, including through other cartridges, would
# close a loop across a bearing that the live fastening tools protect.
static func validate_islands(roots: Dictionary, records: Dictionary) -> String:
	var parents := {}
	for id: String in roots:
		var root: String = roots[id]
		var row: Dictionary = records.get(id,{})
		if row.get("kind") == "oem_link":
			if root != id:
				return "A moving link must own its rigid island: " + id
			parents[id] = roots.get(row.cartridge,row.cartridge)
		if records.get(root,{}).get("kind") == "oem_link":
			if row.is_empty() or row.base_mobility == ObjectDefinition.Mobility.FIXED or row.mobility == ObjectDefinition.Mobility.FIXED:
				return "Fixed anchor on moving link " + root
	var checked := {}
	for id: String in parents:
		var path := {}
		var cursor := id
		while parents.has(cursor) and not checked.has(cursor):
			if path.has(cursor): return "Rigid loop across actuator " + cursor
			path[cursor] = true
			cursor = parents[cursor]
		checked.merge(path)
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
		if not RoboticsService.fits(a.definition,b.definition): return "Wrong module for " + row.a
		var dock: Transform3D = InventoryItem.parse_pose(a.pose)
		var pack: Transform3D = InventoryItem.parse_pose(b.pose)
		if not RoboticsService.seated(a.definition,dock,pack):
			return "Module out of seat on " + row.a
	return ""
