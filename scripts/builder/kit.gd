extends RefCounted
## The design id belongs to the document. A separate, deterministic serial
## belongs to each movable article in one running test of that revision.
const Plan = preload("res://scripts/builder/plan.gd")
const Flat = preload("res://scripts/robotics/flat_power.gd")
const DEFAULTS := {"stock":"flat_bar_1250mm", "receiver":"oem_bs_02", "pack":"oem_bp_02",
	"probe":"op01", "gun":"equip_tool"}
static var _articles := {}
static var _variants := {}

static func _register(kind: String, entry: Dictionary) -> void:
	_articles[entry.recipe] = entry
	_variants[kind][entry.recipe] = {"name":entry.title, "size":entry.size, "capacity":entry.get("capacity_wh", 0.)}

static func _init_catalog() -> void:
	if not _articles.is_empty(): return
	for kind in DEFAULTS: _variants[kind] = {DEFAULTS[kind]:{}}
	for entry in ScrapCatalog.entries(): _register("stock",entry)
	for entry in Flat.entries():
		_register("pack" if Flat.is_pack(entry.recipe) else "receiver", entry)
	for entry in ScrapSupply.EquipmentStock.entries():
		if entry.recipe == "equip_tool": _register("gun",entry)
	_register("probe",ObservationProbe.recipe())

static func recipes(kind: String) -> Dictionary:
	_init_catalog()
	return _variants.get(kind,{}).duplicate(true)

static func catalog() -> Dictionary:
	_init_catalog()
	var out := LayoutCatalog.DEFINITIONS.duplicate(true)
	for kind in out:
		var capability := "Furnishing"
		if out[kind].marker: capability = "Planning only"
		elif kind in ["lockers","storage_cabinet"]: capability = "Hinged doors"
		elif kind in LayoutPlaceholder.FASTENABLE_TABLES: capability = "Bolt surface"
		out[kind].capability = capability
	for kind in DEFAULTS:
		var entry: Dictionary = _articles[DEFAULTS[kind]]
		out[kind] = {"name":entry.title, "size":entry.size, "capability":"Loose hardware"}
	out.stock.name = "Loose steel stock"
	out.gun.capability = "Loaded tool"
	out.probe.capability = "Remote pilot"
	out.receiver.capability = "Keyed socket"
	out.pack.capability = "Battery"
	return out

static func recipe(item: Dictionary) -> String:
	return item.get("recipe", DEFAULTS.get(item.kind,""))

static func validate(doc: Dictionary) -> String:
	_init_catalog()
	var occupied := {}
	for item: Dictionary in doc.items:
		if item.kind in LayoutCatalog.DEFINITIONS:
			if minf(item.w,minf(item.h,item.d)) < .1 or maxf(item.w,maxf(item.h,item.d)) > 40.:
				return "%s · Layout dimensions must be 0.10–40 m." % item.id
			if not is_zero_approx(item.get("pitch",0.)) or not is_zero_approx(item.get("roll",0.)):
				return "%s · Place fixed equipment upright." % item.id
		if not DEFAULTS.has(item.kind): continue
		if not item.get("recipe","") is String or not _variants[item.kind].has(recipe(item)):
			return "%s · Unknown %s recipe %s." % [item.id,item.kind,item.get("recipe")]
		var entry: Dictionary = _articles[recipe(item)]
		if not entry.size.is_equal_approx(Vector3(item.w,item.h,item.d)):
			return "%s · Size must match %s at %s m." % [item.id,entry.recipe,entry.size]
		if item.kind != "pack": continue
		if not WorldPersistence.number(item.get("charge",entry.capacity_wh),0.,entry.capacity_wh):
			return "%s · Set charge between 0 and %.0f Wh." % [item.id,entry.capacity_wh]
		if not item.get("mounted","") is String: return "%s · Invalid receiver id." % item.id
		var target: String = item.get("mounted","")
		if target.is_empty(): continue
		var receiver := Plan.get_record(doc,target)
		if receiver.get("kind") != "receiver" or not receiver.get("recipe","") is String:
			return "%s · Unknown receiver %s." % [item.id,target]
		if not RoboticsService.fits(recipe(receiver),entry.recipe):
			return "%s · %s does not match %s on %s." % [item.id,entry.recipe,recipe(receiver),target]
		if occupied.has(target): return "%s · Receiver %s already holds %s." % [item.id,target,occupied[target]]
		occupied[target] = item.id
	return ""

