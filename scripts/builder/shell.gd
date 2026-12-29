extends RefCounted
## One geometric source for design preview and play. Positions are local
## to each stable room, link or fixture. No physics owner spans two rooms.
const Plan = preload("res://scripts/builder/plan.gd")
const Slide = preload("res://scripts/builder/slide.gd")
const MIN := .0005

static func _owner(parent:Node3D, id:String, t:Transform3D, node:Node3D=null) -> Node3D:
	if node==null: node = Node3D.new()
	node.name = "Feature_"+id
	node.set_meta(&"design_id",id)
	node.transform = t
	parent.add_child(node,true)
	return node

static func _solid(parent:Node3D, title:String, t:Transform3D, shape:Shape3D, leaf:=false) -> StaticBody3D:
	var body:StaticBody3D = AnimatableBody3D.new() if leaf else StaticBody3D.new()
	if leaf:
		body.sync_to_physics = false
		body.set_meta(&"no_fasteners",true)
	body.name = title
	body.transform = t
	body.set_meta(&"design_id",parent.get_meta(&"design_id"))
	body.set_meta(PhysicalContactSound.MATERIAL,&"steel")
	parent.add_child(body,true)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.name = "Envelope"
	body.add_child(collider)
	return body

static func _panel(parent:Node3D, title:String, size:Vector3, at:Vector3, finish:String, basis:=Basis.IDENTITY) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var surface := MeshInstance3D.new()
	surface.name = title
	surface.mesh = box
	surface.set_meta(&"design_id",parent.get_meta(&"design_id"))
	surface.transform = Transform3D(basis,at)
	if finish in ["concrete_light","concrete_sealed","concrete","teal","slate","graphite","olive","cast"]:
		surface.material_override = FacilityPalette.architecture(finish,finish.begins_with("concrete"))
	else:
		surface.material_override = FacilityPalette.get_surface(finish)
	parent.add_child(surface,true)
	return surface

static func _box(parent:Node3D, title:String, size:Vector3, at:Vector3, finish:String, basis:=Basis.IDENTITY) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var body := _solid(parent,title,Transform3D(basis,at),shape)
	_panel(body,"Panel",size,Vector3.ZERO,finish)
	if finish.begins_with("concrete"): body.set_meta(PhysicalContactSound.MATERIAL,&"concrete")
	return body

static func _sign(parent:Node3D, at:Vector3, text:String, yaw:float, scale_m:float) -> void:
	var label := Label3D.new()
	label.name = "Identifier"
	label.set_meta(&"design_id",parent.get_meta(&"design_id"))
	label.text = text.left(38)
	label.outline_size = 0
	label.font_size = 40
	label.pixel_size = scale_m
	label.position = at
	label.rotation.y = yaw
	label.modulate = Color("e1e2cc")
	label.double_sided = false
	parent.add_child(label,true)

## Subdivide visible rectangles and collision together. One side of each
## shared bay gives up its overlap even when no opening exists. If the
## adjoining room is shorter or offset, the rest of the wall remains.
static func _cut(pieces:Array, hole:Rect2, joint_depth:=0.0) -> Array:
	var out := []
	for p:Dictionary in pieces:
		var r:Rect2 = p.rect
		if not r.intersects(hole):
			out.append(p)
			continue
		var hit := r.intersection(hole)
		var strips := [
			Rect2(r.position.x,r.position.y,hit.position.x-r.position.x,r.size.y),
			Rect2(hit.end.x,r.position.y,r.end.x-hit.end.x,r.size.y),
			Rect2(hit.position.x,r.position.y,hit.size.x,hit.position.y-r.position.y),
			Rect2(hit.position.x,hit.end.y,hit.size.x,r.end.y-hit.end.y)]
		for strip:Rect2 in strips:
			if minf(strip.size.x,strip.size.y)>MIN: out.append({"rect":strip,"depth":p.depth})
		if joint_depth>0 and minf(hit.size.x,hit.size.y)>MIN:
			out.append({"rect":hit,"depth":joint_depth})
	return out

