class_name WorldEntitySchema
extends RefCounted

# SHA-256 of sorted "definition-id=kind" for the Facility authored in this format.
# The smaller profile starts without the Engineering Hall reference layout.
const CATALOGS := ["c50231eb9b66d44609c5d0cc71ba0f1dc45c56e235ff7470803b7b4d75b7ab57",
	"64be9cd460e57a72825e99964875c5968c1abea2ec25df649eb5dde05f7865a7"]
const SATCHEL := "@satchel"
const MAX_ENTITIES := 20000
const MAX_ID := 2147483646
static var _recipes := {}

static func valid_vec(value: Variant) -> bool:
	if not value is Array or value.size() != 3:
		return false
	for number in value:
		if typeof(number) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(number)) or absf(float(number)) > 1.0e6:
			return false
	return true

static func pose(value: Variant) -> Variant:
	var result: Variant = InventoryItem.parse_pose(value)
	if result != null and result.origin.is_finite() and result.origin.length() <= 1.0e6 and result.basis.is_equal_approx(result.basis.orthonormalized()):
		return result
	return null

static func integer(value: Variant, low: int, high: int) -> bool:
	return EquipmentCheckpoint.integer(value, low, high)

static func recipes() -> Dictionary:
	if _recipes.is_empty():
		_recipes["op01"] = {"kind":"object"}
		_recipes[DeliverySkid.ID] = {"kind":"object"}
		for entry in ScrapSupply.EquipmentStock.entries():
			var kind := "belt" if entry.recipe=="equip_rail" else ("gun" if entry.recipe=="equip_tool" else "container")
			_recipes[entry.recipe] = {"kind":kind,"mass":entry.mass}
		for entry in ScrapCatalog.entries():
			_recipes[entry.recipe] = {"kind":"object"}
		for entry: Dictionary in VehicleCatalog.entries() + OemCatalog.entries():
			_recipes[entry.recipe] = {"kind":"vehicle_module","role":entry.module_kind,"stage":entry.get("stage",0),"hand":entry.get("handedness",0),"mass":entry.mass, "capacity_wh":float(entry.get("capacity_wh", 0.0)),
				"peak_s":float(entry.get("peak_s", 0.0))}
	return _recipes

static func stock_serial(id: String) -> int:
	var raw := id.trim_prefix("RD-SCRAP-")
	if raw == id or raw.length() > 10 or not raw.is_valid_int():
		return 0
	var serial := raw.to_int()
	return serial if serial > 0 and serial <= MAX_ID and str(serial) == raw else 0

# Removed, fractured endpoints no longer have a live row. Only a
# canonical pivot suffix and an issued cartridge serial can name one.
static func link_parent(id: String) -> String:
	if id.right(3) not in ["-L0","-L1","-L2","-L3"]: return ""
	var parent := id.left(-3)
	return parent if stock_serial(parent) > 0 else ""

