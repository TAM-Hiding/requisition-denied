extends RefCounted
## Machined flange, waterproof gland, stalk, replaceable lens cartridges and
## integral head bearings. Mesh cache shared by catalog and physical articles.
const Formed := preload("res://scripts/visual/formed.gd")
const PLATES := [.155,.216,.290]
const UP_FACE := Basis(Vector3.RIGHT,-PI/2)
const RIGHT_FACE := Basis(Vector3.UP,PI/2)

static func build(body: VehicleModule,entry: Dictionary) -> void:
	var head: bool = entry.kind == "head"
	var stalk: bool = entry.recipe == "oem_stalk"
	var index: int = entry.stage - 1
	var width: float = PLATES[index] if head else .120
	var h: float = [.123,.171,.228][index] if head else (.373 if stalk else .089)
	var box: Vector3 = [Vector3(.167,.105,.108), Vector3(.268,.146,.152), Vector3(.337,.183,.190)][index] if head else Vector3(.083,.076,.078)
	var radius: float = [.025,.037,.051][index] if head else .022
	var x := -box.x*.175 if head and index != 2 else 0.0
	var key: String = entry.recipe
	body.collider(Vector3.UP*.006,Vector3(width,.012,width))
	body.get_child(-1).set_meta(&"oem_pad",true)
	if not MachineSkin.cached(body,"Flange",key+"_base"):
		var base := Formed.new()
		_base(base,width,h,head,stalk)
		base.fit(body,"Flange",key+"_base")
	var mast := CylinderShape3D.new()
	mast.radius = width * .28 if head else .018
	mast.height = (h*.22 if head else h-box.y*.5)-.012
	body.add_shape(mast,Vector3.UP*(.012+mast.height*.5),Basis.IDENTITY)
	var pan := Node3D.new()
	pan.name = "Azimuth"
	pan.position.y = h
	body.add_child(pan)
	if head and not MachineSkin.cached(pan,"Trunnions",key+"_trunnions"):
		var fork := Formed.new()
		_yoke(fork,box,h)
		fork.fit(pan,"Trunnions",key+"_trunnions")
	var mount := Node3D.new()
	mount.name = "Elevation"
	pan.add_child(mount)
	# Small cameras retain their original sealed collision envelope.
	# A forward pivot clears the mast at maximum downward pitch.
	if not head:
		mount.position.z = -.0155
		if not MachineSkin.cached(pan,"Trunnions",key+"_trunnions"):
			var frame := Formed.new()
			frame.rod(Vector3(0,-.035,0),Vector3(0,-.025,0),.016,&"machined",.001)
			frame.shell(Vector3(0,-.025,-.006),Vector3(.046,.006,.025),&"slate",.002,.001)
			for side: float in [-1.,1.]:
				var at := Vector3(side*.021,0,-.0155)
				frame.rod(at,at+Vector3.DOWN*.025,.004,&"graphite",.001)
				frame.rod(at,at+Vector3.LEFT*side*.005,.006,&"machined",.001)
			frame.fit(pan,"Trunnions",key+"_trunnions")
	var lens := Node3D.new()
	lens.name = "EntrancePupil"
	lens.position = Vector3(x,0,-box.z*.50-radius*.97-.005)
	mount.add_child(lens)
	if not head: lens.position *= .34
	if not MachineSkin.cached(mount,"Cassette",key+"_cassette"):
		var cast := Formed.new()
		_cassette(cast,box,radius,x,index if head else -1)
		cast.fit(mount,"Cassette",key+"_cassette")
	# Pan heads reserve the swept cylindrical envelope. No articulation
	# forces are approximated by changing compound shapes in flight.
	if head:
		var sweep := CylinderShape3D.new()
		# Bound the inclined shade, eyepiece and side pivots throughout
		# travel. Leave the flange bolt lands accessible underneath.
		sweep.radius = [.115,.174,.219][index]
		sweep.height = 1.5*h
		sweep.set_meta(&"optical_sweep",true)
		body.add_shape(sweep,Vector3.UP*h,Basis.IDENTITY)
	else:
		body.collider(Vector3.UP*h,box)
		body.get_child(-1).shape.set_meta(&"optical_sweep",true)
		body.collider(Vector3(0,h,-box.z*.5-radius*.485-.002),Vector3(radius*2,radius*2,radius*.97+.004))
		body.get_child(-1).shape.set_meta(&"optical_sweep",true)
	var caption: String = entry.title.get_slice(" · ",0)
	_ink(mount,Vector3(0,.17*box.y,box.z*.5+.001),caption,box.y*.14,false)
	_ink(mount,Vector3(0,-.18*box.y,box.z*.5+.001),"UV / 17",box.y*.13,true)
	if not head:
		for child in mount.get_children():
			if child == lens: continue
			child.scale = Vector3.ONE*.34
			child.position *= .34
	var arrow := body.mark("▲",Vector3(0,.0123,-width*.394),width*.004)
	arrow.modulate = Color("efbd5e")

