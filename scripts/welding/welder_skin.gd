extends RefCounted
## Pressed skins and turned parts use the Hall's editable benchmark tooling.
const Formed := preload("res://scripts/visual/formed.gd")
const SIDE := Basis(Vector3.UP,PI/2)
const TOP := Basis(Vector3.RIGHT,-PI/2)

static func wheel(carrier: Node3D, caster: bool, r: float, trail: float) -> Node3D:
	var t := trail if caster else 0.0
	var half := .018 if caster else .029
	if caster and not MachineSkin.cached(carrier,"Yoke","lf_yoke"):
		var fork := Formed.new()
		fork.rod(Vector3(0,.081,0),Vector3(0,.11,0),.044,&"machined",.003)
		fork.rod(Vector3(0,.073,0),Vector3(0,.089,0),.035,&"graphite",.002)
		fork.round_box(Vector3(0,.074,.008),Vector3(.067,.01,.061),&"galvanized",.004)
		for x: float in [-.027,.027]:
			fork.round_box(Vector3(x,.037,t*.5),Vector3(.009,.09,.038),&"galvanized",.004,Basis(Vector3.RIGHT,-.40))
		fork.rod(Vector3(-.037,0,t),Vector3(.037,0,t),.012,&"graphite",.001,6)
		fork.fit(carrier,"Yoke","lf_yoke")
	var drum := Node3D.new()
	drum.name = "Roller"
	drum.position.z = t
	carrier.add_child(drum)
	var key := "lf_small" if caster else "lf_large"
	if not MachineSkin.cached(drum,"Wheel",key):
		var s := Formed.new()
		var end := Vector3.RIGHT * half
		s.rod(-end,end,r,&"rubber",.007,32)
		s.rod(-end*1.05,end*1.05,r*.68,&"slate",.003,28)
		s.rod(-end*1.13,end*1.13,r*.48,&"graphite",.002)
		s.rod(-end*1.23,end*1.23,r*.21,&"machined",.002)
		for side: float in [-1,1]:
			for i in 5:
				var pt := end*side + Vector3.UP.rotated(Vector3.RIGHT,i*TAU/5)*r*.39
				s.rod(pt,pt+side*Vector3.RIGHT*.007,r*.065,&"machined",0,6)
			s.block(end*side*1.06 + Vector3.UP*r*.57,Vector3(.003,.013,.01),&"yellow")
		s.fit(drum,"Wheel",key)
	return drum

static func _label(parent: Node3D, at: Vector3, text: String, size: float, yaw := 0.0) -> void:
	var ink := Label3D.new()
	ink.text = text
	ink.font_size = 64
	ink.pixel_size = size/64
	ink.outline_size = 0
	ink.double_sided = false
	ink.shaded = true
	ink.position = at
	ink.rotation.y = yaw
	ink.modulate = Color("273534")
	parent.add_child(ink)