# Only a caller staging a Builder world supplies a trusted profile from its
# design. The ordinary reader still requires one of the fixed v1 catalogs.
static func validate(data: Dictionary, authored_profile: Dictionary = {}) -> String:
	if not data.get("records") is Dictionary or not data.get("authored") is Dictionary or not data.get("removed") is Array \
			or not data.get("bindings") is Dictionary or not data.get("hand_origin") is String or not integer(data.get("next_scrap_id"), 1, MAX_ID):
		return "Invalid world entity manifest."
	var articulated := data.has("articulation_version")
	if articulated and not integer(data.articulation_version,1,1):
		return "Unsupported actuator version."
	var records: Dictionary = data.records
	var authored: Dictionary = data.authored
	if records.size() > MAX_ENTITIES or authored.size() > 100 or data.removed.size() > authored.size():
		return "World entity manifest exceeds its limits."
	var signature := PackedStringArray()
	for id in authored:
		if not id is String or not authored[id] is String:
			return "Invalid authored definition."
		signature.append(id + "=" + authored[id])
	signature.sort()
	if not authored_profile.is_empty():
		if authored != authored_profile:
			return "Builder checkpoint fixtures do not match this department."
	elif not CATALOGS.has("\n".join(signature).sha256_text()):
		return "Authored Facility definitions do not match this world format."
	var removed := {}
	for id in data.removed:
		if not authored.has(id) or removed.has(id) or records.has(id):
			return "Invalid or duplicate removed entity."
		removed[id] = true
	for id in authored:
		if not records.has(id) and not removed.has(id):
			return "Missing authored entity " + id
	if not records.has("RD018-AURORA"):
		return "The Facility has no persistent Aurora probe."
	var slots := {}
	var orders := {}
	var rounds := {}
	var rails := {}
	for id in records:
		if not id is String or id.is_empty() or not records[id] is Dictionary:
			return "Invalid entity identity or record."
		var row: Dictionary = records[id]
		if not row.get("kind") is String or not row.get("definition") is String or not row.get("source") is String:
			return "Invalid entity definition: " + id
		if row.has("peak_used_s"):
			var rating: Dictionary = recipes().get(row.definition,{})
			if row.source!="stock" or rating.get("role")!=&"battery" or rating.get("peak_s",0.)<=0. \
					or not WorldPersistence.number(row.peak_used_s,0.,rating.peak_s):
				return "Invalid battery peak duration on " + id
		if row.has("forward_quarters") != (articulated and row.definition == "veh_cluster") or (row.has("forward_quarters") and not integer(row.forward_quarters,0,3)):
			return "Invalid VC-1 forward assignment on " + id
		if row.has("pilot_steering") and (row.definition != "veh_cluster" or not integer(row.pilot_steering,0,2)):
			return "Invalid head steering mode on " + id
		if row.has("park_after_stop") and (row.definition != "veh_cluster" or not row.park_after_stop is bool or not row.has("parking_brake") or (row.park_after_stop and row.parking_brake)):
			return "Invalid pending Park request on " + id
		if row.has("parking_brake") and (row.definition != "veh_cluster" or not row.parking_brake is bool):
			return "Invalid parking brake on " + id
		if authored.has(id):
			if row.get("source") != "authored" or row.get("definition") != id or row.get("kind") != authored[id]:
				return "Unsupported authored definition: " + id
		elif row.source == "link":
			if not articulated or row.kind != "oem_link" or row.definition != "segment" or row.get("where") != "world" or row.has("charge_wh") \
					or row.get("base_mobility") != ObjectDefinition.Mobility.MOVABLE or row.get("mobility") != -1 \
					or not row.get("cartridge") is String or not integer(row.get("pivot"),0,3) or id != "%s-L%d" % [row.cartridge,int(row.pivot)]:
				return "Invalid actuator link definition: " + id
		else:
			var serial := stock_serial(id)
			var recipe: Dictionary = recipes().get(row.definition, {})
			if row.source != "stock" or serial == 0 or serial >= int(data.next_scrap_id) or recipe.is_empty() or row.kind != recipe.kind:
				return "Unsupported generated definition or serial: " + id
			if row.kind == "vehicle_module" and recipe.capacity_wh > 0:
				if not WorldPersistence.number(row.get("charge_wh"), 0, recipe.capacity_wh):
					return WorldPersistence.invalid_field("vehicles", id, "charge_wh", row.get("charge_wh"), "charge within the battery's rated Wh capacity")
			elif row.has("charge_wh"):
				return "Charge recorded on a component without a battery: " + id
		if row.definition == "op01":
			if not valid_probe(row.get("probe"),row.get("where"),id):
				return "Invalid OP/01 equipment state: " + id
		elif row.has("probe"):
			return "Probe state attached to other equipment: " + id
		var issue := validate_row(id, row, records, slots, orders, rounds)
		if not issue.is_empty():
			return issue
	var contents_mass := {}
	for id in records:
		var row: Dictionary = records[id]
		if row.where in ["storage", "mount"] and row.owner != SATCHEL:
			contents_mass[row.owner] = float(contents_mass.get(row.owner, 0)) + float(row.mass)
	for id in records:
		var row: Dictionary = records[id]
		if row.kind in ["belt", "socket", "pouch", "container"]:
			if typeof(row.get("tare")) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(row.tare)) or row.tare <= 0 \
					or not is_equal_approx(float(row.mass), float(row.tare) + float(contents_mass.get(id, 0))):
				return "Loaded mass disagrees with contents: " + id
	for id in records:
		var row: Dictionary = records[id]
		if row.where != "mount":
			continue
		var limit := int(records[row.owner].cells)
		for cell in range(int(row.cell), int(row.cell) + int(row.cells)):
			var position: String = row.owner + ":" + str(cell)
			if cell >= limit or rails.has(position) or (int(row.direction) == 180 and not row.reversible):
				return "Conflicting belt attachment at " + position
			rails[position] = id
	for owner in orders:
		for index in orders[owner].size():
			if not orders[owner].has(index):
				return "Missing inventory order in " + str(owner)
	if not slots.has("chassis"):
		return "The integrated thigh socket is missing."
	for id in records:
		var owner: String = id
		var chain := {}
		while owner != SATCHEL and records[owner].where in ["mount", "storage"]:
			if chain.has(owner):
				return "Cyclic ownership at " + id
			chain[owner] = true
			owner = records[owner].owner
	var origin: String = data.hand_origin
	if not origin.is_empty() and (not slots.has("hand") or not is_container(records, origin)):
		return "Unresolved active hand return location."
	for key in data.bindings:
		if not key is String or key not in ["2", "3", "4", "5", "6", "7", "8", "9"] or not records.has(data.bindings[key]):
			return "Unresolved equipment binding."
		if records[data.bindings[key]].kind not in ["pouch", "socket"]:
			return "Hotkey points to an incompatible entity."
	return WorldRobotics.validate_links(records) if articulated else ""

