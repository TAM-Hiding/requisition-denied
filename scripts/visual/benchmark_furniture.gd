extends RefCounted
## Two installed pieces only. Author in metres, then restore LayoutPlaceholder's
## unit envelope. Edited dimensions and hinged doors follow their original datums.
const Formed := preload("res://scripts/visual/formed.gd")
const BENCH_ID := "33d93fbd6ba4207fe37cf534cdd94b8c"
const CABINET_ID := "7fed36cef6807bf57499cc4039c6eeab"
const TOP := Basis(Vector3.RIGHT, -PI/2)
const SIDE := Basis(Vector3.UP, PI/2)

static func model(record: Dictionary) -> String:
	if record.type == "workbench" and record.get("id") == BENCH_ID:
		return "bench"
	if record.type == "storage_cabinet" and record.get("id") == CABINET_ID:
		return "cabinet"
	return ""

# Metric flanged hex heads. The shallow rolled washer contrasts with the flats.
static func _stud(s: Formed, at: Vector3, axis: Vector3, radius := 0.009) -> void:
	s.tube(at, at+axis*radius*0.22, radius*1.32, &"graphite", 10)
	s.tube(at+axis*radius*0.22, at+axis*radius*0.80, radius, &"machined", 6)

# Marks are separate from the structural mesh so the review fixture can
# compare unprinted enamel with the finished part in exactly the same pose.
static func _print(part: Node3D, at: Vector3, caption: String, height: float, color := Color("273534")) -> void:
	var ink := Label3D.new()
	ink.name = "Print"
	ink.text = caption
	ink.font_size = 64
	ink.pixel_size = height/64.0
	ink.shaded = true
	ink.outline_size = 0
	ink.double_sided = false
	ink.rotation.y = PI
	ink.position = at
	ink.modulate = color
	part.add_child(ink)

# A single tapered scrape across a contact edge. Endpoints remain local to
# the part, so opening a door or moving a bench cannot slide the marks.
static func _scrape(s: Formed, a: Vector3, b: Vector3, width: Vector3, key := &"machined") -> void:
	s._face(key,PackedVector3Array([a,b,b.lerp(a,0.14)+width*0.45,a.lerp(b,0.19)+width]),
		Vector3.UP if width.z != 0 else Vector3.FORWARD)

static func cabinet(parent: Node3D) -> void:
	if not Formed.mounted(parent, "FoldedCarcass", "stores"):
		var s := Formed.new()
		# Folded return along the front edge, with an inset web and back pan.
		s.shell(Vector3(0,0.79,0.259), Vector3(1.084,1.576,0.019), &"teal", 0.025,0.003)
		for side: float in [-1,1]:
			s.shell(Vector3(side*0.535,0.79,0), Vector3(0.524,1.57,0.014), &"teal",0.025,0.003,SIDE)
			s.shell(Vector3(side*0.543,0.79,0), Vector3(0.418,1.399,0.010), &"service_green",0.043,0.003,SIDE)
			s.shell(Vector3(side*0.546,0.79,0), Vector3(0.403,1.384,0.008), &"teal",0.039,0.002,SIDE)
			for z: float in [-0.24,0.24]:
				s.shell(Vector3(side*0.539,0.79,z),Vector3(0.049,1.58,0.022),&"service_green",0.012,0.004,SIDE)
				for y: float in [0.115,0.79,1.465]:
					_stud(s,Vector3(side*0.55,y,z),Vector3.RIGHT*side,0.006)
			# The face return closes the gap between the stile and the hinge axis.
			s.shell(Vector3(side*0.526,0.799,-0.259),Vector3(0.038,1.49,0.024),&"teal",0.004,0.001,Basis.IDENTITY,2)
		for y: float in [0.025,0.39,0.68,0.987]:
			var h := 1.58*y
			s.shell(Vector3(0,h+0.01596,0),Vector3(1.056,0.4914,0.006),&"machined",0.009,0.001,TOP,2)
			for z: float in [-0.239,0.239]:
				s.shell(Vector3(0,h-0.003,z),Vector3(1.054,0.0319,0.013),&"graphite",0.002,0.001,Basis.IDENTITY,2)
				s.block(Vector3(0,h-0.015,signf(z)*0.229),Vector3(1.053,0.007,0.015),&"graphite")
		# Recessed kick and the lid wrap stop short of the moving leaves.
		s.shell(Vector3(0,0.023,-0.009),Vector3(1.075,0.508,0.046),&"graphite",0.018,0.004,TOP)
		s.shell(Vector3(0,0.046,-0.259),Vector3(1.093,0.038,0.026),&"teal",0.009,0.003,Basis.IDENTITY,3)
		s.shell(Vector3(0,1.559,-0.257),Vector3(1.094,0.042,0.031),&"teal",0.009,0.003,Basis.IDENTITY,3)
		s.fit(parent,"FoldedCarcass","stores")
	var frame := parent.get_node("FoldedCarcass") as MeshInstance3D
	frame.scale = Vector3.ONE / LayoutCatalog.definition("storage_cabinet").size
	var wear := Formed.new()
	for y: float in [0.39,0.68]:
		var contact := Vector3((y-0.5)*1.48,1.58*y+0.008,-0.246)
		_scrape(wear,contact,contact+Vector3(0.081,0.004,0),Vector3.UP*0.003)
		_scrape(wear,contact-Vector3.RIGHT*0.035,contact-Vector3.RIGHT*0.009,Vector3.UP*0.002)
	wear.fit(frame,"ShelfWear").set_meta(&"finish_only",true)

