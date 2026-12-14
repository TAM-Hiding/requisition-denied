class_name OemFrames
extends RefCounted
## RD MOTIVE · spine castings, step flanges and keyed service trays.
## All offsets are in metres. Local Y=0 is the bottom mounting datum.
const Formed := preload("res://scripts/visual/formed.gd")
const TOP := Basis(Vector3.RIGHT,-PI/2)
const SIDE := Basis(Vector3.UP,PI/2)
const WIDTH := [.100,.160,.220]
const GAUGE := [.012,.016,.020]
const SHELL := [Vector3(.400,.390,.320),Vector3(.500,.620,.340),Vector3(.720,.860,.480)]
const BASE := [Vector3(.340,.016,.260),Vector3(.400,.016,.280),Vector3(.600,.016,.400)]
const CROWN := [Vector3(.350,.016,.300),Vector3(.360,.016,.300),Vector3(.540,.016,.440)]
const BACK := [Vector3(.380,.330,.016),Vector3(.490,.412,.016),Vector3(.600,.524,.020)]
const INSERT := Transform3D(Basis.IDENTITY,Vector3.UP*.024)

static func _row(code: String, kind: String, title: String, stage: int, kg: float,
		size: Vector3, face: String, rating: String, description: String) -> Dictionary:
	var row := VehicleCatalog.item(code,kind,title,kg,size)
	row.merge({"stage":stage,"interface":face,"rating":rating,"description":description,
		"center_of_mass":Vector3.UP*size.y*.5},true)
	return row

static func entries() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i in 3:
		var tag := String(["RF-I · Utility cradle","RF-II · Service torso","RF-III · Gantry spine"][i])
		rows.append(_row("oem_frame_%d" % (i+1),"frame",tag,i+1,[11.,32.,71.][i],SHELL[i],
			"%d mm side lands · 16 mm base" % roundi(WIDTH[i]*1000),
			"4 lateral pads · rear service plate · crown",
			"Rigid open frame. Bolt the shoulders or lower outriggers on either side. Fit a head or socket above."))
	for i in 2:
		var wide: float = WIDTH[i+1]
		rows.append(_row("oem_adapter_%d%d" % [i+1,i+2],"adapter","AF-%d%d · Step flange" % [i+1,i+2],
			i+1,[1.8,4.6][i],Vector3(wide,.060,wide),
			"%d × %d mm" % [roundi(wide*1000),roundi(WIDTH[i]*1000)],"Passive 60 mm offset",
			"Open bolt access on the outer apron. Fit the narrow register against the smaller support."))
	for i in 4:
		var control := i==0
		var pack := VehicleCatalog.by_recipe("veh_cluster" if control else "veh_battery_%d" % i)
		var size := Vector3(pack.size.x+.084,.065,pack.size.z+.070)
		var tag: String = "VC-1" if control else "BP-"+VehicleCatalog.STAGES[i-1]
		var row := _row("oem_socket_vc" if control else "oem_socket_bp_%d" % i,
			"cluster_socket" if control else "battery_socket",
			"CS-1 · Controller socket" if control else "BS-%s · Battery socket" % VehicleCatalog.STAGES[i-1],
			maxi(i,1),[1.6,2.0,3.4,5.4][i],size,
			"%d × %d × 16 mm tray" % [roundi(size.x*1000),roundi(size.z*1000)],tag+" · twin keeper",
			"Passive keyed receiver. Leave the marked insertion face clear. Only a retained %s contributes to the machine." % tag)
		row.center_of_mass = Vector3.UP*.016
		rows.append(row)
	return rows

static func _pad(body: VehicleModule, at: Vector3, size: Vector3) -> void:
	body.collider(at,size)
	body.get_child(-1).set_meta(&"oem_pad",true)

static func _label(body: VehicleModule, text: String, where: Vector3, height: float, angle: Vector3) -> Label3D:
	var label := body.mark(text,where,height/48.)
	label.font_size = 48
	label.shaded = true
	label.rotation = angle
	label.modulate = Color("1a292b")
	return label

static func _hole(s: Formed, at: Vector3, axis: Vector3, radius := .008) -> void:
	s.tube(at,at+axis*.00055,radius,&"machined",16,radius*.65)
	s.rod(at,at+axis*.00028,radius*.65,&"graphite",0,14)

static func _deck(s: Formed, center: Vector3, size: Vector3, color: StringName, inset := .016) -> void:
	s.shell(center,Vector3(size.x,size.z,size.y),color,.015,.002,TOP)
	for x: float in [-1,1]:
		for z: float in [-1,1]:
			_hole(s,center+Vector3(x*(size.x/2-inset),size.y/2,z*(size.z/2-inset)),Vector3.UP)