static func is_container(records: Dictionary, id: String) -> bool:
	return id == SATCHEL or (records.get(id) is Dictionary and records[id].get("kind") in ["socket", "pouch", "container"])

static func physical_issue(id: String, row: Dictionary, field: String, expected: String) -> String:
	var where := str(row.get("where", "unknown"))
	var context := "ownership=%s parent=%s" % [where, str(row.get("owner", "Otis" if where in ["worn","chassis","hand"] else "world"))]
	if field == "pose":
		var parsed: Variant = InventoryItem.parse_pose(row.get(field))
		if parsed is Transform3D:
			context += " determinant=%s axis_lengths=%s" % [parsed.basis.determinant(), parsed.basis.get_scale()]
	return WorldPersistence.invalid_field("entities", id, field, row.get(field), expected, context)

static func validate_row(id: String, row: Dictionary, records: Dictionary, slots: Dictionary, orders: Dictionary, serials: Dictionary) -> String:
	if pose(row.get("pose")) == null:
		return physical_issue(id, row, "pose", "a finite rigid transform within the world bounds")
	for field: String in ["linear_velocity", "angular_velocity"]:
		if not valid_vec(row.get(field)):
			return physical_issue(id, row, field, "three finite components within ±1,000,000")
	if not row.get("condition") is String or not integer(row.get("base_mobility"), 0, 2) or not integer(row.get("mobility"), -1, 2) \
			or not row.get("frozen") is bool or not row.get("sleeping") is bool or not row.get("rotation_locked") is bool:
		return "Invalid physical state: " + id
	if typeof(row.get("mass")) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(row.mass) or row.mass <= 0 or row.mass > 1.0e9:
		return "Invalid body mass: " + id
	var where: Variant = row.get("where")
	if where not in ["world", "mechanical", "storage", "hand", "worn", "chassis", "mount"]:
		return "Unknown owner type: " + id
	if row.kind in ["belt", "socket", "pouch"] and (not integer(row.get("cells"), 1, 6) or not row.get("reversible") is bool):
		return "Invalid mounting definition: " + id
	if where not in ["mechanical", "mount", "storage"] and row.has("owner"):
		return "Conflicting ownership references: " + id
	var mobility := int(row.mobility) if int(row.mobility) >= 0 else int(row.base_mobility)
	if (where == "hand" and mobility != ObjectDefinition.Mobility.CARRYABLE) or (where == "storage" and mobility == ObjectDefinition.Mobility.FIXED):
		return "Incompatible ownership and mobility: " + id
	if where in ["hand", "worn", "chassis"]:
		if slots.has(where):
			return "Conflicting equipment ownership: " + str(where)
		slots[where] = id
	if (row.kind == "socket") != (where == "chassis") or (where == "worn" and row.kind != "belt"):
		return "Invalid wearable ownership: " + id
	if where in ["mount", "mechanical", "storage"] and not row.get("owner") is String:
		return "Missing owner: " + id
	if where == "mechanical" and (row.kind != "component" or not row.owner.begins_with("mount:")):
		return "Invalid mechanical mount: " + id
	if where == "mount":
		var owner: Variant = records.get(row.owner)
		if row.kind != "pouch" or not owner is Dictionary or not owner.get("kind") is String or owner.kind != "belt" or not integer(row.get("cell"), 0, 5) or not integer(row.get("direction"), 0, 180) or int(row.direction) not in [0, 180]:
			return "Invalid belt attachment: " + id
	if where == "storage":
		if not is_container(records, row.owner) or not integer(row.get("order"), 0, records.size()) or not row.get("packed") is bool or pose(row.get("internal_pose")) == null:
			return "Invalid storage relationship: " + id
		if not orders.has(row.owner):
			orders[row.owner] = {}
		if orders[row.owner].has(int(row.order)):
			return "Duplicate inventory slot in " + row.owner
		orders[row.owner][int(row.order)] = id
	if row.kind == "container" and not row.get("opened") is bool:
		return "Missing container opening state: " + id
	if row.definition == "equip_rail" and where != "world":
		return "A structural rail cannot be worn or stored."
	if row.kind == "gun" or row.definition == "equip_rack":
		var ammo: Variant = row.get("ammo")
		if not ammo is Dictionary or not integer(ammo.get("grade"), 0, FasteningTool.GRADES.size()-1) or not ammo.get("rounds") is Array or not ammo.get("reserve") is Array or ammo.rounds.size() > FasteningTool.CAPACITY or ammo.reserve.size() > 10000:
			return "Invalid ammunition: " + id
		if row.has("removal"):
			if row.definition=="equip_rack" or not row.removal is Dictionary: return "Invalid tool settings."
			var mode: Dictionary = row.removal
			if mode.get("behavior") not in ["Timed","Hold","Toggle"] or not mode.get("removing") is bool:
				return "Invalid removal mode."
			for field in ["seconds","remaining"]:
				if typeof(mode.get(field)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(mode[field]) or mode[field]<0 or mode[field]>30:
					return "Invalid removal timer."
			if mode.seconds<1 or mode.remaining>mode.seconds: return "Invalid removal duration."
		if row.definition=="equip_rack" and (ammo.grade!=0 or not ammo.rounds.is_empty() or ammo.reserve.size()>FasteningTool.CAPACITY*FasteningTool.GRADES.size()):
			return "Invalid magazine rack load."
		var counts := {}
		for bolt in ammo.rounds + ammo.reserve:
			if not bolt is Dictionary or not integer(bolt.get("id"), 1, MAX_ID) or not integer(bolt.get("grade"), 0, FasteningTool.GRADES.size()-1) or serials.has(int(bolt.id)):
				return "Duplicate or invalid ammunition serial: " + id
			serials[int(bolt.id)] = true
			if row.definition=="equip_rack":
				counts[int(bolt.grade)] = counts.get(int(bolt.grade),0)+1
				if counts[int(bolt.grade)]>FasteningTool.CAPACITY: return "Magazine capacity exceeded."
	return ""

static func valid_probe(value: Variant, where: Variant, id: String) -> bool:
	if not value is Dictionary or value.get("mode") not in ["idle","flight","approach","surface","nested"]:
		return false
	if not valid_vec(value.get("heading")) or absf(WorldEntities.vector(value.heading).length()-1.0)>.01:
		return false
	if where != "world" and value.mode != "idle": return false
	if value.mode in ["approach","surface","nested"]:
		return value.get("support") is String and value.support!=id and valid_vec(value.get("anchor")) and valid_vec(value.get("normal")) and absf(WorldEntities.vector(value.normal).length()-1.0)<.01 and value.get("nesting",false) is bool
	return true