# Shallow brake-formed vent bank. Each louvre bridges an actual slot with a
# folded rain lip and returns, with the back of the pan visible through the gap.
static func _vent(s: Formed, at: Vector3) -> void:
	s.shell(at,Vector3(0.331,0.168,0.005),&"graphite",0.016,0.001,Basis.IDENTITY,2)
	var profile := [Vector2(-0.013,-0.001),Vector2(-0.013,-0.005),Vector2(-0.003,-0.005),
		Vector2(0.009,0.007),Vector2(0.009,0.010),Vector2(0.005,0.010),Vector2(-0.005,-0.001)]
	for i in 5:
		s.panel(profile,0.303,at+Vector3(0,0.059-0.029*i,-0.011),&"teal",SIDE)

static func door(parent: Node3D, dimensions: Vector3, side: float) -> void:
	var pull := Vector3(side*0.152,0.024,-0.028)
	var card := Vector3(-side*0.062,0.535,-0.025)
	var name := "leaf_left" if side > 0 else "leaf_right"
	if not Formed.mounted(parent, "StampedDoor", name):
		var s := Formed.new()
		# The hinge axis, center of the strike and interior cam all use the same
		# handed slab coordinates, including after an operator resize.
		s.shell(Vector3(0,0,0.002),Vector3(0.4983,1.45834,0.0203),&"service_green",0.027,0.004)
		s.shell(Vector3(0,0,-0.008),Vector3(0.484,1.445,0.008),&"teal",0.024,0.002)
		s.block(Vector3(side*0.254,0,0.006),Vector3(0.015,1.412,0.011),&"graphite")
		# A raised pressed skin terminates at a separate, vented service apron.
		s.shell(Vector3(0,0.103,-0.014),Vector3(0.438,1.179,0.010),&"graphite",0.038,0.002)
		s.shell(Vector3(0,0.103,-0.016),Vector3(0.431,1.172,0.016),&"cream",0.035,0.005)
		for x: float in [-0.172,0.172]:
			s.shell(Vector3(x,0.022,-0.023),Vector3(0.032,0.812,0.012),&"cream",0.015,0.005)
		_vent(s, Vector3(0,-0.603,-0.013))
		for y: float in [-0.522,0,0.522]:
			var p := Vector3(-side*0.24915,y,0)
			s.shell(p+Vector3(side*0.021,0,-0.008),Vector3(0.045,0.071,0.012),&"graphite",0.003,0.001,Basis.IDENTITY,2)
			s.rod(p-Vector3.UP*0.072,p+Vector3.UP*0.072,0.008,&"graphite",0.0,12)
			for h: float in [-0.044,0,0.044]:
				s.rod(p+Vector3.UP*(h-0.021),p+Vector3.UP*(h+0.021),0.012,&"machined",0.0,16)
			for h: float in [-0.020,0.020]:
				_stud(s,p+Vector3(side*0.030,h,-0.014),Vector3.FORWARD,0.005)
		# Recessed paddle cassette. Raised sides leave a working finger pocket.
		s.shell(pull,Vector3(0.102,0.278,0.012),&"machined",0.026,0.002)
		s.shell(pull+Vector3(0,0,-0.007),Vector3(0.092,0.268,0.010),&"graphite",0.021,0.002)
		for x: float in [-0.037,0.037]:
			s.shell(pull+Vector3(x,0.011,-0.019),Vector3(0.016,0.190,0.028),&"graphite",0.008,0.003,Basis.IDENTITY,3)
		s.shell(pull+Vector3(0,0.016,-0.034),Vector3(0.088,0.067,0.016),&"yellow",0.011,0.003,Basis.IDENTITY,3)
		s.rod(pull+Vector3(-0.049,0.040,-0.026),pull+Vector3(0.049,0.040,-0.026),0.008,&"machined",0.0,16)
		var lock := pull+Vector3(0,-0.100,-0.010)
		s.rod(lock,lock+Vector3.FORWARD*0.009,0.015,&"machined",0.001,20)
		s.block(lock+Vector3(0,0,-0.010),Vector3(0.004,0.019,0.002),&"graphite")
		# Captive inventory card and the original handed strip code.
		s.shell(card,Vector3(0.212,0.085,0.009),&"graphite",0.007,0.001,Basis.IDENTITY,2)
		s.block(card+Vector3(0,0,-0.005),Vector3(0.187,0.069,0.002),&"ivory")
		for y: float in [-0.036,0.036]:
			s.block(card+Vector3(0,y,-0.005),Vector3(0.200,0.010,0.008),&"machined")
		for i in (3 if side > 0 else 2):
			s.block(card+Vector3(0.074-i*0.016,0,-0.007),Vector3(0.012,0.040,0.002),&"graphite")
		var rod := Vector3(side*0.183,0,0.020)
		s.rod(rod-Vector3.UP*0.697,rod+Vector3.UP*0.697,0.005,&"machined",0.0,12)
		for y: float in [-0.513,0,0.513]:
			s.shell(rod+Vector3(0,y,0),Vector3(0.050,0.038,0.020),&"graphite",0.003,0.001,Basis.IDENTITY,2)
		s.shell(Vector3(-side*0.121,0,0.017),Vector3(0.053,1.354,0.014),&"teal",0.019,0.002,Basis.IDENTITY,2)
		s.fit(parent,"StampedDoor",name)
	var leaf := parent.get_node("StampedDoor") as MeshInstance3D
	leaf.scale = dimensions / (LayoutCatalog.definition("storage_cabinet").size * Vector3(0.453,0.923,0.045))
	_print(leaf,card+Vector3(-0.030,0,-0.007),"C / 03" if side > 0 else "C / 02",0.030)
	_print(leaf,pull+Vector3(0,0.015,-0.043),"LIFT",0.021)
	_print(leaf,Vector3(-side*0.035,0.327,-0.025),"03" if side > 0 else "02",0.123,Color("477066"))
	_print(leaf,Vector3(-side*0.035,0.248,-0.025),"STORES",0.031)
	var wear := Formed.new()
	var edge := pull+Vector3(-0.034,-0.013,-0.0425)
	_scrape(wear,edge,edge+Vector3(0.046,0.001,0),Vector3.UP*0.003)
	_scrape(wear,edge+Vector3.RIGHT*0.051,edge+Vector3.RIGHT*0.065,Vector3.UP*0.002)
	for i in 3:
		var start := pull+Vector3(-0.012+i*0.008,-0.120,-0.0125)
		_scrape(wear,start,start+Vector3(0.009,-0.007,0),Vector3.UP*0.001)
	wear.fit(leaf,"LatchWear").set_meta(&"finish_only",true)

