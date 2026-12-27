extends RefCounted
## Attachments run along +Y from the elbow and terminate at the same
## physical tool datum as the standard AW-2 palm. All sizes are metres.
const Formed := preload("res://scripts/visual/formed.gd")
const U := Vector3.UP
const Z := Vector3.BACK
const X := Vector3.RIGHT
const TOP := Basis(Vector3.RIGHT,-PI*.5)
const TINT := {"MA-1":&"red","TA-1":&"yellow","RA-1":&"service_green","GA-1":&"slate","PA-1":&"teal"}

static func _box(part: Node3D,at: Vector3,size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position = at
	part.add_child(shape)

static func fairlead(body: VehicleModule,hand: int) -> Marker3D:
	var eye := Marker3D.new()
	eye.name = "Fairlead"
	eye.position = Vector3(.090*hand,.105,.04)
	body.add_child(eye)
	var hoist := Marker3D.new()
	hoist.name = "HoistExit"
	hoist.position = Vector3(.148*hand,.105,-.030)
	body.add_child(hoist)
	var drum := Vector3(.078*hand,.105,-.027)
	body.collider(drum,Vector3(.090,.082,.089))
	body.collider(hoist.position-X*hand*.012,Vector3(.041,.050,.062))
	var key := "ga_drum_%d" % hand
	if MachineSkin.cached(body,"CableDrum",key): return eye
	var s := Formed.new()
	s.shell(drum-X*.036*hand,Vector3(.088,.077,.088),&"graphite",.016,.004)
	s.rod(drum-U*.052,drum+U*.052,.025,&"machined",.002)
	for i in 14:
		s.ring(drum+U*(i-6.5)*.0046,U,.038,.0024,&"galvanized",32,8)
	for face: float in [-1.,1.]:
		var side := U*face
		s.rod(drum+side*.032,drum+side*.040,.048,&"yellow",.002)
		s.rod(drum+side*.040,drum+side*.047,.041,&"slate",.002)
		s.rod(drum+side*.046,drum+side*.052,.019,&"cast",.002)
		s.rod(drum+side*.051,drum+side*.056,.011,&"yellow",.001,8)
		for i in 6:
			var at := drum+side*.046+X.rotated(U,i*PI/3)*.031
			s.rod(at,at+side*.003,.004,&"stainless",.0005,6)
		s.rod(drum+side*.035,eye.position+side*.021,.007,&"cast",.001)
	s.ring(eye.position,Z,.018,.006,&"machined",28,12)
	# A pair of cheek plates carries the separate lifting-line sheave.
	var upper := hoist.position-X*hand*.014-Z*.011
	for face: float in [-1.,1.]:
		var a := upper+U*face*.018
		s.rod(drum+U*face*.029,a,.009,&"cast",.001)
		s.rod(a,a+U*face*.007,.012,&"machined",.001,10)
		s.rod(a+U*face*.007,a+U*face*.011,.006,&"graphite",.001,6)
	s.rod(upper-U*.014,upper+U*.014,.016,&"cast",.002)
	s.ring(upper+U*.009,U,.016,.003,&"yellow",24,8)
	s.ring(upper-U*.009,U,.016,.003,&"yellow",24,8)
	s.ring(hoist.position,X,.014,.004,&"machined",24,8)
	s.fit(body,"CableDrum",key)
	return eye

static func sleeves(shaft: Node3D) -> Array[Node3D]:
	var layers: Array[Node3D] = []
	for i in 3:
		var key := "ReachSleeve%d" % i
		if not MachineSkin.cached(shaft,key,key):
			var s := Formed.new()
			var r := .030-.006*i
			s.rod(U*.032,U*.250,r,&"stainless",.002,24)
			s.rod(U*.232,U*.247,r+.004,&"cast",.002)
			s.rod(U*.245,U*.254,r+.002,&"yellow",.001)
			s.rod(U*.252,U*.264,r,&"graphite",.001)
			s.fit(shaft,key,key)
		layers.append(shaft.get_child(-1))
	return layers

## The rotary elbow and wrist share a bearing pattern. Outboard covers
## face -Z in both shoulder frames. Asymmetric piping follows the hand.
static func _bearing(s: Formed,axis: Vector3,r: float,paint: StringName) -> void:
	s.rod(-axis*r,axis*r,r,&"graphite",.004)
	for face: float in [-1.,1.]:
		var a := axis*face*r
		s.rod(a*.96,a*1.08,r*.89,&"machined",.002)
		s.rod(a*1.06,a*1.15,r*.73,paint,.002)
		s.rod(a*1.14,a*1.19,r*.34,&"cast",.001,12)
		s.rod(a*1.18,a*1.22,r*.18,&"stainless",.0005,6)
		for i in 4:
			var bolt := a*1.14+U.rotated(axis,(2*i+1)*PI/4.)*r*.535
			s.rod(bolt,bolt+a*.065,r*.083,&"graphite",.0005,6)

static func forearm(shaft: Node3D,family: String,hand: int) -> void:
	var key := "Spar_%s_%d" % [family,hand]
	if MachineSkin.cached(shaft,"Forearm",key): return
	var s := Formed.new()
	var paint: StringName = TINT[family]
	_bearing(s,Z,.042,paint)
	s.rod(U*.020,U*.067,.037,&"cast",.004)
	s.rod(U*.043,U*.064,.044,&"machined",.002)
	var flank := X*hand
	match family:
		"PA-1":
			# Long exposed micrometer screw on paired linear bearings.
			for side: float in [-1.,1.]:
				var rail := X*side*.026
				s.rod(U*.054+rail,U*.226+rail,.008,&"stainless",.001,12)
			s.rod(U*.056,U*.242,.013,&"graphite",.002)
			for mark in 16:
				s.ring(U*(.110+.006*mark),U,.013,.0016,&"machined",16,6)
			s.shell(U*.079,Vector3(.084,.056,.053),&"ivory",.014,.004,TOP)
			s.shell(U*.211,Vector3(.081,.044,.023),paint,.010,.003,TOP)
			s.rod(U*.220,U*.252,.025,&"cast",.002)
			for i in 8:
				s.block(Vector3((i-3.5)*.008,.090,-.028),Vector3(.002,.006 if i%2 else .013,.002),&"graphite")
		"RA-1":
			s.rod(U*.050,U*.211,.044,paint,.004)
			s.rod(U*.078,U*.186,.045,&"ivory",.003)
			s.rod(U*.190,U*.226,.046,&"graphite",.002)
			s.rod(U*.217,U*.226,.047,&"yellow",.001,16)
			s.rod(U*.226,U*.232,.039,&"machined",.001)
			for i in 4:
				var rail := X.rotated(U,PI*.25+i*PI*.5)*.043
				s.rod(rail+U*.060,rail+U*.203,.005,&"slate",.001,10)
		"MA-1":
			# Insulated leads emerge behind the stator cover.
			s.rod(U*.055,U*.234,.040,&"graphite",.003)
			s.rod(U*.071,U*.117,.044,&"ivory",.004)
			for fin in 6:
				s.rod(U*(.126+fin*.012),U*(.132+fin*.012),.046,&"cast",.001,18)
			s.rod(U*.204,U*.230,.045,paint,.003)
			for face: float in [-1.,1.]:
				var line := flank*.023*face
				s.sweep([U*.082+line,U*.092+line-Z*.041,U*.112+line-Z*.048,
					U*.206+line-Z*.048,U*.231+line-Z*.034,U*.235+line],.005,paint if face>0 else &"rubber")
		"TA-1":
			s.shell(U*.130,Vector3(.081,.083,.157),&"ivory",.024,.006,TOP)
			s.shell(U*.186,Vector3(.082,.085,.034),paint,.020,.003,TOP)
			s.rod(U*.204,U*.237,.036,&"slate",.003)
			for side: float in [-1.,1.]:
				for i in 6:
					s.round_box(Vector3(0,.086+.012*i,side*.042),Vector3(.051,.006,.004),&"graphite",.002)
			s.round_box(U*.126+flank*.041,Vector3(.014,.099,.039),paint,.005)
		"GA-1":
			s.shell(U*.129,Vector3(.070,.076,.157),paint,.021,.007,TOP)
			for side: float in [-1.,1.]:
				var rail := X*side*.033
				s.rod(rail+U*.057,rail+U*.218,.011,&"cast",.002,12)
				s.rod(rail+U*.145,rail+U*.170,.012,&"yellow",.001,12)
			s.rod(U*.207,U*.234,.039,&"machined",.003)
			s.shell(U*.133-Z*.036,Vector3(.052,.106,.014),&"ivory",.012,.003)
			for i in 3:
				s.round_box(Vector3(0,.109+i*.022,-.044),Vector3(.035,.011,.004),&"slate",.002)
	if family!="RA-1":
		s.rod(U*.229,U*.264,.027,&"stainless",.002)
		s.rod(U*.232,U*.245,.031,&"graphite",.002)
		s.rod(U*.243,U*.248,.031,paint,.001)
	s.fit(shaft,"Forearm",key)

static func endpoint(wrist: Node3D,family: String,hand: int) -> void:
	_box(wrist,U*.029,Vector3(.063,.073,.070))
	match family:
		"PA-1","RA-1":
			var opening := .022 if family=="PA-1" else .038
			_box(wrist,U*.074,Vector3(opening*2.+.043,.023,.040))
			for side: float in [-1.,1.]:
				_box(wrist,U*.110+X*side*opening,Vector3(.016,.067,.026))
		"GA-1": _box(wrist,U*.098,Vector3(.078,.074,.064))
		"TA-1": _box(wrist,U*.096,Vector3(.074,.075,.074))
		"MA-1": _box(wrist,U*.095,Vector3(.106,.076,.106))
	var key := "Tool_%s_%d" % [family,hand]
	if MachineSkin.cached(wrist,"Tool",key): return
	var s := Formed.new()
	var paint: StringName = TINT[family]
	_bearing(s,Z,.030,paint)
	s.rod(U*.016,U*.068,.023,&"cast",.003)
	s.rod(U*.035,U*.054,.030,&"machined",.002)
	s.rod(U*.045,U*.053,.031,paint,.001)
	match family:
		"PA-1","RA-1": _grip(s,paint,family=="PA-1")
		"MA-1":
			s.rod(U*.057,U*.079,.040,&"graphite",.004)
			s.rod(U*.067,U*.119,.053,paint,.006)
			s.rod(U*.094,U*.103,.054,&"ivory",.001)
			s.rod(U*.116,U*.1326,.052,&"machined",.002)
			s.ring(U*.131,U,.035,.003,&"graphite",32,8)
			s.ring(U*.132,U,.027,.001,&"cast",32,8)
			for i in 6:
				var pin := X.rotated(U,i*PI/3)*.044
				s.rod(U*.130+pin,U*.1328+pin,.0036,&"graphite",.0006,6)
		"TA-1":
			s.rod(U*.055,U*.103,.035,&"graphite",.004)
			s.rod(U*.063,U*.086,.040,paint,.003,12)
			s.rod(U*.097,U*.116,.033,&"stainless",.001,12)
			s.rod(U*.114,U*.120,.026,&"graphite",.001)
			for i in 3:
				var axis := Basis(U,TAU*i/3)
				s.round_box(U*.115+axis.x*.028,Vector3(.012,.036,.021),&"cast",.002,axis)
				s.round_box(U*.129+axis.x*.024,Vector3(.014,.007,.018),paint,.001,axis)
				for sign_z: float in [-1.,1.]:
					var pin := axis*Vector3(.011,.117,.005*sign_z)
					s.rod(pin,pin+U*.010,.003,&"yellow",.0006,10)
		"GA-1":
			# Grapple jaw retained in its tow clevis.
			s.shell(U*.075,Vector3(.064,.042,.052),paint,.012,.004)
			for side: float in [-1.,1.]:
				var v := X*side
				s.rod(U*.078+v*.021,U*.111+v*.027,.010,&"cast",.002)
				s.rod(U*.110+v*.027,U*.130+v*.010,.010,&"yellow",.002)
				var pin := U*.108+v*.027
				s.rod(pin-Z*.014,pin+Z*.014,.012,&"machined",.001,12)
				s.rod(pin-Z*.017,pin+Z*.017,.006,&"graphite",.001,6)
	s.fit(wrist,"Tool",key)

static func _grip(s: Formed,paint: StringName,fine: bool) -> void:
	var opening := .022 if fine else .038
	var span := opening+.020
	s.shell(U*.072,Vector3(2.*span,.028,.038),paint,.008,.003)
	for face: float in [-1.,1.]:
		var strip := Z*face*.019
		s.round_box(U*.073+strip,Vector3(2.*span-.008,.009,.004),&"graphite",.002)
		s.rod(-X*(span-.004)+U*.074+strip,X*(span-.004)+U*.074+strip,.002,&"stainless",.0005,8)
	for side: float in [-1.,1.]:
		var p := X*side*opening
		s.round_box(U*.083+p,Vector3(.026,.023,.046),&"machined",.003)
		s.rod(U*.086+p-Z*.025,U*.086+p+Z*.025,.005,&"graphite",.0005,6)
		if fine:
			s.rod(U*.092+p,U*.137+p*.74,.005,&"stainless",.001,10)
			s.round_box(U*.134+p*.67,Vector3(.008,.016,.015),&"graphite",.002)
		else:
			s.shell(U*.116+p,Vector3(.013,.057,.033),&"cast",.005,.002)
			s.shell(U*.130+p*.79,Vector3(.007,.031,.036),&"rubber",.002,.001)

static func spring_shin(shaft: Node3D,side: int) -> void:
	var key := "SpringShin%d" % side
	if not MachineSkin.cached(shaft,"SpringShin",key):
		var s := Formed.new()
		_bearing(s,X,.052,&"slate")
		s.rod(U*.014,U*.364,.025,&"stainless",.004)
		s.rod(U*.041,U*.078,.045,&"cast",.004)
		s.rod(U*.042,U*.050,.046,&"yellow",.001)
		s.rod(U*.253,U*.380,.032,&"slate",.004)
		s.rod(U*.331,U*.381,.041,&"ivory",.004)
		s.rod(U*.372,U*.408,.031,&"machined",.003)
		for sign_x: float in [-1.,1.]:
			var rail := X*sign_x
			s.rod(U*.066+rail*.038,U*.358+rail*.030,.006,&"machined",.001,12)
		var guide := Z*.043+X*side*.020
		s.rod(U*.078+guide,U*.353+guide,.009,&"stainless",.002,16)
		s.rod(U*.218+guide,U*.348+guide,.015,&"cast",.002,16)
		s.rod(U*.210+guide,U*.229+guide,.016,&"yellow",.001,16)
		for mark in [.065,.350]:
			s.round_box(U*mark+guide*.66,Vector3(.052,.026,.061),&"graphite",.006)
		s.fit(shaft,"SpringShin",key)
	if not MachineSkin.cached(shaft,"Accumulator","LD2Coil"):
		var s := Formed.new()
		var points := []
		for i in 193:
			var t := i/192.
			points.append(X.rotated(U,TAU*t*9.)*.041+U*t*.227)
		s.sweep(points,.007,&"yellow",10)
		s.fit(shaft,"Accumulator","LD2Coil")
	shaft.get_node("Accumulator").position.y = .077
	if not MachineSkin.cached(shaft,"Follower","LD2Follower"):
		var s := Formed.new()
		s.rod(-U*.001,U*.017,.048,&"cast",.004)
		s.rod(U*.016,U*.026,.043,&"yellow",.002)
		s.fit(shaft,"Follower","LD2Follower")
	shaft.get_node("Follower").position.y = .304
