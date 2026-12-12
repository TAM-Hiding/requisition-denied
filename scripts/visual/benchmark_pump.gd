extends RefCounted
## P-2. All coordinates relative to the driven shaft. The west wall carries
## both the stationary bedplate and the independently vibrating motor.
const Formed := preload("res://scripts/visual/formed.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

static func build(motor, casing) -> void:
	motor.mount.set_meta(&"benchmark_asset", "pump")
	casing.mount.set_meta(&"benchmark_asset", "pump")
	if not Formed.mounted(motor.mount, "MotorEndBell", "p2_motor"):
		var s := Formed.new()
		_motor(s)
		_intake(s)
		_terminal(s)
		_plate(s)
		s.fit(motor.mount, "MotorEndBell", "p2_motor")
	if not Formed.mounted(casing.mount, "VoluteJointAndGauge", "p2_skid"):
		var s := Formed.new()
		_skid(s)
		_guard(s)
		_volute(s)
		_gauge(s)
		s.fit(casing.mount, "VoluteJointAndGauge", "p2_skid")
	motor.lettering("M / 02    COOLANT", Vector3(-0.503,0.023,0.2435), 0.195, 0.026, Color("#f4eed5"))
	motor.lettering("3~      TEFC       S1", Vector3(-0.503,-0.023,0.2435), 0.185, 0.019, Color("#f4eed5"))
	casing.lettering("P-2", Vector3(-0.517,-0.289,0.273), 0.128, 0.035, Color("#263635"))

static func _bolt(s: Formed, at: Vector3, axis: Vector3, radius := 0.013) -> void:
	s.tube(at - axis * 0.001, at + axis * 0.003, radius * 1.27, &"graphite", 12)
	s.tube(at + axis * 0.003, at + axis * (radius * 0.8), radius, &"machined", 6)

static func _motor(s: Formed) -> void:
	# Extruded fins leave air paths from the fan shroud to the drive end.
	s.rod(-0.8*X, -0.251*X, 0.18, &"teal", 0.006, 40)
	var fin := [Vector2(-0.79,0.175),Vector2(-0.256,0.175),Vector2(-0.256,0.198),
		Vector2(-0.279,0.228),Vector2(-0.288,0.232),Vector2(-0.751,0.232),Vector2(-0.79,0.211)]
	for i in 28:
		if i in [0,1,13,14,15,27]:
			continue
		s.panel(fin, 0.011, Vector3.ZERO, &"teal", Basis(X, TAU*i/28))
	# Bell turns into the shaft seal. Tie rods sit between cooling passages.
	s.turn(Vector3.ZERO, X, [Vector2(-0.264,0.199), Vector2(-0.261,0.208),
		Vector2(-0.254,0.212), Vector2(-0.239,0.212), Vector2(-0.235,0.207),
		Vector2(-0.235,0.196), Vector2(-0.205,0.188), Vector2(-0.182,0.172),
		Vector2(-0.169,0.151), Vector2(-0.162,0.123), Vector2(-0.162,0.09),
		Vector2(-0.138,0.086)], &"teal", 40)
	s.rod(-0.141*X, 0.29*X, 0.065, &"machined", 0, 20)
	for i in 4:
		var dir := Y.rotated(X, TAU * (i + 0.5) / 4)
		var rod := dir*0.205
		s.rod(rod-0.771*X,rod-0.216*X,0.014,&"teal",0,10)
		_bolt(s,rod-0.216*X,X,0.012)
	# Hoist eye, threaded into the rib at the crown of the casting.
	var base := Vector3(-0.716,0.185,0)
	s.rod(base-0.015*Y,base+0.023*Y,0.039,&"teal",0.004,16)
	s.ring(base+0.057*Y,Z,0.039,0.012,&"machined",24,8)

static func _intake(s: Formed) -> void:
	# Spun cover with a rolled inlet lip. A dark fan is inset behind real
	# open spaces between the grille rings and their six radial welds.
	s.turn(Vector3.ZERO,X,[Vector2(-0.862,0.213),Vector2(-0.891,0.193),
		Vector2(-0.9,0.169),Vector2(-0.912,0.171),Vector2(-0.917,0.177),
		Vector2(-0.917,0.186),Vector2(-0.912,0.206),Vector2(-0.901,0.219),
		Vector2(-0.885,0.229),Vector2(-0.866,0.233),Vector2(-0.771,0.233),
		Vector2(-0.764,0.226),Vector2(-0.764,0.213)],&"cream",40,true)
	s.rod(-0.836*X,-0.779*X,0.209,&"graphite",0,36)
	for i in 8:
		var pose := Basis(X,TAU*i/8)
		s.panel([Vector2(-0.035,0.025),Vector2(0.005,0.027),Vector2(0.062,0.146),
			Vector2(0.005,0.166),Vector2(-0.03,0.116)],0.007,-0.863*X,&"slate",
			pose*Basis(Y,1.28))
	for i in 5:
		var radius := 0.056+i*0.025
		s.turn(Vector3.ZERO,X,[Vector2(-0.919,radius+0.006),Vector2(-0.909,radius+0.006),
			Vector2(-0.909,radius),Vector2(-0.919,radius)],&"slate",32,true)
	for i in 6:
		var radial := Y.rotated(X, TAU*i/6)
		s.rod(-0.921*X+radial*0.035,-0.921*X+radial*0.185,0.005,&"slate",0,8)
		_bolt(s, -0.913*X+radial*0.196, -X, 0.009)
	s.rod(-0.93*X,-0.89*X,0.043,&"teal",0.004,24)
	s.rod(-0.931*X,-0.93*X,0.029,&"cream",0,24)

static func _terminal(s: Formed) -> void:
	var horizontal := Basis(X, PI/2)
	var base := Vector3(-0.51,0.235,0)
	s.shell(base,Vector3(0.233,0.197,0.15),&"teal",0.032,0.008,horizontal)
	s.shell(base+0.065*Y,Vector3(0.247,0.206,0.017),&"graphite",0.03,0.002,horizontal)
	s.shell(base+0.08*Y,Vector3(0.255,0.215,0.024),&"cream",0.035,0.006,horizontal)
	for x in [-0.096,0.096]:
		for z in [-0.078,0.078]:
			_bolt(s,base+Vector3(x,0.092,z),Y,0.008)
	# Hex strain relief and flexible loop back to the service side.
	var gland := base+0.116*X
	s.tube(gland,gland+0.021*X,0.039,&"machined",6)
	s.rod(gland+0.021*X,gland+0.037*X,0.029,&"graphite",0,16)
	s.tube(gland+0.037*X,gland+0.056*X,0.035,&"machined",6)
	s.sweep([gland+0.056*X,gland+0.116*X,gland+Vector3(0.16,0,-0.013),
		gland+Vector3(0.19,-0.008,-0.04),gland+Vector3(0.21,-0.043,-0.097),
		gland+Vector3(0.217,-0.113,-0.192),gland+Vector3(0.218,-0.198,-0.225),
		gland+Vector3(0.218,-0.495,-0.225)],0.016,&"graphite",10)

static func _plate(s: Formed) -> void:
	# Nameplate bridges three fins, with rivets through the center rib.
	s.shell(Vector3(-0.516,0,0.236),Vector3(0.296,0.105,0.010),&"machined",0.012,0.001,Basis.IDENTITY,3)
	s.block(Vector3(-0.516,0,0.2415),Vector3(0.286,0.094,0.001),&"graphite")
	s.block(Vector3(-0.623,0,0.2425),Vector3(0.012,0.094,0.001),&"cream")
	s.block(Vector3(-0.503,0,0.2425),Vector3(0.197,0.002,0.001),&"machined")
	for x: float in [-0.646,-0.386]:
		s.rod(Vector3(x,0,0.242),Vector3(x,0,0.245),0.0055,&"machined",0.001,10)

static func _skid(s: Formed) -> void:
	s.round_box(Vector3(0,-0.29,0),Vector3(1.82,0.07,0.53),&"slate",0.008)
	s.shell(Vector3(-0.517,-0.289,0.267),Vector3(0.194,0.055,0.007),&"ivory",0.008,0.001)
	for x in [-0.597,-0.437]:
		s.tube(Vector3(x,-0.289,0.27),Vector3(x,-0.289,0.273),0.005,&"graphite",8)
	for x: float in [-0.717,-0.297,0.427]:
		var foot := Vector3(x,-0.255,0)
		s.round_box(foot+Y*0.018,Vector3(0.111,0.036,0.452),&"cast",0.007)
		s.panel([Vector2(-0.185,0.035),Vector2(0.185,0.035),Vector2(0.137,0.086),
			Vector2(0.098,0.126),Vector2(-0.098,0.126),Vector2(-0.137,0.086)],
			0.09,foot,&"cast",Basis(Y,PI/2))
		for side: float in [-1,1]:
			_bolt(s,foot+Vector3(0,0.036,side*0.196),Y,0.02)

static func _guard(s: Formed) -> void:
	# Folded, ventilated coupling guard with open slots and rolled hems.
	var edges := [-0.113,0.221]
	# Roll the curved portion between the two graphite end covers. The
	# sheet returns down the inner face, leaving an air gap over the shaft.
	var arch := PackedVector3Array()
	var normals := PackedVector3Array()
	arch.append(Z*0.113)
	normals.append(-Y)
	for i in 21:
		var ray := Z.rotated(-X, i * PI/20)
		arch.append(ray*0.113)
		normals.append(ray)
	arch.append(-Z*0.113)
	normals.append(-Y)
	arch.append(-Z*0.104)
	normals.append(-Y)
	for i in 21:
		var ray := Z.rotated(-X, (20-i) * PI/20)
		arch.append(ray*0.104)
		normals.append(-ray)
	arch.append(Z*0.104)
	normals.append(-Y)
	var left := Transform3D(Basis.IDENTITY,X*edges[0])
	var right := Transform3D(Basis.IDENTITY,X*edges[1])
	s._strip(&"yellow",left*arch,right*arch,normals,normals,0.0)
	for side: float in [-1,1]:
		var z := 0.108 * side
		s.block(Vector3(0.055,-0.016,z),Vector3(0.356,0.032,0.01),&"yellow")
		s.shell(Vector3(0.055,-0.116,z),Vector3(0.356,0.046,0.01),&"yellow",0.003,0.001,Basis.IDENTITY,2)
		s.shell(Vector3(0.055,-0.136,z+0.014*side),Vector3(0.356,0.01,0.038),&"yellow",0.003,0.001,Basis.IDENTITY,2)
		for i in 11:
			s.block(Vector3(-0.105+i*0.032,-0.0625,z),Vector3(0.018,0.061,0.01),&"yellow")
		for x: float in edges:
			s.block(Vector3(x,-0.068,z),Vector3(0.02,0.136,0.014),&"yellow")
			# Anchor the removable hood to an angle on each end of the tray.
			s.block(Vector3(x,-0.177,0.095*side),Vector3(0.03,0.156,0.009),&"graphite")
			s.block(Vector3(x,-0.249,0.119*side),Vector3(0.03,0.012,0.056),&"graphite")
			_bolt(s, Vector3(x,-0.243,0.128*side),Y,0.01)
			_bolt(s,Vector3(x,-0.119,z+0.007*side),Z*side,0.009)
	for x: float in edges:
		s.rod(x*X-0.011*X,x*X+0.011*X,0.119,&"graphite",0.003,28)
	s.turn(Vector3.ZERO,X,[Vector2(0.23,0.078),Vector2(0.245,0.089),Vector2(0.256,0.089),
		Vector2(0.259,0.145),Vector2(0.279,0.155)],&"machined",28)

static func _volute(s: Formed) -> void:
	# Radial end-suction casing with a flared vertical discharge. Keep the
	# port centerlines at (0.46, y, 0) and (x, 0, 0) to mate with the headers.
	s.turn(Vector3.ZERO,X,[Vector2(0.268,0.143),Vector2(0.276,0.171),Vector2(0.291,0.193),
		Vector2(0.316,0.212),Vector2(0.342,0.233),Vector2(0.375,0.245),
		Vector2(0.423,0.251),Vector2(0.452,0.251),Vector2(0.481,0.246),
		Vector2(0.512,0.22)],&"teal",40)
	# Perimeter joint, cover and machined gasket land.
	s.rod(X*0.484,X*0.504,0.254,&"teal",0.004,40)
	s.rod(X*0.504,X*0.512,0.252,&"graphite",0,40)
	s.turn(Vector3.ZERO,X,[Vector2(0.512,0.254),Vector2(0.531,0.254),
		Vector2(0.535,0.25),Vector2(0.535,0.208),Vector2(0.549,0.198),
		Vector2(0.555,0.186),Vector2(0.574,0.141),Vector2(0.59,0.114)],&"teal",40)
	for i in 10:
		var ray := Y.rotated(X, TAU*(i+0.5)/10)
		if i != 0 and i != 9:
			_bolt(s,0.535*X+ray*0.231,X,0.014)
			_bolt(s,0.484*X+ray*0.231,-X,0.014)
	# Casing ribs fan out from the bearing boss to the bowl.
	for i in 8:
		s.panel([Vector2(0.261,0.132), Vector2(0.447,0.132),Vector2(0.447,0.248),
			Vector2(0.381,0.262),Vector2(0.306,0.231),Vector2(0.267,0.169)],
			0.02,Vector3.ZERO,&"teal",Basis(X,TAU*(i+0.5)/8))
	_port(s, Vector3(0.46,0.295,0),Y,0.075,0.129)
	_port(s, Vector3(0.609,0,0),X,0.09,0.19)

static func _port(s: Formed, at: Vector3, axis: Vector3, bore: float, rim: float) -> void:
	s.turn(at,at+axis,[Vector2(-0.126,bore*1.65),Vector2(-0.07,bore*1.21),
		Vector2(-0.041,bore*1.16),Vector2(-0.025,bore*1.28),Vector2(-0.025,rim-0.004),
		Vector2(-0.021,rim),Vector2(-0.004,rim),Vector2(-0.004,bore*0.90),
		Vector2(-0.126,bore*0.9)],&"teal",32,true)
	s.tube(at-axis*0.004,at+axis*0.004,rim*0.95,&"graphite",32,bore*0.9)
	s.turn(at,at+axis,[Vector2(0.004,rim),Vector2(0.023,rim),Vector2(0.027,rim-0.004),
		Vector2(0.027,bore*1.25),Vector2(0.035,bore*1.12),Vector2(0.054,bore*1.05),
		Vector2(0.054,bore*0.90),Vector2(0.004,bore*0.9)],&"machined",32,true)
	for i in 8:
		var stud := at + Z.rotated(axis,TAU*(i+0.5)/8)*rim*0.826
		_bolt(s, stud+axis*0.027,axis,0.014)
		_bolt(s, stud-axis*0.025,-axis,0.014)

static func _gauge(s: Formed) -> void:
	var gauge := Vector3(0.463,0.368,0.144)
	s.rod(gauge-0.19*Y,gauge-0.06*Y,0.015,&"machined",0,12)
	s.tube(gauge-0.163*Y,gauge-0.13*Y,0.028,&"cast",6)
	s.tube(gauge-0.099*Y,gauge-0.067*Y,0.022,&"machined",6)
	s.rod(gauge-0.019*Z,gauge+0.032*Z,0.072,&"graphite",0.006,32)
	s.turn(gauge,gauge+Z,[Vector2(0.024,0.075),Vector2(0.035,0.075),
		Vector2(0.043,0.071),Vector2(0.044,0.064),Vector2(0.038,0.062),
		Vector2(0.024,0.062)],&"machined",36,true)
	var dial := gauge + 0.034 * Z
	s.rod(dial-0.004*Z,dial,0.064,&"ivory",0,36)
	for i in 25:
		var t := -2.31 + i * 4.62/24
		var tick := 0.011 if i%3 == 0 else 0.005
		var pos := dial+Y.rotated(Z,-t)*(0.059-0.5*tick)+0.0005*Z
		s.block(pos,Vector3(0.0025,tick,0.001), &"red" if i > 20 else &"graphite", Basis(Z,-t))
	s.panel([Vector2(-0.004,-0.018),Vector2(0.004,-0.018),Vector2(0,0.051)],
		0.002,dial+0.003*Z,&"red",Basis(Z,-0.74))
	s.rod(dial,dial+0.005*Z,0.006,&"graphite",0,12)