static func _wall(node:Node3D, doc:Dictionary, r:Dictionary, side:String) -> void:
	var span := Plan.half_span(r,side)
	var pieces := [{"rect":Rect2(-span,0,span*2,r.h),"depth":r.t}]
	for peer:Dictionary in doc.rooms:
		# A neighbouring flat bay owns its continuous tangent wall. The
		# cylinder supplies only the exposed portion outside the shared area.
		if peer.get("shape")=="cylinder": continue
		var j := Plan.joint(doc,r,side,peer,true)
		if j.is_empty(): continue
		var region := Rect2(j.lo,j.bottom,j.hi-j.lo,j.top-j.bottom)
		pieces = _cut(pieces,region,j.gap if r.id<peer.id and r.get("shape")!="cylinder" else 0.0)
	var basis := Basis.looking_at(-Plan.NORMAL[side],Vector3.UP)
	var depth := Plan.half_depth(r,side)
	var inward := node.transform.affine_inverse()
	for link:Dictionary in doc.links:
		if link.a!=r.id and link.b!=r.id: continue
		if link.b=="" and link.kind!="window": continue
		var local := inward*Plan.portal(doc,link)
		if absf(local.basis.z.dot(Plan.NORMAL[side]))<.99999: continue
		if local.origin.dot(Plan.NORMAL[side])<=0: continue
		var reach:float = link.w*.5+(link.travel if link.kind=="door" else 0.0)
		var center := local.origin.dot(Plan.axis(side))
		pieces = _cut(pieces,Rect2(center-reach,local.origin.y,2*reach,link.h))
	for p:Dictionary in pieces:
		var panel:Rect2 = p.rect
		var pos:Vector3 = Plan.NORMAL[side]*(depth+p.depth*.5)+Plan.axis(side)*panel.get_center().x
		pos.y = panel.get_center().y
		var size := Vector3(panel.size.x,panel.size.y,p.depth)
		_box(node,side+"Wall",size,pos,"concrete_light",basis)
		# Baked enamel kick band and service stripe on both faces.
		for facing in [-1,1]:
			for band in [[0.0,.16,"graphite"],[.16,.92,"teal"],[.92,.955,"ivory"]]:
				var a := maxf(band[0],panel.position.y)
				var b := minf(band[1],panel.end.y)
				if b-a<MIN: continue
				var at:Vector3 = pos+basis.z*facing*(size.z*.5+.002)
				at.y = (a+b)*.5
				_panel(node,"Dado",Vector3(size.x,b-a,.004),at,band[2],basis)

## Accumulate the exact triangles sent to both the renderer and Jolt.
## Godot front faces use clockwise winding. Each surface has one finish.
static func _face(faces:PackedVector3Array,a:Vector3,b:Vector3,c:Vector3,n:Vector3) -> void:
	faces.append(a)
	if (c-a).cross(b-a).dot(n)>0:
		faces.append(b)
		faces.append(c)
	else:
		faces.append(c)
		faces.append(b)

static func _quad(faces:PackedVector3Array,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3) -> void:
	_face(faces,a,b,c,n)
	_face(faces,c,d,a,n)

static func _casting(parent:Node3D,title:String,groups:Dictionary) -> StaticBody3D:
	var mesh := ArrayMesh.new()
	var collision := PackedVector3Array()
	for finish:String in groups:
		var vertices:PackedVector3Array = groups[finish]
		if vertices.is_empty(): continue
		collision.append_array(vertices)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(FacilityPalette.architecture(finish,finish.begins_with("concrete")))
		for i in range(0,vertices.size(),3):
			var n := (vertices[i+2]-vertices[i]).cross(vertices[i+1]-vertices[i]).normalized()
			for j in 3:
				surface.set_normal(n)
				surface.add_vertex(vertices[i+j])
		surface.commit(mesh)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(collision)
	var body := _solid(parent,title,Transform3D.IDENTITY,shape)
	body.set_meta(PhysicalContactSound.MATERIAL,&"concrete")
	var skin := MeshInstance3D.new()
	skin.mesh = mesh
	body.add_child(skin)
	return body

