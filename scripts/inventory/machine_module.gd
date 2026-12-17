extends PhysicalContainer
## Fabrication stock. Each container owns its normal InventoryContainer.
## Magazine serials use the same InstalledFastener registry as the Uni-Bolt.
const DOCK_POSE := Transform3D(Basis.IDENTITY, Vector3(0,.121,0))
const RAIL := preload("res://scripts/inventory/equipment_rail.gd")
var rounds: Array[InstalledFastener] = []
var system: FasteningSystem
var _dock_preview: Node3D

static func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for spec in [
		["equip_rail","ER-6 · Equipment rail",Vector3(.180,.018,.750),4.8,"Six cells along the stripe. Carry a pouch or holster, then E on rail to fit. E with empty hands to remove."],
		["equip_dock","UD-1 · Uni-Bolt dock",Vector3(.180,.020,.445),2.25,"One Uni-Bolt, 3 kg. Bolt the flat base in reach of a jaw. Arrow points toward muzzle."],
		["equip_bin","SB-4 · Secure bin",Vector3(.180,.100,.240),1.9,"4 kg max. Inside 164 × 84 × 224 mm. Access from the lid. E to search."],
		["equip_rack","MR-3 · Magazine rack",Vector3(.180,.050,.230),2.4,"20 rounds per grade. Fit with the striped face toward the arm. B to reload."],
		["equip_tool","Uni-Bolt II™",Vector3(.155,.236,.39),3.0,"Loaded installation tool. Secure in a UD-1 dock or pick up by its handle."]]:
		var shape := BoxShape3D.new()
		shape.size = spec[2]
		var offset := Vector3(0,.008,-.015) if spec[0]=="equip_tool" else Vector3.ZERO
		result.append({"recipe":spec[0],"title":spec[1],"size":shape.size,"mass":spec[3],"description":spec[4],
			"icon":"EQ","category":"Equipment","industrial":true,"shapes":[[shape,null,Transform3D(Basis.IDENTITY,offset)]]})
	return result

static func decorate(part: InteractableObject,entry: Dictionary) -> void:
	var size: Vector3 = entry.size
	part.set_meta(&"machine_module",entry.recipe)
	var shell := Node3D.new()
	shell.name = "Enclosure"
	part.add_child(shell)
	var graphite := FacilityPalette.get_surface("graphite")
	var steel := FacilityPalette.get_surface("machined")
	var yellow := FacilityPalette.get_surface("yellow")
	_block(shell,size-Vector3.UP*.004,Vector3.DOWN*.002,graphite)
	_block(shell,Vector3(size.x-.008,.004,size.z-.008),Vector3.UP*(size.y*.5-.002),steel)
	var count := 6 if entry.recipe=="equip_rail" else (3 if entry.recipe=="equip_rack" else 1)
	for i in count:
		var station := size.z*(.5-(i+.5)/count)
		_block(shell,Vector3(.134,.001,.013),Vector3(0,size.y*.5,station),yellow)
		if count>1:
			_block(shell,Vector3(.124,.001,.007),Vector3(0,size.y*.5,station-.014),graphite)
	if entry.recipe=="equip_dock":
		preload("res://scripts/character/equipment_trim.gd").new().dock(shell)
		# The chevron marks barrel direction before the first tool is fitted.
		for side in [-1.,1.]:
			var mark := _block(shell,Vector3(.012,.001,.072),Vector3(side*.022,.01,-.135),yellow)
			mark.rotation.y = side*.65
		for side in [-1.,1.]:
			_block(shell,Vector3(.008,.001,.15),Vector3(side*.078,.01,.085),graphite)
	elif entry.recipe=="equip_bin":
		_block(shell,Vector3(.064,.019,.002),Vector3(0,.027,.12),yellow)
		for side in [-1.,1.]:
			_block(shell,Vector3(.038,.016,.002),Vector3(side*.05,.028,-.12),steel)
	for x in [-.075,.075]:
		for z in [-1.,1.]:
			_block(shell,Vector3(.012,.001,.012),Vector3(x,size.y*.5,z*(size.z*.5-.021)),graphite)

static func _block(parent: Node3D,size: Vector3,at: Vector3,material: Material) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	visual.material_override = material
	visual.position = at
	parent.add_child(visual)
	return visual

func _ready() -> void:
	var recipe: String = get_meta(&"machine_module")
	match recipe:
		"equip_dock":
			capacity = Vector3(.18,.25,.42)
			load_rating = 3.
		"equip_rack":
			capacity = Vector3(.16,.034,.21)
			load_rating = 0.
			for grade in FasteningTool.GRADES:
				for i in FasteningTool.CAPACITY: rounds.append(system.create_round(grade))
		"equip_bin":
			capacity = Vector3(.164,.084,.224)
			load_rating = 4.
	super()
	markings = definition.display_name
	storage.packing_validator = _accept

func _accept(record: InventoryItem) -> String:
	if get_meta(&"machine_module")=="equip_dock" and not record.body is FasteningTool:
		return "Dock accepts one Uni-Bolt."
	if get_meta(&"machine_module")=="equip_rack": return "Only indexed fasteners fit the rack."
	return refuse_nested(record)

func query_actions() -> Array[StringName]:
	var result := super()
	if get_meta(&"machine_module")=="equip_rack": result.erase(&"open_search")
	return result

func update_load() -> void:
	if get_meta(&"machine_module")!="equip_dock":
		super()
		return
	var kg := storage.mass_kg()
	var offset := DOCK_POSE.origin*kg/(definition.mass_kg+kg)
	definition.properties[&"center_of_mass_local"] = offset
	super()
	if not fastened:
		center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass = offset
	if is_instance_valid(_dock_preview):
		_dock_preview.free()
	if storage.items().is_empty(): return
	# Use visuals only. The stored body remains disabled under Contents.
	_dock_preview = Node3D.new()
	add_child(_dock_preview)
	_dock_preview.transform = DOCK_POSE
	for child in storage.items()[0].get_children():
		if child is Node3D and not child is CollisionShape3D and not child is CollisionObject3D:
			_dock_preview.add_child(child.duplicate(0))

func withdraw(tool: FasteningTool) -> int:
	if tool.system != system or not fastened or assembly_root().has_meta(CraneRigging.ATTACHED_META): return 0
	var before := tool.rounds.size()
	for bolt in rounds.duplicate():
		if tool.rounds.size()>=FasteningTool.CAPACITY: break
		if bolt.grade==FasteningTool.GRADES[tool.grade_index] and system.valid_round(bolt):
			rounds.erase(bolt)
			tool.rounds.append(bolt)
	return tool.rounds.size()-before