static func build(body: VehicleModule, entry: Dictionary) -> void:
	var i: int = entry.stage-1
	var size: Vector3 = entry.size
	var key: String = entry.recipe
	var skin: Formed = null
	if not MachineSkin.cached(body,"OEMCasting",key):
		skin = Formed.new()
	match entry.kind:
		"frame":
			_frame(body,i,size,skin)
		"adapter":
			var upper := Vector3(size.x,GAUGE[i+1],size.z)
			var lower := Vector3(WIDTH[i],GAUGE[i],WIDTH[i])
			var fillet := Vector3(0,.060-upper.y/2,0)
			_pad(body,Vector3.UP*lower.y/2,lower)
			_pad(body,fillet,upper)
			body.collider(Vector3.UP*.028,Vector3(lower.x*.72,.034,lower.z*.72))
			if skin:
				_deck(skin,Vector3.UP*lower.y/2,lower,&"machined",lower.x*.11)
				_deck(skin,fillet,upper,&"teal",upper.x*.11)
				skin.rod(Vector3.UP*lower.y,Vector3.UP*(.060-upper.y),lower.x*.38,&"cast",.003,32)
				skin.ring(Vector3.UP*.029,Vector3.UP,lower.x*.38,.002,&"yellow",32,6)
				for j in 4:
					var ray := Vector3.RIGHT.rotated(Vector3.UP,PI*.5*j)
					skin.block(Vector3.UP*.029 + ray*lower.x*.41,Vector3(.024,.034,.010),&"cast",Basis(Vector3.UP,PI*.5*j))
			_label(body,"AF-%d%d" % [i+1,i+2],Vector3(0,.0606,size.z*.38),.008,Vector3(-PI/2,0,0))
		_:
			_socket(body,entry,skin)
	if skin:
		skin.fit(body,"OEMCasting",key)

static func _socket(body: VehicleModule, entry: Dictionary, s: Formed) -> void:
	var size: Vector3 = entry.size
	var x := size.x/2 - .042
	var z := size.z/2 - .035
	var vc: bool = entry.kind == "cluster_socket"
	var base := Vector3(size.x,.016,size.z)
	_pad(body,Vector3.UP*.008,base)
	for side: float in [-1,1]:
		body.collider(Vector3(side*(x+.012),.036,0),Vector3(.018,.040,z*1.65))
	body.collider(Vector3(0,.033,-z-.011),Vector3(x*1.38,.034,.016))
	if s:
		_deck(s,Vector3.UP*.008,base,&"slate")
		# Central insulated well, three bus lands and recessed contact comb.
		s.shell(Vector3(0,.0162,0),Vector3(x*1.82,z*1.76,.0004),&"rubber",.010,.0001,TOP)
		for j in 3:
			var slot := Vector3((j-1)*x*.54,.01655,-.04)
			s.shell(slot,Vector3(x*.35,.059,.0004),&"graphite",.006,.0001,TOP)
			for k in 4:
				s.block(slot+Vector3((k-1.5)*.007,.0003,0),Vector3(.004,.0003,.031),&"yellow")
		s.shell(Vector3(0,.033,-z-.011),Vector3(x*1.38,.034,.016),&"service_green",.006,.002)
		for side: float in [-1,1]:
			var rail := Vector3(side*(x+.012),.036,0)
			s.shell(rail,Vector3(z*1.65,.040,.018),&"ivory" if vc else &"service_green",.007,.003,SIDE)
			for relative: float in [-.66,.66]:
				var boss := Vector3(side*(x+.013),.016,relative*z)
				s.rod(boss,boss+Vector3.UP*.043,.011,&"cast",.002,16)
				s.rod(boss+Vector3.UP*.043,boss+Vector3.UP*.046,.006,&"machined",0,6)
			s.rod(rail-Vector3.UP*.015,rail+Vector3.UP*.025,.012,&"machined",.001,16)
			s.block(Vector3(side*(x+.013),.0165,z*.95),Vector3(.014,.001,.012),&"yellow")
		s.shell(Vector3(0,.017,z+.016),Vector3(.145,.022,.002),&"ivory",.003,.0005,TOP)
	# Two opposing dogs rotate around their own pins. Their noses swing
	# above the edges of the existing VC-1 and BP flange at y=32 mm.
	for side: int in [-1,1]:
		var keeper := Node3D.new()
		keeper.name = "Keeper%d" % (side+1)
		keeper.position = Vector3(side*(x+.012),.057,0)
		body.add_child(keeper)
		if not MachineSkin.cached(keeper,"Pawl","socket_keeper"):
			var dog := Formed.new()
			dog.shell(Vector3(-.010,0,0),Vector3(.040,.018,.008),&"yellow",.007,.001,TOP)
			dog.shell(Vector3(-.024,-.012,0),Vector3(.012,.023,.017),&"yellow",.003,.001)
			dog.rod(Vector3.UP*.004,Vector3.UP*.008,.006,&"cast",0,6)
			dog.fit(keeper,"Pawl","socket_keeper")
	var part: String = "VC-1" if vc else "BP-"+VehicleCatalog.STAGES[entry.stage-1]
	_label(body,"↑  FWD   /   "+part+"   ↑",Vector3(0,.0185,z+.016),.011,Vector3(-PI/2,0,0))
	var empty := _label(body,"VC-1    CONTROL" if vc else part+"    POWER",Vector3(0,.017,.04),.020,Vector3(-PI/2,0,0))
	empty.modulate = Color("85f5ff") if vc else Color("f2c45a")
	empty.name = "EmptyTray"
	latch(body,false)