static func _slab(node:Node3D,edge:PackedVector3Array,base:float,depth:float,roof:bool) -> void:
	var polygon := PackedVector2Array()
	var faces := PackedVector3Array()
	var offset := Vector3.UP*base
	var height := Vector3.UP*depth
	for i in edge.size():
		var a := edge[i-1]+offset
		var b := edge[i]+offset
		polygon.append(Vector2(b.x,b.z))
		_quad(faces,a,b,b+height,a+height,Vector3.UP.cross(b-a))
	# A fan would bridge the two concave corners of the flat approach.
	var triangles := Geometry2D.triangulate_polygon(polygon)
	for i in range(0,triangles.size(),3):
		var a := edge[triangles[i]]+offset
		var b := edge[triangles[i+1]]+offset
		var c := edge[triangles[i+2]]+offset
		_face(faces,a,b,c,Vector3.DOWN)
		_face(faces,a+height,b+height,c+height,Vector3.UP)
	var slab := _casting(node,"Roof" if roof else "Slab",{"slate" if roof else "concrete_sealed":faces})
	if roof: slab.add_to_group(&"builder_roof")
	else: slab.set_meta(&"layout_support",true)

static func _cylinder(node:Node3D,doc:Dictionary,r:Dictionary) -> void:
	var port := Plan.throat(doc,r)
	var edge := PackedVector3Array()
	for p in Plan.outline(doc,r): edge.append(Vector3(p.x,0,p.y))
	_slab(node,edge,-r.slab,r.slab,false)
	_slab(node,edge,r.h,r.slab,true)
	var groups := {"concrete_light":PackedVector3Array(),"graphite":PackedVector3Array(),
		"teal":PackedVector3Array(),"ivory":PackedVector3Array(),"slate":PackedVector3Array()}
	var up:Vector3 = Vector3.UP*r.h
	var outer := PackedVector3Array()
	var first := 0
	if not port.is_empty():
		var side := Plan.side_of(doc,r.id,Plan.frame(doc,r.id).basis*port.normal)
		_wall(node,doc,r,side)
		first = 1 # The tangent wall and the open pocket own the closing edge.
	for i in edge.size():
		var a := edge[i]
		var before := Vector3.UP.cross(a-edge[i-1]).normalized()
		var after := Vector3.UP.cross(edge[(i+1)%edge.size()]-a).normalized()
		var miter := (before+after).normalized()
		if first and (i==0 or i==edge.size()-1):
			miter = after if i==0 else before
		outer.append(a+miter*r.t/maxf(.1,miter.dot(after if i==0 else before)))
	for i in range(first,edge.size()):
		var a := edge[i-1]
		var b := edge[i]
		var c := outer[i]
		var d := outer[i-1]
		var inward := (b-a).cross(Vector3.UP).normalized()
		_quad(groups.slate,a,b,c,d,Vector3.DOWN)
		_quad(groups.slate,a+up,b+up,c+up,d+up,Vector3.UP)
		_quad(groups.slate,c,d,d+up,c+up,-inward)
		# Adjacent pours meet at one edge. Paint bands replace faces directly.
		for band in [[0.,.16,"graphite"],[.16,.90,"teal"],[.90,.955,"ivory"],[.955,r.h,"concrete_light"]]:
			var low := Vector3.UP*minf(r.h,band[0])
			var high := Vector3.UP*minf(r.h,band[1])
			if low!=high: _quad(groups[band[2]],a+low,b+low,b+high,a+high,inward)
		if (i-first)%6==3 and r.w>=4 and r.h>=2.:
			var basis := Basis.looking_at(-inward,Vector3.UP)
			var mid := (a+b+up)*.5
			var rib := _box(node,"HoopRib",Vector3(.135,r.h,.088),mid+inward*.041,"slate",basis)
			_panel(rib,"Channel",Vector3(.082,r.h,.012),Vector3(0,0,.046),"graphite")
			for y:float in [.14,.50,.86]:
				_panel(rib,"Tie",Vector3(.166,.076,.108),Vector3(0,(y-.5)*r.h,0),"cast")
				_panel(rib,"Index",Vector3(.06,.026,.005),Vector3(0,(y-.5)*r.h,.057),"ivory")
			var at := (a+b)*.5+inward*.09
			_sign(node,at+Vector3.UP*1.56,"%02d" % ((i-first)/6+1),basis.get_euler().y,.0023)
	_casting(node,"Liner",groups)
	if r.get("berths",false): preload("res://scripts/awakening/berths.gd").build(node,doc,r)

