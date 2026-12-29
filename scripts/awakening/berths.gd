extends RefCounted
## Fixed wall equipment for a recovery cylinder. All geometry uses the same
## room-local floor, throat and rib pitch as the structural liner. The stored
## frames are dormant ICF-01 shells, with no controller or live inventory.
const Plan = preload("res://scripts/builder/plan.gd")
const ShellArt = preload("res://scripts/character/wayfarer_geometry.gd")
const Fittings = preload("res://scripts/awakening/cradle_model.gd")
const SIZE := Vector3(1.34,2.36,.68)
# Station counts clockwise from the throat, then tier and stored frame type.
# -1 leaves exposed back contacts and retracted latches for an empty berth.
const RACK := [[0,2,1],[1,2,0],[5,2,-1],[9,2,2],[10,2,0],
				[3,1,0],[4,1,1],[8,1,2],[5,0,2],[6,0,-1],[7,0,0]]
const RETURNS := [1,7,9]
static var _models := {}

static func fits(doc: Dictionary, room: Dictionary) -> bool:
	if room.get("shape")!="cylinder" or room.w<10. or room.h<10.: return false
	var port := Plan.throat(doc,room)
	# The back brackets must fit between the ribs even on a very wide throat.
	var arc := TAU-2.*asin(clampf(port.get("half",0.)*2./room.w,0.,1.))
	return (room.w*.5-SIZE.z)*sin(arc/24.) >= SIZE.x*.5+.10

static func _radial(doc: Dictionary, room: Dictionary, slot: int) -> Basis:
	var port := Plan.throat(doc,room)
	var cut := asin(clampf(port.get("half",0.)*2./room.w,0.,1.))
	var axis:Vector3 = port.get("normal",Vector3.RIGHT)
	var angle := cut+(TAU-2.*cut)*(5.5+6.*slot)/Plan.FACETS
	return Basis.looking_at(axis.rotated(Vector3.UP,-angle),Vector3.UP)

static func layout(doc: Dictionary, room: Dictionary) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	if not fits(doc,room): return result
	for station: Array in RACK:
		var basis := _radial(doc,room,station[0])
		var y := lerpf(1.10,room.h-3.,station[1]*.5)
		result.append(Transform3D(basis,Vector3.UP*y-basis.z*room.w*.5))
	return result

static func _levels(room: Dictionary) -> Array[float]:
	var middle:float = (room.h-1.90)*.5
	return [(middle+1.1+SIZE.y)*.5,(middle+SIZE.y+room.h-3.)*.5,room.h-.327]

static func _return_pose(doc:Dictionary,room:Dictionary,index:int) -> Transform3D:
	var basis := _radial(doc,room,index)
	var y:float = (room.h-1.90)*.5 if index!=7 else room.h-3.
	return Transform3D(basis,Vector3.UP*y-basis.z*room.w*.5)

static func _sign_fits(room:Dictionary,port:Dictionary) -> bool:
	return port.get("half",0.)>=1.37 and room.h-port.link.h-port.link.sill>4.

static func _sign_pose(room:Dictionary,port:Dictionary) -> Transform3D:
	var basis := Basis.looking_at(port.normal,Vector3.UP)
	return Transform3D(basis,Vector3.UP*(room.h-2.09)-basis.z*(room.w*.5-.023))

# Use conservative envelopes for the complete wall kit in Builder. There is
# no second set of world-space positions to align after a move or rotation.
static func reservations(doc:Dictionary,room:Dictionary) -> Array:
	var slots := layout(doc,room)
	if slots.is_empty(): return []
	var levels := _levels(room)
	var boxes := []
	for i in slots.size():
		var pose := slots[i]
		boxes.append([pose,SIZE,"wall cradle"])
		boxes.append([pose.translated_local(Vector3.UP*SIZE.y),
			Vector3(.52,levels[RACK[i][1]]-pose.origin.y-SIZE.y,.26),"power feed"])
	for index:int in RETURNS:
		boxes.append([_return_pose(doc,room,index),Vector3(1.56,2.36,.32),"air return"])
	var edge := Plan.outline(doc,room)
	var port := Plan.throat(doc,room)
	if _sign_fits(room,port):
		boxes.append([_sign_pose(room,port).translated_local(Vector3(0,-.485,-.023)),Vector3(2.70,.97,.059),"store sign"])
	var first := 0 if port.is_empty() else 1
	for i in Plan.FACETS:
		var a:Vector2 = edge[first+i]
		var b:Vector2 = edge[(first+i+1)%edge.size()]
		var at:Vector2 = (a+b)*.5
		var out := Vector3(at.x,0.,at.y)
		var basis := Basis.looking_at(out.normalized(),Vector3.UP)
		for y in levels:
			boxes.append([Transform3D(basis,out+Vector3.UP*(y-.12)),Vector3(a.distance_to(b),.26,.16),"cable tray"])
	return boxes