static func _layout(parent: Node3D, item: Dictionary, pose: Transform3D) -> LayoutPlaceholder:
	var node := LayoutPlaceholder.new()
	node.name = "Equipment_" + item.id
	node.set_meta("design_id",item.id)
	parent.add_child(node)
	var record := {"id":item.id,"type":item.kind,"name":item.name,"properties":{},
		"position":pose.origin,"yaw":pose.basis.get_euler().y,"size":Vector3(item.w,item.h,item.d)}
	node.set_meta("layout_record",record)
	node.configure(record)
	return node

## Determine the centre height of the rotated article from its envelope.
## Stock and OP/01 have origin at their centre. The cassette and gun don't.
static func article_pose(doc: Dictionary, item: Dictionary) -> Transform3D:
	var socket_id: String = item.get("mounted","")
	if item.kind == "pack" and socket_id != "":
		var socket := Plan.get_record(doc,socket_id)
		if socket.get("kind") == "receiver":
			return article_pose(doc,socket).translated_local(Flat.SEAT)
	var pose := Plan.pose(doc,item)
	var half := Vector3(item.w,item.h,item.d)*.5
	var centre := Vector3.ZERO
	if item.kind in ["receiver","pack"]: centre.y = half.y
	if item.kind == "gun": centre = FasteningTool.CENTER
	var up := pose.basis.transposed() * Vector3.UP
	pose.origin += Vector3.UP*up.abs().dot(half) - pose.basis*centre
	return pose

static func articles(doc: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for item: Dictionary in doc.items:
		if DEFAULTS.has(item.kind): rows.append(item)
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.id < b.id)
	return rows

static func _socket(world: Node) -> void:
	var bench: WorkshopEquipmentBench = world.equipment_bench
	var equipment: EquipmentController = world.get_node("Otis").equipment
	bench.equipment = equipment
	var socket := bench.attachment(WorkshopEquipmentBench.UNI_HOLSTER,"Right thigh socket",
		2,Vector3(.40,.26,.17),3.6,&"uni_bolt",Vector3.ZERO)
	socket.integrated = true
	socket.set_meta(&"no_fasteners",true)
	equipment.workshop.thigh_socket = socket
	equipment.workshop.bindings[2] = WorkshopEquipmentBench.UNI_HOLSTER
	WorkshopWearable.keep_body(socket,equipment.actor)

static func install(world: Node3D, doc: Dictionary, restoring := false) -> Dictionary:
	var issue := validate(doc)
	if not issue.is_empty(): return {"error":issue}
	var out := {}
	var workspace: LayoutWorkspace = world.get_node("InteractionUI").layout_editor.workspace
	var supply: ScrapSupply = world.scrap_supply
	_socket(world)
	for item: Dictionary in doc.items:
		if not LayoutCatalog.DEFINITIONS.has(item.kind) or LayoutCatalog.DEFINITIONS[item.kind].marker: continue
		var local := workspace.global_transform.affine_inverse() * Plan.pose(doc,item)
		var node := _layout(workspace,item,local)
		workspace.items[item.id] = node
		out[item.id] = node
	var rows := articles(doc)
	if not supply.fits_world_limit(rows.size()): return {"error":"Too many physical articles."}
	for item in rows:
		var pose := article_pose(doc,item)
		var entry: Dictionary = _articles[recipe(item)]
		var part := supply.create_article(entry,supply.next_id,pose)
		part.set_meta("design_id",item.id)
		part.lock_rotation = false
		_finish_stock(part,item)
		if item.kind == "gun":
			world.equipment_bench.register_item(part)
			if world.bolt_tool == null: world.bolt_tool = part
		if item.kind == "pack": part.charge_wh = item.get("charge",entry.capacity_wh)
		world.fastening.sync_body_transform(part)
		out[item.id] = part
	# Restore owns the graph. A new session instead performs normal key,
	# contact and bay clearance checks before switching control to the player.
	if not restoring:
		for item in rows:
			if item.kind == "pack" and item.get("mounted","") != "":
				issue = world.robotics.insert(out[item.mounted],out[item.id])
				if not issue.is_empty(): return {"error":"%s · %s" % [item.id,issue]}
	return out