static func cabinet(parent: Node3D, socket: Vector3, handle: Vector3) -> Node3D:
	if not MachineSkin.cached(parent,"FusionUnit","lf_cab"):
		var s := Formed.new()
		s.rod(Vector3(-.248,.118,.252),Vector3(.248,.118,.252),.022,&"machined",.002)
		s.shell(Vector3(0,.219,0),Vector3(.392,.089,.759),&"graphite",.019,.011)
		s.shell(Vector3(0,.533,0),Vector3(.459,.517,.746),&"service_green",.032,.012)
		# Inset cooler and folded wrap, lid, and elastomer lower rim.
		s.shell(Vector3(0,.28,0),Vector3(.486,.038,.779),&"rubber",.015,.008)
		s.shell(Vector3(0,.777,0),Vector3(.484,.766,.045),&"ivory",.035,.009,TOP)
		for side: float in [-1,1]:
			var x := Vector3.RIGHT*side
			s.rod(Vector3(.167*side,.118,.252),Vector3(.167*side,.209,.252),.030,&"cast")
			s.shell(Vector3(.231*side,.533,0),Vector3(.718,.447,.015),&"teal",.022,.004,SIDE)
			s.shell(Vector3(.238*side,.645,0),Vector3(.707,.195,.009),&"ivory",.021,.003,SIDE)
			s.shell(Vector3(.239*side,.421,0),Vector3(.599,.17,.006),&"graphite",.017,.002,SIDE)
			for i in 7:
				s.shell(Vector3(side*.245,.354+.022*i,0),Vector3(.578,.012,.018),&"service_green",.005,.002,SIDE*Basis(Vector3.RIGHT,.45),2)
			for z: float in [-.324,.324]:
				for y: float in [.34,.538,.716]:
					var pt := Vector3(0,y,z) + x*.238
					s.rod(pt,pt+x*.007,.006,&"stainless",0,6)
			# Welded tubular grip and bolt-on saddle.
			s.round_box(Vector3(side*.207,.668,.377),Vector3(.048,.144,.022),&"galvanized",.006)
			s.sweep([Vector3(side*.207,.653,.374),Vector3(side*.207,.68,.386),Vector3(side*.207,.937,.502),
				Vector3(side*.205,.951,.51),Vector3(side*.197,.96,.514),Vector3(side*.181,.965,.515),handle],.015,&"machined",16)
		s.rod(handle-Vector3.RIGHT*.179,handle+Vector3.RIGHT*.179,.021,&"rubber",.004)
		s.rod(handle-Vector3.RIGHT*.172,handle+Vector3.RIGHT*.172,.022,&"yellow",.003)
		# Finned radiator at nose.
		s.shell(Vector3(0,.528,-.375),Vector3(.394,.392,.016),&"graphite",.028,.005)
		for i in 15:
			s.block(Vector3(-.168+.024*i,.529,-.385),Vector3(.009,.348,.023),&"slate")
		for y: float in [.389,.667]:
			s.round_box(Vector3(0,y,-.392),Vector3(.408,.022,.026),&"teal",.005)
		# Armoured hose outlet with hex collar, split ceramic torch rest.
		s.rod(socket-Vector3.BACK*.058,socket-Vector3.BACK*.024,.048,&"rubber",.003)
		s.rod(socket-Vector3.BACK*.033,socket-Vector3.BACK*.017,.036,&"stainless",.001,6)
		s.rod(socket-Vector3.BACK*.023,socket,.023,&"graphite",.004)
		s.rod(Vector3(-.037,.498,.372),Vector3(-.037,.498,.56),.022,&"galvanized",.003)
		s.rod(Vector3(-.037,.498,.558),Vector3(-.037,.498,.568),.035,&"teal",.002)
		s.shell(Vector3(-.132,.813,.32),Vector3(.096,.029,.128),&"graphite",.01,.004)
		for x: float in [-.172,-.092]:
			s.round_box(Vector3(x,.841,.321),Vector3(.015,.069,.078),&"ceramic",.005)
		# Status strip and red mushroom stop.
		s.shell(Vector3(.024,.674,.376),Vector3(.316,.122,.019),&"cream",.016,.005)
		s.shell(Vector3(-.035,.659,.387),Vector3(.164,.043,.009),&"graphite",.008,.003)
		for i in 6:
			s.block(Vector3(-.095+i*.022,.659,.393),Vector3(.015,.018,.004),&"sky_lens")
		s.rod(Vector3(.12,.671,.38),Vector3(.12,.671,.4),.046,&"yellow",.004)
		s.rod(Vector3(.12,.671,.4),Vector3(.12,.671,.427),.03,&"red",.005)
		s.fit(parent,"FusionUnit","lf_cab")
	for side: float in [-1,1]:
		_label(parent,Vector3(side*.244,.66,0),"LF / 01     FUSION",.058,side*PI/2)
		_label(parent,Vector3(side*.244,.596,0),"SERVICE UNIT    •    156 kg    /    6.1 m",.024,side*PI/2)
	_label(parent,Vector3(-.031,.709,.387),"LF / 01   •   READY",.019)
	var lever := Node3D.new()
	parent.add_child(lever)
	lever.name = "BrakePedal"
	lever.position = Vector3(.169,.201,.36)
	if not MachineSkin.cached(lever,"Pedal","lf_pedal"):
		var pedal := Formed.new()
		pedal.rod(Vector3.ZERO,Vector3(0,-.051,.094),.013,&"machined")
		pedal.round_box(Vector3(0,-.05,.096),Vector3(.108,.019,.063),&"yellow",.004)
		for i in 3:
			pedal.block(Vector3(0,-.039,.078+i*.016),Vector3(.093,.004,.005),&"rubber")
		pedal.fit(lever,"Pedal","lf_pedal")
	return lever