static func _part(parent: Node3D, kind: StringName, side:=0.) -> Node3D:
	var module := WayfarerRig.MODULES[kind].instantiate_module() as ShellArt
	module.side = side
	parent.add_child(module)
	module.build_geometry()
	return module

static func _occupant(frame_type:int) -> Node3D:
	var model := Node3D.new()
	var core := _part(model,&"core")
	core.position = Vector3(0,1.14,.365)
	core.rotation.y = PI
	var head := _part(core.get_node("HeadMount"),&"head")
	head.rotation = Vector3(-.26-.09*frame_type,.18*(frame_type-1),0)
	# No cyan optic while the unit is cold.
	head.get_node("Optic").material_override = FacilityPalette.get_surface("rubber")
	for side in [-1.,1.]:
		var label := "Left" if side<0 else "Right"
		var arm := _part(core.get_node(label+"ShoulderMount"),&"upper_arm",side)
		arm.rotation.z = side*.088
		var forearm := _part(arm.get_node("ElbowConnection"),
			&"forearm_service" if frame_type==1 and side<0 else &"forearm",side)
		forearm.rotation.x = .1+frame_type*.10
		_part(forearm.get_node("WristConnection"),&"hand",side).basis = WayfarerRig.resting_wrist(side)
		var thigh := _part(core.get_node(label+"HipMount"),&"thigh",side)
		var shin := _part(thigh.get_node("KneeConnection"),&"shin",side)
		_part(shin.get_node("AnkleConnection"),&"foot",side)
	return model

## Folded jambs, rolled fascia and machined pins share the Wayfarer plate tool.
static func _cover(shell: ShellArt, size: Vector3, pos: Vector3, key: String, edge:=.021) -> void:
	var plate := shell.plate(size,edge,pos,"graphite")
	plate.material_override = FacilityPalette.get_formed_surface(key)