static func _base(s: Formed, w: float,h: float,head: bool,stalk: bool) -> void:
	s.shell(Vector3.UP*.006,Vector3(w,w,.012),&"slate",.012,.002,UP_FACE)
	for x: float in [-1,1]:
		for z: float in [-1,1]:
			var pad := Vector3(x*(w*.5-.016),.012,z*(w*.5-.016))
			s.tube(pad,pad+Vector3.UP*.0015,.009,&"machined",20,.005)
	var r := w*.255
	var collar := (h*.185 if head else .025)
	s.rod(Vector3.UP*.012,Vector3.UP*collar,r,&"cast",.004)
	s.rod(Vector3.UP*(collar-.007),Vector3.UP*collar,r*1.075,&"machined",.001)
	if head:
		s.rod(Vector3.UP*collar,Vector3.UP*(h*.212),r*.83,&"rubber",.002)
		s.rod(Vector3.UP*(h*.21),Vector3.UP*(h*.22),r*.96,&"graphite",.003)
		for i in 12:
			var spoke := Basis(Vector3.UP,i*TAU/12)
			s.block(spoke*Vector3(r*.99,collar-.008,0),Vector3(.004,.005,.009),&"service_green",spoke)
		# Fixed witness mark on the bearing housing.
		s.block(Vector3(0,collar-.008,r),Vector3(.007,.005,.002),&"yellow")
	else:
		var top := h-.034
		s.rod(Vector3.UP*collar,Vector3.UP*top,.012,&"machined",.001)
		for y: float in [collar+.004,top-.006]:
			s.rod(Vector3.UP*(y-.004),Vector3.UP*(y+.004),.018,&"graphite",.001,12)
		if stalk:
			s.rod(Vector3.UP*.046,Vector3.UP*.315,.013,&"ivory",.001)
			for i in 3:
				s.ring(Vector3.UP*(.055+i*.006),Vector3.UP,.013,.0015,&"teal",24,6)
			s.rod(Vector3.UP*.28,Vector3.UP*.298,.0136,&"yellow",.001)
			s.sweep([Vector3(0,.021,.02),Vector3(0,.038,.023),Vector3(0,.056,.018),Vector3(0,.306,.018),Vector3(0,.325,.023),Vector3(0,.341,.023)],.004,&"rubber",10)
			for y: float in [.085,.26]:
				s.ring(Vector3.UP*y,Vector3.UP,.018,.003,&"slate",24,8)

## A low pan ring carries the side pivots. The original tall stem would
## pass through the objective as the housing tipped downward.
static func _yoke(s: Formed,b: Vector3,h: float) -> void:
	var shaft := b.x*.5
	var span := shaft+.014
	var base := -.76*h
	s.shell(Vector3.UP*base,Vector3(2*span+.009,.07*h,.32*h),&"graphite",.004,.001)
	for side: float in [-1.,1.]:
		var axis := Vector3.RIGHT*side
		var at := axis*span
		s.shell(at+Vector3.UP*base*.5,Vector3(.010,-base,.24*h),&"slate",.004,.001)
		s.rod(axis*(shaft+.009),at+axis*.007,b.y*.21,&"graphite",.001)
		s.rod(at+axis*.007,at+axis*.009,b.y*.145,&"machined",.001)
		s.rod(at+axis*.009,at+axis*.012,b.y*.08,&"slate",.001,6)