static func latch(body: VehicleModule,closed: bool) -> void:
	var plate := body.get_node_or_null("EmptyTray")
	if plate == null:
		return
	plate.visible = not closed
	body.get_node("Keeper0").rotation.y = PI if closed else -PI/2
	body.get_node("Keeper2").rotation.y = 0.0 if closed else PI/2

static func _frame(body: VehicleModule,i: int,size: Vector3,s: Formed) -> void:
	var x := size.x*.5
	var y := size.y
	var z := size.z*.5
	var pad: float = WIDTH[i]
	var t: float = GAUGE[i]
	var crown := Vector3.UP*(y-.008)
	var back := Vector3(0,y*.55,z-BACK[i].z/2)
	_pad(body,Vector3.UP*.008,BASE[i])
	_pad(body,crown,CROWN[i])
	_pad(body,back,BACK[i])
	for side: float in [-1,1]:
		for level: float in [.34,.76]:
			_pad(body,Vector3(side*(x-t*.5),y*level,0),Vector3(t,pad,pad))
			body.collider(Vector3(side*x*.63,y*level,0),Vector3(x*.64,pad*.70,pad*.72))
	body.collider(Vector3(0,y*.50,z*.19),Vector3(x*.68,y-.032,z*1.42))
	body.collider(Vector3(0,y*.707,-z*.675),Vector3(x*1.41,y*.31,z*.54))
	for side: float in [-1,1]:
		body.collider(Vector3(side*x*.52,y*.44,z*.49),Vector3(x*.18,y*.82,z*.25))
		if i == 2:
			body.collider(Vector3(side*.195,.258,-.135),Vector3(.099,.479,.101))
	var title: String = ["RF-I     /     UTILITY","RF-II     /     SERVICE","RF-III     /     LIFT"][i]
	_label(body,title,Vector3(0,y*.615,-z*.971),y*.033,Vector3(0,PI,0))
	_label(body,"↑     FWD     ↑",Vector3(0,y+.0007,-CROWN[i].z*.37),.012,Vector3(-PI/2,0,0))
	if not s:
		return
	_deck(s,Vector3.UP*.008,BASE[i],&"slate")
	_deck(s,crown,CROWN[i],&"machined")
	s.shell(back,BACK[i],&"slate",.024,.003)
	for side: float in [-1,1]:
		for row: float in [-1,1]:
			_hole(s,Vector3(side*(BACK[i].x*.5-.022),y*.55+row*(BACK[i].y*.5-.022),z),Vector3.BACK)
	# The bellows are recessed between the two forged transverse beams.
	var spine := Vector3(0,0,z*.14)
	s.rod(spine+Vector3.UP*.016,spine+Vector3.UP*(y-.016),x*.265,&"machined",.005,32)
	for j in 6:
		var mid := spine+Vector3.UP*y*(.415+j*.026)
		s.rod(mid-Vector3.UP*y*.010,mid+Vector3.UP*y*.010,x*.31,&"rubber",.002,24)
	for level: float in [.34,.76]:
		var hub := Vector3.UP*y*level
		s.shell(hub,Vector3(x*1.52,pad*.72,pad*.75),&"cast",pad*.21,.009)
		for side: float in [-1,1]:
			var axis := Vector3.RIGHT*side
			var tip := hub+axis*x
			s.rod(hub+axis*x*.62,tip-axis*t,pad*.428,&"teal" if i<2 else &"galvanized",.004,28)
			s.ring(tip-axis*(t+.009),axis,pad*.429,.0035,&"graphite",28,6)
			s.shell(tip-axis*t*.5,Vector3(pad,pad,t),&"machined",.016,.002,SIDE)
			for u: float in [-1,1]:
				for v: float in [-1,1]:
					_hole(s,tip+Vector3(0,u*pad*.39,v*pad*.39),axis,.006+i*.002)
			s.tube(tip,tip+axis*.0002,pad*.235,&"graphite",32,pad*.196)
			s.rod(tip,tip+axis*.0003,pad*.172,&"slate",0,24)
	# Recessed braces carry each outrigger into the spine and backplate.
	for side: float in [-1,1]:
		var rail := Vector3(side*x*.52,0,z*.49)
		s.shell(rail+Vector3.UP*y*.5,Vector3(x*.166,y-.032,z*.245),&"service_green",.011,.005)
		var seat := Vector3(x*.58*side,.016,-z*.46)
		var joint := Vector3(x*.37*side,y*.337,-z*.13)
		s.rod(seat,joint,x*.071,&"machined",.002,16)
		s.rod(seat,seat.lerp(joint,.59),x*.108,&"teal",.004,18)
		s.ring(seat.lerp(joint,.56),joint-seat,x*.105,.003,&"stainless",20,6)
		s.round_box(seat+Vector3.UP*.012,Vector3(x*.29,.032,z*.43),&"cast",.005)
		for level: float in [.34,.76]:
			var root := rail+Vector3.UP*y*level
			s.shell(root,Vector3(x*.32,pad*.67,z*.88),&"cast",.014,.006)
		var pipe := [Vector3(.27,.26,-.32),Vector3(.44,.30,-.51),Vector3(.45,.35,-.58),
			Vector3(.40,.47,-.59),Vector3(.49,.57,-.57),Vector3(.49,.68,-.51)]
		var points := []
		for point: Vector3 in pipe:
			points.append(Vector3(point.x*side*x,point.y*y,point.z*z))
		s.sweep(points,.009+i*.003,&"graphite")
		s.rod(points[1],points[1].lerp(points[2],.52),.012+i*.003,&"stainless",.001,12)
	# Family-specific front pressings, all with the same removable ID bridge.
	s.shell(Vector3(0,y*.709,-z*.606),Vector3(x*1.36,y*.319,z*.502),&"graphite",y*.068,.012)
	match i:
		0:
			# Light wraparound pressing over an open U-frame.
			s.shell(Vector3(0,y*.72,-z*.81),Vector3(x*1.31,y*.30,z*.245),&"teal",.042,.009)
			s.shell(Vector3(0,y*.737,-z*.933),Vector3(.202,.052,.009),&"graphite",.016,.002)
			for slot in 8:
				s.shell(Vector3((slot-3.5)*.024,y*.737,-z*.966),Vector3(.012,.034,.006),&"galvanized",.005,.001)
			s.shell(Vector3(0,y*.321,-z*.324),Vector3(.149,.062,.023),&"ivory",.018,.005)
		1:
			# Paired angled service fairings and a recessed center grille.
			for side: float in [-1,1]:
				s.shell(Vector3(side*.10,y*.75,-.124),Vector3(.149,.168,.056),&"ivory",.044,.014,Basis(Vector3.UP,side*.14))
				s.shell(Vector3(side*.081,y*.325,-.077),Vector3(.115,.087,.054),&"service_green",.025,.008,Basis(Vector3.BACK,side*.18))
				s.rod(Vector3(side*.145,.490,-.143),Vector3(side*.145,.490,-.151),.009,&"cast",.001,6)
			for j in 7:
				s.block(Vector3(0,.426+j*.014,-.148),Vector3(.055,.006,.018),&"machined",Basis(Vector3.RIGHT,.35))
		2:
			# Gantry equipment has twin lift columns and removable grille cage.
			for side: float in [-1,1]:
				var base := Vector3(side*.195,0,-.135)
				s.rod(base+Vector3.UP*.022,base+Vector3.UP*.837,.036,&"stainless",.004)
				s.rod(base+Vector3.UP*.039,base+Vector3.UP*.408,.052,&"service_green",.007)
				s.rod(base+Vector3.UP*.394,base+Vector3.UP*.421,.055,&"yellow",.003)
				s.shell(base+Vector3.UP*.635,Vector3(.127,.251,.153),&"service_green",.024,.009)
				for j in 3:
					var bottom := Vector3(side*.16,.22+j*.116,-.119)
					s.rod(bottom,bottom+Vector3(-side*.29,.116,0),.015,&"slate",.002,12)
			for j in 11:
				s.block(Vector3((j-5)*.024,.658,-.211),Vector3(.012,.162,.028),&"galvanized")
			for level: float in [.571,.745]:
				s.round_box(Vector3(0,level,-.218),Vector3(.431,.028,.024),&"yellow",.005)
	s.shell(Vector3(0,y*.615,-z*.912),Vector3(x*.92,y*.066,z*.111),&"ivory",.008,.002)