static func _column(s: Formed, x: float, z: float) -> void:
	var foot := Vector3(x,0,z)
	s.turn(foot,foot+Vector3.UP,[Vector2(0,0.038),Vector2(0.002,0.042),
		Vector2(0.016,0.042),Vector2(0.018,0.039)],&"graphite",24)
	s.turn(foot,foot+Vector3.UP,[Vector2(0.018,0.037),Vector2(0.021,0.037),
		Vector2(0.032,0.022),Vector2(0.032,0.012),Vector2(0.074,0.012)],&"machined",24)
	s.tube(foot+Vector3.UP*0.050,foot+Vector3.UP*0.065,0.023,&"graphite",6)
	s.shell(foot+Vector3.UP*0.074,Vector3(0.130,0.084,0.018),&"machined",0.012,0.002,TOP,2)
	# Lipped channel with the open side facing the centerline. The cheek
	# returns capture the removable shelf bracket and rail end.
	var section := [
		Vector2(-0.057,0.031),Vector2(-0.052,0.036),Vector2(0.052,0.036),
		Vector2(0.057,0.031),Vector2(0.057,-0.031),Vector2(0.052,-0.036),
		Vector2(0.031,-0.036),Vector2(0.031,-0.031),Vector2(0.050,-0.031),
		Vector2(0.052,-0.029),Vector2(0.052,0.029),Vector2(0.050,0.031),
		Vector2(-0.050,0.031),Vector2(-0.052,0.029),Vector2(-0.052,-0.029),
		Vector2(-0.050,-0.031),Vector2(-0.031,-0.031),Vector2(-0.031,-0.036),
		Vector2(-0.052,-0.036),Vector2(-0.057,-0.031)]
	section.reverse()
	var end := signf(z)
	s.panel(section,0.763,foot+Vector3.UP*0.4645,&"teal",Basis(Vector3.RIGHT,end*PI/2))
	s.shell(foot+Vector3(0,0.420,end*0.035),Vector3(0.055,0.549,0.012),&"service_green",0.026,0.004)
	for y: float in [0.120,0.804]:
		for dx: float in [-0.029,0.029]:
			_stud(s,foot+Vector3(dx,y,end*0.036),Vector3.BACK*end)
	# A brake-folded corner gusset with an open center. The short return
	# along its diagonal edge gives the thin plate its out-of-plane stiffness.
	var inset := -signf(x)
	var base := foot+Vector3(0,0.832,end*0.036)
	var rim := [Vector2(-0.022,0),Vector2(-0.022,-0.158),Vector2(0.032,-0.158),
		Vector2(0.162,-0.028),Vector2(0.162,0),Vector2(0.063,0),Vector2(0.063,-0.022),
		Vector2(0.119,-0.022),Vector2(0.039,-0.102),Vector2(0.032,-0.102),Vector2(0.032,0)]
	for i in rim.size():
		rim[i].x *= inset
	if inset < 0:
		rim.reverse()
	s.panel(rim,0.010,base,&"teal")
	s.shell(base+Vector3(inset*0.097,-0.093,-end*0.010),Vector3(0.184,0.008,0.031),&"teal",0.002,0.001,Basis(Vector3.BACK,inset*PI/4),2)
	for y: float in [-0.030,-0.132]:
		_stud(s,base+Vector3(0,y,end*0.005),Vector3.BACK*end)