static func _conduit(node:Node3D,size:Vector3) -> void:
	var proxy := BoxShape3D.new()
	proxy.size = size
	var body := _solid(node,"Riser",Transform3D(Basis.IDENTITY,Vector3.UP*size.y*.5),proxy)
	body.set_meta(&"wake_conduit",true)
	var radius := size.x*.54
	# Keep the purchase continuous. Only the deck and roof get deep fittings.
	var bands := [[0.,size.y,radius,"yellow"]]
	for end in [-1.,1.]:
		bands.append([end*(size.y*.5-.027),.054,radius*1.72,"graphite"])
		bands.append([end*(size.y*.5-.067),.026,radius*1.18,"machined"])
	for n in range(1,ceili(size.y)):
		bands.append([n-size.y*.5,.026,radius+.001,"graphite"])
		bands.append([n-size.y*.5+.028,.007,radius+.001,"ivory"])
	for band in bands:
		var mesh := CylinderMesh.new()
		mesh.radial_segments = 32
		mesh.top_radius = band[2]
		mesh.bottom_radius = band[2]
		mesh.height = band[1]
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = FacilityPalette.get_surface(band[3])
		part.position.y = band[0]
		body.add_child(part)

static func _room(node:Node3D, doc:Dictionary, r:Dictionary) -> void:
	if r.get("shape")=="cylinder":
		_cylinder(node,doc,r)
		return
	var size := Vector3(r.w,r.slab,r.d)
	var floor_body := _box(node,"Slab",size,-Vector3.UP*r.slab*.5,"concrete_sealed")
	floor_body.set_meta(&"layout_support",true)
	var roof := _box(node,"Roof",size,Vector3.UP*(r.h+r.slab*.5),"slate")
	roof.add_to_group(&"builder_roof")
	for side:String in Plan.SIDES: _wall(node,doc,r,side)
	# Graphic joints sit on the slab. A single collider spans the pour.
	for orientation in [0,1]:
		var length:float = r.w if orientation==0 else r.d
		var cross:float = r.d if orientation==0 else r.w
		var bays := clampi(roundi(length/3),1,16)
		for i in range(1,bays):
			var offset := length*(float(i)/bays-.5)
			var pos := Vector3(offset,.0005,0) if orientation==0 else Vector3(0,.0005,offset)
			var strip := Vector3(.009,.001,cross) if orientation==0 else Vector3(cross,.001,.009)
			_panel(node,"Sawcut",strip,pos,"slate")

static func _frame(node:Node3D, l:Dictionary, thickness:float) -> void:
	# A folded steel reveal, flush to both inside faces. No intrusive
	# collision lip at the edge of the specified clear opening.
	var w:float = l.w
	var h:float = l.h
	var band := minf(.055,w*.15)
	for sign_x in [-1,1]:
		_panel(node,"Jamb",Vector3(band,h,thickness+.035),Vector3(sign_x*(w+band)*.5,h*.5,0),"graphite")
		for sign_z in [-1,1]:
			var corner := Vector3(sign_x*(w+band)*.5,h*.095,sign_z*(thickness*.5+.02))
			_panel(node,"Strike",Vector3(band,h*.19,.008),corner,"yellow")
	_panel(node,"Header",Vector3(w+band*2,band,thickness+.035),Vector3(0,h+band*.5,0),"graphite")
	if l.kind in ["window","vent"]:
		_panel(node,"Sill",Vector3(w,band,thickness+.035),Vector3(0,-band*.5,0),"graphite")