static func _carrier(occupied:bool) -> Node3D:
	var shell := ShellArt.new()
	shell.build_geometry()
	_cover(shell,Vector3(1.25,2.32,.12),Vector3(0,1.18,.068),"teal",.08)
	_cover(shell,Vector3(.95,2.02,.034),Vector3(0,1.14,.134),"rubber",.094)
	# A backplane with a blind-mate connector at the equipment socket.
	_cover(shell,Vector3(.28,1.70,.046),Vector3(0,1.15,.158),"graphite")
	_cover(shell,Vector3(.16,.20,.076),Vector3(0,1.49,.208),"cast")
	for x in [-.037,.037]:
		Fittings.roller(shell,.020,.023,Vector3(x,1.49,.246),"yellow").rotation.x = PI/2
	for side in [-1.,1.]:
		_cover(shell,Vector3(.133,2.14,.326),Vector3(side*.56,1.16,.247),"service_green",.046)
		_cover(shell,Vector3(.045,2.06,.318),Vector3(side*.493,1.16,.305),"slate",.018)
		_cover(shell,Vector3(.084,1.90,.054),Vector3(side*.565,1.16,.414),"cream",.031)
		for y in [.185,1.675,2.10]:
			_cover(shell,Vector3(.208,.106,.41),Vector3(side*.56,y,.285),"graphite")
			var nut := Fittings.roller(shell,.026,.016,Vector3(side*.553,y,.495),"galvanized")
			nut.rotation.x = PI/2
			nut.mesh.radial_segments = 6
		# Sliding yokes locate the upper arms. Pins retract into the empty rack.
		Fittings.roller(shell,.021,1.78,Vector3(side*.372,1.16,.179),"machined")
		for y in [.55,1.67]:
			_cover(shell,Vector3(.126,.139,.244),Vector3(side*.374,y,.294),"cast")
			var pin := (.258 if y>1. else .16) if occupied else .403
			var span:float = .456-pin
			_cover(shell,Vector3(span,.073,.146),Vector3(side*(.456-span*.5),y,.43),"yellow")
			_cover(shell,Vector3(.096,.05,.12),Vector3(side*pin,y,.485),"rubber")
		# Short raceway with a feed and return, flared out from the core.
		shell.link(Vector3(side*.094,1.4,.21),Vector3(side*.331,1.62,.199),.017,"seal")
		shell.link(Vector3(side*.12,.72,.186),Vector3(side*.33,.588,.189),.012,"steel")
		_cover(shell,Vector3(.023,.54,.022),Vector3(side*.472,1.24,.467),"cool_lamp",.006)
		_cover(shell,Vector3(.18,.07,.208),Vector3(side*.13,.211,.458),"cast",.018)
		_cover(shell,Vector3(.135,.046,.026),Vector3(side*.13,.263,.545),"rubber",.009)
	# Heel shelf, kick guard, ventilation and overhanging task light.
	_cover(shell,Vector3(1.30,.175,.63),Vector3(0,.099,.341),"graphite",.055)
	_cover(shell,Vector3(.68,.032,.405),Vector3(0,.184,.392),"rubber",.014)
	for n in range(-6,7):
		Fittings.box(shell,Vector3(.035,.079,.008),Vector3(.066*n,.099,.657),"rubber")
	_cover(shell,Vector3(1.32,.211,.64),Vector3(0,2.245,.342),"service_green",.055)
	_cover(shell,Vector3(1.12,.149,.038),Vector3(0,2.244,.654),"graphite")
	_cover(shell,Vector3(.7,.026,.082),Vector3(0,2.132,.585),"cool_lamp",.012)
	_cover(shell,Vector3(.097,.037,.018),Vector3(.441,2.243,.67),"sky_lens" if occupied else "warm_lamp",.006)
	return shell

# Batch each immutable assembly by finish once, including the original
# module transforms. A live character would add hundreds of draw calls.
static func _collect(source:Node3D, parent:Transform3D, surfaces:Dictionary) -> void:
	var pose := parent*source.transform
	if source is MeshInstance3D and source.mesh:
		var mat:Material = source.get_active_material(0)
		if not surfaces.has(mat):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tool.set_material(mat)
			surfaces[mat] = tool
		surfaces[mat].append_from(source.mesh,0,pose)
	for child in source.get_children():
		if child is Node3D and child.visible: _collect(child,pose,surfaces)

static func _batch(source:Node3D) -> ArrayMesh:
	var surfaces := {}
	_collect(source,Transform3D.IDENTITY,surfaces)
	var mesh := ArrayMesh.new()
	for tool: SurfaceTool in surfaces.values(): tool.commit(mesh)
	source.free()
	return mesh

static func _show(parent:Node3D, title:String, model:ArrayMesh) -> void:
	var visual := MeshInstance3D.new()
	visual.name = title
	visual.mesh = model
	visual.set_meta(&"design_id",parent.get_meta(&"design_id"))
	parent.add_child(visual)

static func _guard(parent:StaticBody3D, size:Vector3, pos:Vector3) -> void:
	var guard := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	guard.shape = shape
	guard.position = pos
	parent.add_child(guard)

static func _body(parent:Node3D, title:String, pose:Transform3D) -> StaticBody3D:
	var stand := StaticBody3D.new()
	stand.transform = pose
	stand.name = title
	stand.set_meta(&"no_fasteners",true)
	stand.set_meta(PhysicalContactSound.MATERIAL,&"steel")
	stand.set_meta(&"design_id",parent.get_meta(&"design_id"))
	parent.add_child(stand)
	return stand