## Copy the production casing meshes, without putting a functioning vehicle,
## tool, or round allocator in the editor's physics world.
static func _skin(body: Node3D, holder: Node3D) -> void:
	for part in body.get_children():
		if part is Node3D and not part is CollisionShape3D:
			body.remove_child(part)
			holder.add_child(part)
	body.free()

static func preview(parent: Node3D, doc: Dictionary) -> void:
	_init_catalog()
	for item: Dictionary in doc.items:
		if LayoutCatalog.DEFINITIONS.has(item.kind):
			_layout(parent,item,Plan.pose(doc,item))
			continue
		if not DEFAULTS.has(item.kind) or not _variants[item.kind].has(recipe(item)): continue
		var node := Node3D.new()
		node.name = "Preview_" + item.id
		node.set_meta("design_id",item.id)
		node.transform = article_pose(doc,item)
		parent.add_child(node)
		var entry: Dictionary = _articles[recipe(item)]
		match item.kind:
			"pack","receiver":
				var article := VehicleModule.new()
				article.configure(entry)
				_skin(article,node)
			"gun":
				var tool := FasteningTool.new()
				var factory: Node = load("res://scripts/world/facility.gd").new()
				factory.build_uni_visuals(tool,true)
				_skin(tool,node)
				factory.recovery.free()
				factory.free()
			"probe":
				node.add_child(ProbeHousing.new())
			"stock":
				for shape in entry.shapes:
					if shape[1] != null: _stock(node,shape[1],shape[2])
				if entry.has("mesh"): _stock(node,entry.mesh,Transform3D.IDENTITY)
				_finish_stock(node,item)

## The existing rod and hollow tube recipes own the mass, shoulder grip,
## serial, save graph and collision. The turned and hex sections are skins.
static func _finish_stock(holder: Node3D, item: Dictionary) -> void:
	if not item.has("finish"): return
	var half:float = item.w*.5
	var sections := []
	if item.finish=="stud":
		sections = [[.032,.025,half-.013,6,"cast"],[.027,.014,.031-half,6,"galvanized"],
			[.032,.005,.041-half,20,"graphite"]]
		for n in 7: sections.append([.018,.0018,.004+n*.003-half,16,"graphite"])
	else:
		sections = [[.053,item.w*.58,-item.w*.10,24,"teal"],
			[.058,.030,-half+.018,24,"cast"],[.047,.01,half-.006,24,"machined"]]
		for n in [-1.,1.]:
			sections.append([.057,.022,item.w*(n*.285-.1),24,"graphite"])
			sections.append([.058,.012,item.w*(n*.285-.1),24,"yellow"])
	for row in sections:
		var mesh := CylinderMesh.new()
		mesh.top_radius = row[0]
		mesh.bottom_radius = row[0]
		mesh.height = row[1]
		mesh.radial_segments = row[3]
		mesh.rings = 1
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = FacilityPalette.get_surface(row[4])
		part.position.x = row[2]
		part.rotation.z = PI*.5
		holder.add_child(part)

static func _stock(node: Node3D, mesh: Mesh, pose: Transform3D) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = FacilityPalette.get_surface("machined")
	visual.transform = pose
	node.add_child(visual)