static func _leaf(door:Node3D,l:Dictionary,thickness:float) -> void:
	var w:float = l.w
	var h:float = l.h
	var skin := (thickness-.08)*.5
	for sign_x in [-1,1]:
		# Two real pocket skins enclose the moving leaf's 80 mm channel.
		var center := Vector3(sign_x*(w+l.travel)*.5,h*.5,0)
		for sign_z in [-1,1]:
			var plate := center+Vector3(0,0,sign_z*(thickness-skin)*.5)
			_box(door,"Pocket",Vector3(l.travel,h,skin),plate,"teal")
			var station := Vector3(sign_x*(w*.5+.16),minf(1.26,h*.62),sign_z*(thickness*.5+.035))
			var yaw := 0.0 if sign_z>0 else PI
			_panel(door,"Control",Vector3(.16,.33,.07),station,"graphite")
			door.indicators.append(_panel(door,"Lens",Vector3(.112,.044,.012),station+Vector3(0,.11,sign_z*.038),"warm_lamp"))
			_sign(door,station+Vector3(0,-.02,sign_z*.04),"E",yaw,.0025)
		var shape := BoxShape3D.new()
		shape.size = Vector3(w*.5,h,.06)
		var leaf := _solid(door,"Left" if sign_x<0 else "Right",Transform3D.IDENTITY,shape,true)
		door.leaves.append(leaf)
		_panel(leaf,"Shutter",shape.size,Vector3.ZERO,"slate")
		for sign_z in [-1,1]:
			var z:float = sign_z*.032
			var band := minf(w*.1,.105)
			_panel(leaf,"StopEdge",Vector3(band,h,.004),Vector3(-sign_x*(w*.25-band*.5),0,z),"yellow")
			for k in range(3):
				var strip := Vector3(sign_x*band*.42,(k-1)*h/3,z)
				_panel(leaf,"Infill",Vector3((w*.5-band)*.93,h*.296,.006),strip,"olive")
			_panel(leaf,"Kick",Vector3(w*.5,h*.038,.006),Vector3(0,-h*.477,z),"cast")

static func _opening(parent:Node3D, doc:Dictionary, l:Dictionary, preview:bool, doors:Dictionary) -> void:
	var a := Plan.get_record(doc,l.a)
	var t := Plan.portal(doc,l)
	var thick:float = a.t
	if l.b=="" and l.kind!="window":
		if preview:
			var stub := _owner(parent,l.id,t)
			_frame(stub,l,thick)
			for sign_z in [-1,1]:
				_panel(stub,"Unpaired",Vector3(l.w,.055,.015),Vector3(0,l.h*.5,sign_z*(thick*.5+.015)),"red")
		return
	var feature := _owner(parent,l.id,t,Slide.new() if l.kind=="door" else null)
	_frame(feature,l,thick)
	if l.kind=="window":
		var pane := _box(feature,"Glazing",Vector3(l.w,l.h,.025),Vector3.UP*l.h*.5,"glass")
		var glass := FacilityPalette.get_surface("glass").duplicate() as StandardMaterial3D
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.albedo_color = Color(.45,.67,.67,.29)
		pane.get_node("Panel").material_override = glass
		pane.set_meta(&"no_fasteners",true)
	if l.kind in ["door","opening"]:
		if l.sill<.001 and absf(Plan.frame(doc,l.b).origin.y-t.origin.y)<.001:
			var threshold := _box(feature,"Threshold",Vector3(l.w,a.slab,thick),Vector3(0,-a.slab*.5,0),"cast")
			threshold.set_meta(&"layout_support",true)
		for edge in [-1,1]:
			_panel(feature,"EdgePaint",Vector3(l.w,.002,.02),Vector3(0,.001,edge*(thick*.5-.012)),"yellow")
	if l.kind=="door":
		_leaf(feature,l,thick)
		feature.prepare(l,preview)
		doors[l.id] = feature

static func _rail(node:Node3D, a:Vector3, b:Vector3, h:float, thickness:float) -> void:
	var gap := b.distance_to(a)
	var count := clampi(ceili(gap/1.6),1,80)
	var dia := minf(thickness,.067)
	for i in range(count+1):
		var pt := a.lerp(b,float(i)/count)
		_box(node,"Stanchion",Vector3(dia,h,dia),pt+Vector3.UP*h*.5,"galvanized")
		_panel(node,"Shoe",Vector3(dia*1.6,.048,dia*1.6),pt+Vector3.UP*.024,"cast")
	# Real gaps between the three rails admit probe-sized objects.
	var basis := Basis.looking_at(b-a,Vector3.UP)
	for frac:float in [.11,.53,.97]:
		var pos := (a+b)*.5+Vector3.UP*(h*frac)
		var member := _box(node,"Guardrail",Vector3(thickness,dia,gap),pos,
			"yellow" if frac>.9 else "galvanized",basis)
		member.add_to_group(&"open_guardrail")