static func _cassette(s: Formed,b: Vector3,r: float,x: float,tier: int) -> void:
	var f := b.z*.5
	var side := b.x*.5
	var top := b.y*.5
	s.shell(Vector3.ZERO,b,&"service_green" if tier == 2 else &"ivory",b.y*.20,.006)
	s.shell(Vector3(0,0,-f),Vector3(.93*b.x,.84*b.y,.011),&"graphite",b.y*.16,.003)
	s.shell(Vector3(0,0,f),Vector3(.76*b.x,.62*b.y,.0012),&"machined",.006,.0004)
	# Folded sunshade and a gasket break over the windward side.
	s.shell(Vector3(0,top,-.20*f),Vector3(b.x*.98,b.z*.97,.007),&"ivory" if tier != 2 else &"yellow",.008,.002,UP_FACE)
	for sign_x: float in [-1,1]:
		var normal := Vector3.RIGHT*sign_x
		var hub := normal*side
		s.rod(hub-normal*.003,hub+normal*.004,b.y*.29,&"graphite",.002)
		s.rod(hub+normal*.004,hub+normal*.006,b.y*.23,&"machined",.001)
		s.rod(hub+normal*.006,hub+normal*.009,b.y*.135,&"slate",.001,6)
		for y: float in [-1,1]:
			var at := Vector3(side*.78*sign_x,y*top*.57,-f-.005)
			s.rod(at,at+Vector3.FORWARD*.002,r*.12,&"machined",.0005,6)
	_lens(s,Vector3(x,0,-f-.004),r,&"sky_lens")
	if tier == 0:
		for j in 4:
			s.shell(Vector3(.042,.015-j*.01,-f-.006),Vector3(.030,.004,.003),&"teal" if j==0 else &"slate",.001,.0006)
	elif tier == 1:
		# UV sensor and a physically separate inspection lamp.
		_lens(s,Vector3(.047,.014,-f-.004),r*.63,&"teal")
		for j in 3:
			s.rod(Vector3(.030+j*.018,-.027,-f-.004),Vector3(.030+j*.018,-.027,-f-.011),.006,&"sky_lens",.001)
	elif tier == 2:
		for hand: float in [-1,1]:
			s.shell(Vector3(hand*.097,0,-f-.007),Vector3(.062,.106,.029),&"cast",.011,.003)
			for j in 6:
				s.round_box(Vector3(hand*.097,-.035+j*.014,-f-.024),Vector3(.045,.005,.009),&"slate",.001)
			s.sweep([Vector3(.155*hand,-.06,-.057),Vector3(.155*hand,-.06,-.112),Vector3(.155*hand,.06,-.112),Vector3(.155*hand,.06,-.057)],.008,&"yellow")

static func _lens(s: Formed,point: Vector3,r: float,glass: StringName) -> void:
	var axis := Vector3.FORWARD
	s.rod(point,point+axis*r*.41,r*1.20,&"rubber",.002,32)
	s.rod(point+axis*r*.30,point+axis*r*.76,r*1.04,&"machined",.002,36)
	s.rod(point+axis*r*.49,point+axis*r*.71,r*1.055,&"graphite",.001,36)
	s.tube(point+axis*r*.68,point+axis*r*.97,r,&"slate",36,r*.795)
	s.rod(point+axis*r*.74,point+axis*r*.84,r*.79,glass,.001,36)
	s.ring(point+axis*r*.85,axis,r*.735,r*.035,&"teal",36,8)
	s.rod(point+axis*r*.80,point+axis*r*.86,r*.52,&"sky_lens",.0005,32)

static func _ink(parent: Node3D,at: Vector3,text: String,size: float,uv: bool) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 56
	label.outline_size = 0
	label.pixel_size = size / 56
	label.position = at
	label.double_sided = false
	label.shaded = not uv
	label.modulate = Color("9af7ec") if uv else Color("18363b")
	label.visible = not uv
	if uv: label.add_to_group(&"uv_service_ink")
	parent.add_child(label)