static func _feed(height:float) -> Node3D:
	var feed := ShellArt.new()
	feed.build_geometry()
	_cover(feed,Vector3(.48,height,.086),Vector3(0,height*.5,.081),"graphite")
	for x in [-.155,-.065,.065,.155]:
		Fittings.roller(feed,.028,height,Vector3(x,height*.5,.152),"stainless" if x>0 else "rubber")
		Fittings.roller(feed,.043,.11,Vector3(x,.023,.152),"cast")
	for i in ceili(height/.48):
		_cover(feed,Vector3(.46,.055,.123),Vector3(0,height-.094-i*.48,.149),"slate",.014)
	return feed

static func _rack(parent: Node3D, index:int, pose: Transform3D, level:float, feeds:Dictionary) -> void:
	var flavor:int = RACK[index][2]
	var occupied := flavor>=0
	var body := _body(parent,"Berth%02d" % (index+1),pose)
	var key := "Yoke" if occupied else "Empty"
	if not _models.has(key): _models[key] = _batch(_carrier(occupied))
	_show(body,"Carrier",_models[key])
	var rise := level-pose.origin.y-SIZE.y
	var tier:int = RACK[index][1]
	if not feeds.has(tier): feeds[tier] = _batch(_feed(rise))
	_show(body,"Umbilical",feeds[tier])
	body.get_node("Umbilical").position.y = SIZE.y
	_guard(body,Vector3(.48,rise,.21),Vector3(0,SIZE.y+rise*.5,.105))
	_guard(body,Vector3(1.25,2.32,.16),Vector3(0,1.18,.08))
	for side in [-1.,1.]:
		_guard(body,Vector3(.24,2.06,.37),Vector3(side*.52,1.16,.32))
	for y in [.10,2.25]: _guard(body,Vector3(1.32,.20,.64),Vector3(0,y,.343))
	if occupied:
		if not _models.has(flavor): _models[flavor] = _batch(_occupant(flavor))
		_show(body,"DormantICF",_models[flavor])
		_guard(body,Vector3(.64,1.58,.366),Vector3(0,1.,.362))
		_guard(body,Vector3(.30,.23,.268),Vector3(0,1.896,.364))
	else:
		Fittings.stamp(body,"VACANT",Vector3(0,.963,.19),.075)
	Fittings.stamp(body,"ICF   /   %02d" % (index+1),Vector3(-.056,2.245,.681),.101)
	# A few short cones light only their own recesses. Remaining slots are
	# asleep in the spill from the installed lamps and their status strips.
	if index in [0,4,5,8]:
		var lamp := SpotLight3D.new()
		lamp.position = Vector3(0,2.096,.631)
		lamp.rotation.x = -1.27
		lamp.spot_range = 2.45
		lamp.spot_angle = 54.
		lamp.spot_attenuation = 1.12
		lamp.light_color = Color("bee7df") if index!=5 else Color("ffe0a6")
		lamp.light_energy = .76
		body.add_child(lamp)

# Bent cable trays follow the exact facets of the liner. Build each edge at
# its own radius so the segments meet without coincident caps or face overlap.
static func _run(parts:Dictionary, key:String, a:Vector3, b:Vector3, c:Vector3, d:Vector3) -> void:
	if not parts.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(FacilityPalette.get_surface(key) if key=="cool_lamp" else FacilityPalette.architecture(key))
		parts[key] = tool
	var normal := (c-a).cross(b-a).normalized()
	for at:Vector3 in [a,b,c,c,d,a]:
		parts[key].set_normal(normal)
		parts[key].add_vertex(at)