static func _stairs(node:Node3D, size:Vector3) -> void:
	var count := clampi(ceili(size.y/.175),1,100)
	var run := size.z/count
	var rise := size.y/count
	var start := -size.z*.5
	for i in count:
		var pt := Vector3(0,(i+1)*rise,start+(i+.5)*run)
		_panel(node,"Tread",Vector3(size.x,.045,run),pt-Vector3.UP*.0225,"cast")
		_panel(node,"Nose",Vector3(size.x,.012,minf(.04,run)),pt+Vector3(0,.006,-run*.5+.02),"yellow")
		_panel(node,"Return",Vector3(size.x,.08,.016),pt+Vector3(0,-.04,-run*.5+.008),"graphite")
	# Match the Hall stair's continuous walking surface through tread centres
	# with a short flat finish, so Otis does not snag on a vertical riser.
	var shape := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x:float in [-size.x*.5,size.x*.5]:
		points.append(Vector3(x,0,start-run*.5))
		points.append(Vector3(x,size.y,-start-run*.5))
		points.append(Vector3(x,size.y,-start))
		points.append(Vector3(x,size.y-.23,-start))
		points.append(Vector3(x,-.23,start-run*.5))
		var a := Vector3(x,0,start)
		var b := Vector3(x,size.y,-start)
		var support := Basis.looking_at(b-a,Vector3.UP)
		for sign_y in [-1,1]:
			var edge:Vector3 = (a+b)*.5+support.y*(sign_y*.098-.12)
			_panel(node,"ChannelToe",Vector3(.096,.026,b.distance_to(a)),edge,"graphite",support)
		_panel(node,"ChannelWeb",Vector3(.027,.20,b.distance_to(a)),(a+b)*.5-support.y*.12,"slate",support)
		_rail(node,a,b,1.1,.061)
	shape.points = points
	var inclined := _solid(node,"WalkingSurface",Transform3D.IDENTITY,shape)
	inclined.set_meta(PhysicalContactSound.MATERIAL,&"grate")

static func _duct(node:Node3D, size:Vector3, bend:bool) -> void:
	# Dimensions are the clear bore. The elbow replaces the local right
	# wall with its open outlet, closing the opposite end instead.
	for y:float in [-.02,size.y+.02]:
		_box(node,"DuctSkin",Vector3(size.x,.04,size.z),Vector3(0,y,0),"galvanized")
	for x:float in [-size.x*.5-.02,size.x*.5+.02]:
		if x>0 and bend: continue
		_box(node,"DuctCheek",Vector3(.04,size.y+.08,size.z),Vector3(x,size.y*.5,0),"galvanized")
	if bend:
		_box(node,"ElbowBack",Vector3(size.x,size.y+.08,.04),Vector3(0,size.y*.5,size.z*.5+.02),"galvanized")
	for i in [-1,1]:
		var z:float = i*(size.z*.5-minf(size.z*.25,.035))
		var rim := Vector3(0,size.y+.052,z)
		_panel(node,"RaisedSeam",Vector3(size.x+.08,.024,.032),rim,"slate")
		if not bend:
			for x:float in [-size.x*.5-.047,size.x*.5+.047]:
				_panel(node,"Flange",Vector3(.014,size.y+.08,.032),Vector3(x,size.y*.5,z),"slate")
	# A continuous guide on the inside skin is visible to OP/01.
	_panel(node,"Guide",Vector3(.032,.002,size.z*(.5 if bend else 1)),
		Vector3(0,.001,-size.z*.25 if bend else 0),"cool_lamp")
	if bend:
		_panel(node,"Guide",Vector3(size.x*.5,.002,.032),Vector3(size.x*.25,.001,0),"cool_lamp")

