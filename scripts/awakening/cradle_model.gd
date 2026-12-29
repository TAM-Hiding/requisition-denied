extends RefCounted
## The low press and its removable drive cartridges. Physical casings enclose
## the racks and return drawer. The floor plate itself is flush and walkable.
const Plan = preload("res://scripts/builder/plan.gd")

static func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, finish: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = FacilityPalette.get_formed_surface(finish)
	part.position = at
	parent.add_child(part)
	return part

static func box(parent: Node3D, size: Vector3, at: Vector3, finish: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent,mesh,at,finish)

static func roller(parent: Node3D, r: float, h: float, at: Vector3, finish: String) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r
	mesh.bottom_radius = r
	mesh.height = h
	mesh.radial_segments = 16
	mesh.rings = 1
	return _mesh(parent,mesh,at,finish)

static func stamp(parent: Node3D, title: String, at: Vector3, height: float) -> Label3D:
	var tag := Label3D.new()
	tag.text = title
	tag.font_size = 40
	tag.pixel_size = height/40.
	tag.modulate = Color("#e4e8cd")
	tag.outline_size = 0
	tag.position = at
	parent.add_child(tag)
	return tag

static func base(world: Node3D, item: Dictionary) -> StaticBody3D:
	var stand := StaticBody3D.new()
	stand.name = "Service_"+item.id
	stand.set_meta("no_fasteners",true)
	stand.set_meta("design_id",item.id)
	stand.transform = Plan.pose(world.builder_doc,item)
	var shape := BoxShape3D.new()
	shape.size = Vector3(item.w,item.h,item.d)
	var guard := CollisionShape3D.new()
	guard.shape = shape
	guard.position.y = item.h*.5
	stand.add_child(guard)
	world.add_child(stand)
	world.builder_items[item.id] = stand
	return stand

static func rack(world: Node3D, item: Dictionary, title: String) -> StaticBody3D:
	var stand := base(world,item)
	box(stand,Vector3(.34,.82,.25),Vector3(0,.435,-.085),"service_green")
	box(stand,Vector3(.29,.58,.025),Vector3(0,.47,.05),"graphite")
	for side in [-1.,1.]:
		box(stand,Vector3(.026,.80,.41),Vector3(side*.165,.44,0),"ivory")
		box(stand,Vector3(.025,.07,.36),Vector3(side*.15,.035,0),"rubber")
	for at in [.14,.855]:
		box(stand,Vector3(.36,.05,.42),Vector3(0,at,0),"slate")
	box(stand,Vector3(.295,.635,.006),Vector3(0,.50,.203),"glass")
	box(stand,Vector3(.30,.06,.022),Vector3(0,.746,.195),"graphite")
	stamp(stand,title,Vector3(0,.746,.208),.03)
	box(stand,Vector3(.25,.014,.012),Vector3(0,.809,.19),"sky_lens")
	return stand

static func cradle(world: Node3D, item: Dictionary) -> StaticBody3D:
	var stand := base(world,item)
	# Inset cabinet, folded jambs, guarded return drawer and two ram guides.
	box(stand,Vector3(1.54,.77,.45),Vector3(0,.431,-.143),"service_green")
	box(stand,Vector3(1.48,.50,.021),Vector3(0,.36,.092),"graphite")
	for side in [-1.,1.]:
		box(stand,Vector3(.074,.803,.74),Vector3(side*.76,.431,0),"cream")
		box(stand,Vector3(.092,.06,.68),Vector3(side*.745,.03,0),"rubber")
		roller(stand,.041,.51,Vector3(side*.667,.36,.232),"machined")
		for at in [.13,.58]:
			roller(stand,.062,.075,Vector3(side*.667,at,.232),"cast")
		box(stand,Vector3(.12,.032,.57),Vector3(side*.64,.831,0),"yellow")
		box(stand,Vector3(.08,.011,1.5),Vector3(side*.78,.006,1.13),"floor_yellow")
		for i in 5:
			box(stand,Vector3(.16,.003,.05),Vector3(side*.69,.013,.53+i*.29),"floor_yellow").rotation.y = side*.48
	for y in [.089,.606,.794]:
		box(stand,Vector3(1.45,.04,.74),Vector3(0,y,0),"slate")
	box(stand,Vector3(1.22,.446,.008),Vector3(0,.354,.354),"glass")
	box(stand,Vector3(1.45,.14,.50),Vector3(0,.70,.116),"graphite")
	stamp(stand,"ICF   /   PERSONAL SERVICE",Vector3(0,.699,.369),.064)
	stamp(stand,"RETURN   /   01",Vector3(0,.557,.362),.032)
	box(stand,Vector3(1.45,.012,.012),Vector3(0,.787,.372),"cool_lamp")
	box(stand,Vector3(1.45,.012,.012),Vector3(0,.09,.374),"warm_lamp")
	# Pressure plate feeds the same command bus with either feet or torso.
	box(stand,Vector3(1.48,.006,1.50),Vector3(0,.003,1.13),"graphite")
	for n in 18:
		box(stand,Vector3(1.36,.004,.023),Vector3(0,.008,.44+n*.08),"rubber")
	box(stand,Vector3(1.49,.012,.05),Vector3(0,.006,1.865),"yellow")
	var floor_tag := stamp(stand,"DOCK",Vector3(0,.014,1.48),.19)
	floor_tag.rotation.x = -PI/2.
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("#c0e9df")
	lamp.position = Vector3(0,1.18,.57)
	lamp.light_energy = 1.12
	lamp.omni_range = 3.4
	stand.add_child(lamp)
	return stand