static func bench(parent: Node3D) -> void:
	if not Formed.mounted(parent, "ChannelFrame", "bench"):
		var s := Formed.new()
		# Contact plane y=940 mm. The replaceable work pad sits flush in the
		# rolled perimeter. The narrow steel rail is clear of the work area.
		s.shell(Vector3(0,0.876,0),Vector3(1.826,0.762,0.060),&"graphite",0.033,0.005,TOP)
		s.shell(Vector3(0,0.9185,0),Vector3(1.85,0.78,0.025),&"machined",0.040,0.004,TOP)
		s.shell(Vector3(0,0.934,0),Vector3(1.714,0.694,0.012),&"service_green",0.026,0.002,TOP)
		for side: float in [-1,1]:
			s.shell(Vector3(0,0.935,side*0.368),Vector3(1.708,0.039,0.010),&"machined",0.012,0.001,TOP)
			s.shell(Vector3(side*0.890,0.935,0),Vector3(0.063,0.77,0.010),&"machined",0.028,0.001,TOP)
		# End cheeks wrap around both ends of the clamping rail.
		for side: float in [-1,1]:
			s.shell(Vector3(side*0.880,0.877,0),Vector3(0.088,0.777,0.064),&"yellow",0.035,0.006,TOP)
			s.shell(Vector3(side*0.924,0.877,0),Vector3(0.534,0.034,0.002),&"graphite",0.015,0.0008,SIDE)
			for z: float in [-0.291,0.291]:
				_stud(s,Vector3(side*0.924,0.877,z),Vector3.RIGHT*side)
			# Continuous channel with an undercut behind each clamping lip.
			for y: float in [0.856,0.896]:
				s.block(Vector3(0,y,side*0.385),Vector3(1.683,0.012,0.008),&"teal")
				s.block(Vector3(0,lerpf(y,0.876,0.36),side*0.388),Vector3(1.683,0.011,0.004),&"teal")
			for x: float in [-0.795,0.795]:
				s.block(Vector3(x,0.876,side*0.384),Vector3(0.077,0.034,0.008),&"teal")
				_stud(s,Vector3(x,0.876,side*0.388),Vector3.BACK*side)
			# Open-ended pressed rails under the work surface.
			s.shell(Vector3(0,0.8084,side*0.295),Vector3(1.665,0.0752,0.008),&"service_green",0.002,0.001,Basis.IDENTITY,2)
			for y: float in [0.774,0.843]:
				s.shell(Vector3(0,y,side*0.2808),Vector3(1.665,0.006,0.03744),&"teal",0.002,0.001,Basis.IDENTITY,2)
			for end: float in [-1,1]:
				_column(s,0.777*side,0.3198*end)
			# End crossheads capture the four channel legs. Their edges are
			# hemmed back on both sides with a visible seam under the top.
			for y: float in [0.225,0.796]:
				s.shell(Vector3(side*0.820,y,0),Vector3(0.654,0.074,0.026),&"teal",0.017,0.003,SIDE,3)
				s.shell(Vector3(side*0.833,y,0),Vector3(0.452,0.034,0.006),&"service_green",0.016,0.002,SIDE,3)
				for z: float in [-0.273,0.273]:
					_stud(s,Vector3(side*0.833,y,z),Vector3.RIGHT*side)
		# Return-fold shelf pan meets the existing lower contact plane.
		s.shell(Vector3(0,0.26584,0.0312),Vector3(1.6465,0.5382,0.006),&"slate",0.013,0.001,TOP)
		for end: float in [-1,1]:
			s.shell(Vector3(0,0.241,0.0312+end*0.266),Vector3(1.642,0.044,0.006),&"teal",0.002,0.001,Basis.IDENTITY,2)
			s.block(Vector3(0,0.222,0.0312+end*0.25),Vector3(1.642,0.005,0.031),&"graphite")
		for x: float in [-0.54,0,0.54]:
			s.shell(Vector3(x,0.246,0.0312),Vector3(0.041,0.034,0.496),&"slate",0.004,0.001,Basis.IDENTITY,2)
		s.fit(parent,"ChannelFrame","bench")
	var frame := parent.get_node("ChannelFrame") as MeshInstance3D
	frame.scale = Vector3.ONE / LayoutCatalog.definition("workbench").size
	var marks := Formed.new()
	# A guide every 10 mm, indexed every 100 mm. Print on the front rail
	# instead of raising the datum under flat stock.
	for i in 151:
		var length := 0.022 if i%10 == 0 else (0.015 if i%5 == 0 else 0.009)
		var x := 0.75-i*0.01
		var dx := 0.001 if i%10 == 0 else 0.0005
		var z := -0.383+length
		marks._face(&"graphite",PackedVector3Array([
			Vector3(x-dx,0.9404,-0.383),Vector3(x+dx,0.9404,-0.383),
			Vector3(x+dx,0.9404,z),Vector3(x-dx,0.9404,z)]),Vector3.UP)
	# Gouges at the operator side and at one stop on the clamping lip.
	for p: Vector3 in [Vector3(0.337,0.9404,-0.312),Vector3(-0.526,0.9404,-0.284)]:
		_scrape(marks,p,p+Vector3(0.095,0,0.074),Vector3.BACK*0.0024,&"slate")
		_scrape(marks,p+Vector3.RIGHT*0.007,p+Vector3(0.046,0,0.030),Vector3.BACK*0.0018,&"slate")
	for x: float in [-0.57,0.32,0.381]:
		var a := Vector3(x,0.884,-0.3904)
		_scrape(marks,a,a+Vector3(0.046,0.002,0),Vector3.UP*0.003)
	var rule := marks.fit(frame,"RailPrintAndWear")
	rule.set_meta(&"finish_only",true)
	rule.set_meta(&"calibrated",true)
	_print(frame,Vector3(0.421,0.808,-0.300),"WB / 01     ASSEMBLY",0.034,Color("e6e0c8"))
	_print(rule,Vector3(-0.456,0.808,-0.300),"RULE    1500 mm",0.029,Color("e6e0c8"))