static func _trays(parent:Node3D, doc:Dictionary, room:Dictionary) -> void:
	var levels := _levels(room)
	var port := Plan.throat(doc,room)
	var cut := asin(clampf(port.get("half",0.)*2./room.w,0.,1.))
	var axis:Vector3 = port.get("normal",Vector3.RIGHT)
	var radius:float = room.w*.5
	var parts := {}
	for i in Plan.FACETS:
		var step := (TAU-2.*cut)/Plan.FACETS
		var a := axis.rotated(Vector3.UP,-cut-step*i)
		var b := axis.rotated(Vector3.UP,-cut-step*(i+1))
		for level:float in levels:
			var pos := Vector3.UP*level
			var section := [[-.120,.016,"graphite"],[-.120,.153,"teal"],[-.079,.153,"graphite"],
				[-.079,.129,"graphite"],[-.007,.129,"slate"],[-.007,.157,"ivory"],
				[.024,.157,"slate"],[.024,.129,"graphite"],[.091,.129,"machined"],
				[.091,.158,"cast"],[.139,.158,"graphite"],[.139,.016,"graphite"]]
			for n in range(section.size()-1):
				var m := section[n] as Array
				var f := section[n+1] as Array
				var lo:Vector3 = pos+Vector3.UP*m[0]
				var hi:Vector3 = pos+Vector3.UP*f[0]
				var r0:float = radius-m[1]
				var r1:float = radius-f[1]
				var finish:String = "cool_lamp" if n==5 and i%6 in [1,2] else m[2]
				_run(parts,finish,a*r0+lo,a*r1+hi,b*r1+hi,b*r0+lo)
		# A broken floor line bounds the clear area below the lower bank.
		if i>=33 and i<51 and i%3!=2:
			var lift := Vector3.UP*.004
			_run(parts,"floor_yellow",a*(radius-1.15)+lift,b*(radius-1.15)+lift,
				b*(radius-1.21)+lift,a*(radius-1.21)+lift)
	var model := ArrayMesh.new()
	for tool:SurfaceTool in parts.values(): tool.commit(model)
	var body := _body(parent,"WallServices",Transform3D.IDENTITY)
	_show(body,"CableTrays",model)
	# Retain a flush floor under the paint.
	var collision := PackedVector3Array()
	for n in model.get_surface_count():
		if model.surface_get_material(n)==FacilityPalette.architecture("floor_yellow"): continue
		collision.append_array(model.surface_get_arrays(n)[Mesh.ARRAY_VERTEX])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(collision)
	var guard := CollisionShape3D.new()
	guard.shape = shape
	body.add_child(guard)

static func _manifold() -> Node3D:
	var unit := ShellArt.new()
	unit.build_geometry()
	_cover(unit,Vector3(1.28,2.25,.118),Vector3(0,1.16,.104),"slate",.08)
	_cover(unit,Vector3(1.16,1.72,.067),Vector3(0,1.19,.184),"graphite",.045)
	for i in 14:
		var blade := Fittings.box(unit,Vector3(.94,.022,.133),Vector3(0,.465+.112*i,.244),"cast")
		blade.rotation.x = .59
	for side in [-1.,1.]:
		Fittings.roller(unit,.042,2.36,Vector3(side*.702,1.18,.19),"stainless")
		for y in [.16,1.16,2.20]:
			_cover(unit,Vector3(.243,.078,.254),Vector3(side*.669,y,.142),"service_green")
	_cover(unit,Vector3(.75,.096,.059),Vector3(0,2.17,.17),"teal")
	return unit

static func build(parent:Node3D,doc:Dictionary,room:Dictionary) -> void:
	var places := layout(doc,room)
	if places.is_empty(): return
	var levels := _levels(room)
	var feeds := {}
	for i in places.size(): _rack(parent,i,places[i],levels[RACK[i][1]],feeds)
	_trays(parent,doc,room)
	# Service-air returns punctuate long stretches of uncovered liner.
	if not _models.has("return_box"): _models.return_box = _batch(_manifold())
	for index:int in RETURNS:
		var unit := _body(parent,"AirReturn%02d" % index,_return_pose(doc,room,index))
		_show(unit,"Louvers",_models.return_box)
		_guard(unit,Vector3(1.56,2.36,.312),Vector3(0,1.18,.156))
		Fittings.stamp(unit,"RETURN    /    %02d" % index,Vector3(0,2.17,.204),.053)
	var opening := Plan.throat(doc,room)
	if _sign_fits(room,opening):
		var plate := _body(parent,"StoreMark",_sign_pose(room,opening))
		Fittings.box(plate,Vector3(2.70,.97,.048),Vector3.ZERO,"teal")
		Fittings.box(plate,Vector3(2.70,.062,.055),Vector3(0,-.429,0),"cream")
		Fittings.stamp(plate,"ICF",Vector3(0,.119,.032),.51)
		Fittings.stamp(plate,"F R A M E     S T O R E",Vector3(0,-.244,.032),.129)
		_guard(plate,Vector3(2.7,.97,.048),Vector3.ZERO)