static func _light(node:Node3D, size:Vector3, energy:float) -> void:
	var housing := _box(node,"Housing",size,Vector3.UP*size.y*.5,"cream")
	var mid := Vector3(0,-.004,0)
	_panel(housing,"Bezel",Vector3(size.x*.95,.015,size.z*.93),mid-Vector3.UP*size.y*.5,"graphite")
	for sign_z in [-1,1]:
		_panel(node,"Diffuser",Vector3(size.x*.9,.018,size.z*.33),Vector3(0,-.018,sign_z*size.z*.205),"cool_lamp")
	var lamp := SpotLight3D.new()
	lamp.name = "WorkLight"
	lamp.position = Vector3(0,-.06,0)
	lamp.rotation.x = -PI*.5
	lamp.light_color = Color("dbe9e3")
	lamp.light_energy = energy
	lamp.spot_range = 14
	lamp.spot_angle = 67
	lamp.spot_attenuation = .52
	node.add_child(lamp)

static func _feature(node:Node3D, item:Dictionary) -> void:
	var size := Vector3(item.w,item.h,item.d)
	var middle := Vector3.UP*size.y*.5
	match item.kind:
		"conduit": _conduit(node,size)
		"cradle","mount":
			_box(node,"ServiceEnvelope",size,middle,"teal" if item.kind=="cradle" else "slate")
			_panel(node,"Front",Vector3(size.x,.035,.032),Vector3(0,size.y-.04,size.z*.5),"yellow")
			_sign(node,Vector3(0,size.y*.6,size.z*.5+.01),item.name,0,.001)
		"landing":
			var deck := _box(node,"Landing",size,middle,"slate")
			deck.set_meta(&"layout_support",true)
			deck.set_meta(PhysicalContactSound.MATERIAL,&"grate")
			for side in [-1,1]:
				_panel(node,"Fascia",Vector3(size.x,.045,.008),Vector3(0,size.y-.027,side*(size.z*.5+.004)),"yellow")
		"column","beam":
			_box(node,"Section",size,middle,"teal")
			for sign_n in [-1,1]:
				if item.kind=="beam":
					_panel(node,"Flange",Vector3(size.x,.015,size.z+.02),middle+Vector3.UP*sign_n*size.y*.5,"graphite")
				else:
					_panel(node,"Cap",Vector3(size.x+.026,.036,size.z+.026),
						middle+Vector3.UP*sign_n*(size.y*.5-.018),"cast")
		"partition": _box(node,"Partition",size,middle,"concrete_light")
		"rail":
			var extent := maxf(.001,(size.x-minf(.067,size.z))*.5)
			_rail(node,Vector3.LEFT*extent,Vector3.RIGHT*extent,size.y,size.z)
		"stair": _stairs(node,size)
		"duct","bend": _duct(node,size,item.kind=="bend")
		"light": _light(node,size,item.get("energy",2.5))
		"spawn":
			_panel(node,"Mark",Vector3(size.x,.024,size.z),Vector3.UP*.015,"cool_lamp")
			_panel(node,"Facing",Vector3(.09,.045,.45),Vector3(0,.036,-.24),"graphite")
			_panel(node,"SurveyPost",Vector3(.032,size.y,.032),middle,"yellow")
			_sign(node,Vector3.UP*size.y,item.name,0,.003)
		"terminal":
			_box(node,"Workstation",Vector3(size.x,.85,size.z),Vector3.UP*.425,"teal")
			_box(node,"Display",Vector3(.81,.65,.51),Vector3(0,1.20,-.12),"cream")
			_panel(node,"Screen",Vector3(.63,.48,.02),Vector3(0,1.21,.14),"graphite")
			_panel(node,"Keys",Vector3(.67,.032,.19),Vector3(0,.866,.32),"ivory")
			_panel(node,"RearPanel",Vector3(size.x,size.y,.09),Vector3(0,middle.y,-size.z*.5+.045),"cast")

static func build(parent:Node3D, doc:Dictionary, preview:=false) -> Dictionary:
	var doors := {}
	for r:Dictionary in doc.rooms:
		_room(_owner(parent,r.id,Plan.frame(doc,r.id)),doc,r)
	for link:Dictionary in doc.links:
		_opening(parent,doc,link,preview,doors)
	for item:Dictionary in doc.items:
		if item.kind not in Plan.PLANT or item.kind in ["stock","gun","probe","receiver","pack"]: continue
		if not preview and item.kind in ["spawn","terminal","cradle","mount"]: continue
		_feature(_owner(parent,item.id,Plan.pose(doc,item)),item)
	return doors