static func carriage(stand: Node3D) -> Node3D:
	var shuttle := Node3D.new()
	stand.add_child(shuttle)
	box(shuttle,Vector3(.195,.061,.183),Vector3.ZERO,"cast")
	for x in [-.085,.085]:
		box(shuttle,Vector3(.03,.085,.16),Vector3(x,-.062,.024),"yellow")
		roller(shuttle,.012,.068,Vector3(x,.043,0),"machined")
	return shuttle

static func cartridge(kind: String, condition: String) -> Node3D:
	var unit := Node3D.new()
	var heavy:=kind.begins_with("lift_")
	var accent := "yellow" if heavy or kind=="grip" else "ivory"
	var jacket := "service_green" if kind.ends_with("leg") else "slate"
	var size := .21 if heavy else .19 if kind.ends_with("leg") else .16 if kind!="ankle" else .092
	roller(unit,.058,size,Vector3.ZERO,jacket)
	if heavy:
		for x in [-.06,.06]:
			box(unit,Vector3(.018,.156,.041),Vector3(x,0,0),"yellow")
	for side in [-1.,1.]:
		roller(unit,.062,.014,Vector3.UP*(size*.5-.008)*side,"aluminum")
		roller(unit,.04,.021,Vector3.UP*(size*.5+.011)*side,"cast")
		roller(unit,.018,.018,Vector3.UP*(size*.5+.03)*side,"machined")
	for n in 5:
		roller(unit,.061,.005,Vector3.UP*(n-2)*.009,"graphite")
	roller(unit,.063,.015,Vector3.UP*.028,accent)
	box(unit,Vector3(.05,.034,.021),Vector3(0,0,.057),"graphite")
	box(unit,Vector3(.036,.014,.004),Vector3(0,0,.069),"red" if condition=="offline" else "yellow" if condition=="rough" else "sky_lens")
	return unit

static func fit(limb: Node3D, slot: String, serial: String, condition: String, fresh: bool) -> void:
	limb.set_meta("drive_serial",serial)
	limb.set_meta("drive_condition",condition)
	var band := limb.get_node_or_null("ServiceFerrule") as Node3D
	if not band:
		band = Node3D.new()
		band.name = "ServiceFerrule"
		limb.add_child(band)
		var collar := roller(band,.047 if slot=="ankle" else .056,.028,Vector3.ZERO,"machined")
		collar.name = "Collar"
		if slot=="ankle":
			band.rotation.z = PI/2.
			band.position = Vector3(-.043,0,0)
		else:
			band.position.y = -.102
			# The underside tab seats against the service housing.
			box(band,Vector3(.032,.042,.022),Vector3(0,0,-.049),"machined")
	band.visible = fresh or condition!="online"
	var tint := "yellow" if condition=="rough" else "red" if condition=="offline" else "teal"
	band.get_node("Collar").material_override = FacilityPalette.get_formed_surface(tint)

static func ram(stand: Node3D) -> Node3D:
	# Two telescoping stages and a clamp head. Mount Y is the piston axis.
	var tool := Node3D.new()
	stand.add_child(tool)
	roller(tool,.036,1.,Vector3.ZERO,"service_green").name = "Barrel"
	roller(tool,.023,1.,Vector3.ZERO,"machined").name = "Rod"
	roller(tool,.029,.052,Vector3.ZERO,"slate").name = "Seal"
	var jaws := Node3D.new()
	jaws.name = "Clamp"
	tool.add_child(jaws)
	box(jaws,Vector3(.154,.034,.079),Vector3(0,-.066,0),"cast")
	for side in [-1.,1.]:
		box(jaws,Vector3(.021,.113,.048),Vector3(side*.071,-.016,0),"yellow")
		box(jaws,Vector3(.008,.047,.041),Vector3(side*.058,.013,0),"rubber")
	tool.hide()
	return tool

static func reach(tool: Node3D, base_point: Vector3, goal: Vector3, up: Vector3) -> void:
	var span := goal-base_point
	tool.visible = span.length()>.11
	if not tool.visible: return
	var axis := span.normalized()
	var cross := axis.cross(up).normalized()
	if cross.is_zero_approx(): cross=axis.cross(Vector3.RIGHT).normalized()
	tool.global_transform = Transform3D(Basis(cross,axis,cross.cross(axis)),base_point)
	var travel := span.length()-.064
	tool.get_node("Barrel").scale.y = travel*.55
	tool.get_node("Barrel").position.y = travel*.275
	tool.get_node("Rod").scale.y = travel*.45
	tool.get_node("Rod").position.y = travel*.775
	tool.get_node("Seal").position.y = travel*.55
	tool.get_node("Clamp").position.y = span.length()

static func lift_kit(limb:Node3D, active:bool) -> void:
	var housing:=limb.get_node_or_null("ReductionGear") as Node3D
	if not housing and active:
		housing=Node3D.new()
		housing.name="ReductionGear"
		limb.add_child(housing)
		roller(housing,.076,.165,Vector3(0,-.237,0),"graphite")
		for at in [-.311,-.17]:
			roller(housing,.081,.025,Vector3(0,at,0),"yellow")
		for x in [-.075,.075]:
			roller(housing,.015,.206,Vector3(x,-.238,0),"machined")
			box(housing,Vector3(.034,.082,.045),Vector3(x,-.228,0),"service_green")
	if housing: housing.visible=active
