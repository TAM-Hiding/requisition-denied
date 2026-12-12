extends RefCounted
## West bypass isolation valve. Local +X follows the header and +Z faces the
## operator. All profiles are in metres for the existing 228 mm pipe OD.
const Formed := preload("res://scripts/visual/formed.gd")
const TAG_TILT := -0.975
const X := Vector3.RIGHT
const Z := Vector3.BACK

static func install(body, pipe_radius: float) -> void:
	var valve: Node3D = body.mount
	valve.scale = Vector3.ONE * (pipe_radius / 0.114)
	valve.set_meta(&"benchmark_asset", "valve")
	if not Formed.mounted(valve, "Isolator", "west_bypass_valve"):
		var s := Formed.new()
		# The crown blends down to a narrower neck, leaving spanner clearance
		# between the casting and the inner fasteners at each pipe joint.
		s.turn(Vector3.ZERO, X, [
			Vector2(-0.137, 0.121), Vector2(-0.125, 0.121), Vector2(-0.106, 0.124),
			Vector2(-0.082, 0.136), Vector2(-0.058, 0.149), Vector2(-0.034, 0.157),
			Vector2(0, 0.16), Vector2(0.034, 0.157), Vector2(0.058, 0.149),
			Vector2(0.082, 0.136), Vector2(0.106, 0.124), Vector2(0.125, 0.121),
			Vector2(0.137, 0.121), Vector2(0.137, 0.101), Vector2(-0.137, 0.101)
		], &"service_green", 40, true)
		for axis: Vector3 in [X, -X]:
			_flange(s, axis)
		_bonnet(s)
		_handwheel(s)
		_tag(s)
		s.fit(valve, "Isolator", "west_bypass_valve")
	var text: Label3D = body.lettering("V-02", Basis(X, TAG_TILT).z * 0.1666, 0.071, 0.032, Color("#263635"), TAG_TILT)
	text.set_meta(&"finish_only", true)
	_wheel_print(valve)

static func _flange(s: Formed, axis: Vector3) -> void:
	# Opposed raised faces, compressed ring gasket and a weld-neck adapter.
	# Each turned section returns inside the bore, including the pipe ends.
	s.turn(Vector3.ZERO, axis, [
		Vector2(0.137, 0.121), Vector2(0.145, 0.122), Vector2(0.151, 0.126),
		Vector2(0.155, 0.132), Vector2(0.1564, 0.14), Vector2(0.1564, 0.184),
		Vector2(0.158, 0.187), Vector2(0.161, 0.1881), Vector2(0.174, 0.1881), Vector2(0.176, 0.1881),
		Vector2(0.179, 0.185), Vector2(0.179, 0.183), Vector2(0.179, 0.143), Vector2(0.18, 0.143),
		Vector2(0.18, 0.101), Vector2(0.137, 0.101)
	], &"service_green", 40, true)
	s.tube(axis * 0.18, axis * 0.185, 0.143, &"rubber", 40, 0.101)
	s.turn(Vector3.ZERO, axis, [
		Vector2(0.185, 0.143), Vector2(0.186, 0.143), Vector2(0.186, 0.184), Vector2(0.186, 0.186),
		Vector2(0.188, 0.1881), Vector2(0.190, 0.1881), Vector2(0.2044, 0.1881),
		Vector2(0.2064, 0.1881), Vector2(0.2084, 0.186), Vector2(0.2084, 0.184),
		Vector2(0.2084, 0.139), Vector2(0.21, 0.133), Vector2(0.214, 0.129),
		Vector2(0.238, 0.116), Vector2(0.244, 0.116), Vector2(0.247, 0.115),
		Vector2(0.249, 0.112), Vector2(0.25, 0.101),
		Vector2(0.185, 0.101)
	], &"machined", 40, true)
	# The gap shows the portion of each stud outside the gasket diameter.
	for i in 8:
		var theta := (i + 0.5) * TAU / 8
		var p := Vector3(0, cos(theta), sin(theta)) * 0.163
		s.tube(p + axis * 0.179, p + axis * 0.186, 0.009, &"graphite", 8)
		s.tube(p + axis * 0.143, p + axis * 0.1564, 0.016, &"machined", 6)
		s.tube(p + axis * 0.2084, p + axis * 0.212, 0.018, &"cast", 10)
		s.tube(p + axis * 0.212, p + axis * 0.227, 0.016, &"graphite", 6)
		s.tube(p + axis * 0.227, p + axis * 0.233, 0.009, &"machined", 8)

static func _bonnet(s: Formed) -> void:
	s.turn(Vector3.ZERO, Z, [
		Vector2(0.102, 0.100), Vector2(0.116, 0.099), Vector2(0.142, 0.088),
		Vector2(0.151, 0.089), Vector2(0.159, 0.096), Vector2(0.162, 0.098),
		Vector2(0.170, 0.098), Vector2(0.172, 0.096)
	], &"service_green")
	s.rod(Z * 0.172, Z * 0.175, 0.094, &"rubber", 0, 32)
	s.turn(Vector3.ZERO, Z, [
		Vector2(0.175, 0.096), Vector2(0.177, 0.098), Vector2(0.187, 0.098),
		Vector2(0.19, 0.097), Vector2(0.191, 0.094), Vector2(0.191, 0.062),
		Vector2(0.192, 0.055), Vector2(0.196, 0.048), Vector2(0.212, 0.038),
		Vector2(0.217, 0.037), Vector2(0.22, 0.035)
	], &"teal")
	for i in 6:
		var angle := TAU * i / 6
		var seat := Vector3(cos(angle), sin(angle), 0) * 0.078 + Z * 0.191
		s.rod(seat, seat + Z * 0.003, 0.014, &"graphite", 0, 12)
		s.tube(seat + Z * 0.003, seat + Z * 0.014, 0.011, &"machined", 6)
	# Packing nut, polished rising spindle and short exposed lead screw.
	s.tube(Z * 0.22, Z * 0.236, 0.034, &"yellow", 6)
	s.rod(Z * 0.236, Z * 0.242, 0.025, &"graphite", 0.001)
	s.rod(Z * 0.242, Z * 0.283, 0.015, &"machined")
	var thread := []
	for i in 61:
		var t := float(i) / 12
		thread.append(Vector3(0.015 * cos(t * TAU), 0.015 * sin(t * TAU), 0.245 + t * 0.006))
	s.sweep(thread, 0.0016, &"machined", 6)

static func _handwheel(s: Formed) -> void:
	var hub := Z * 0.302
	s.ring(hub, Z, 0.172, 0.0161, &"red", 56, 12)
	s.turn(Vector3.ZERO, Z, [
		Vector2(0.276, 0.033), Vector2(0.278, 0.037), Vector2(0.288, 0.041),
		Vector2(0.302, 0.041), Vector2(0.308, 0.040), Vector2(0.311, 0.037),
		Vector2(0.312, 0.033), Vector2(0.312, 0.025), Vector2(0.308, 0.025)
	], &"red")
	# The dished wheel gives knuckle clearance above the gland. Three tapered
	# arms flare outward where their cast fillets meet the boss and rim.
	for i in 3:
		var theta := TAU * i / 3 + 0.28
		var start := Z * 0.293
		var end := hub + Vector3(cos(theta), sin(theta), 0) * 0.172
		s.turn(start, end, [
			Vector2(0.029, 0.018), Vector2(0.039, 0.016), Vector2(0.05, 0.013),
			Vector2(0.071, 0.011), Vector2(0.137, 0.009), Vector2(0.15, 0.01),
			Vector2(0.158, 0.013), Vector2(0.167, 0.014)
		], &"red", 12)
	s.rod(Z * 0.308, Z * 0.314, 0.022, &"machined", 0.001)
	s.tube(Z * 0.314, Z * 0.328, 0.018, &"graphite", 6)
	s.rod(Z * 0.328, Z * 0.332, 0.009, &"machined", 0.001, 16)

static func _tag(s: Formed) -> void:
	# Screwed tag on a pad cast into the upper shoulder clear of the bonnet.
	var tilt := TAG_TILT
	var frame := Basis(X, tilt)
	var normal := frame.z
	s.shell(normal * 0.15, Vector3(0.114,0.05,0.028), &"service_green", 0.009, 0.003, frame, 3)
	s.shell(normal * 0.165, Vector3(0.106,0.042,0.002), &"yellow", 0.004, 0.0005, frame, 2)
	for side: float in [-1,1]:
		var p := normal * 0.166 + X * side * 0.045
		s.tube(p, p + normal * 0.002, 0.003, &"graphite", 8)

static func _wheel_print(valve: Node3D) -> void:
	# A counterclockwise opening arrow follows the facets of the curved rim.
	# Turn the same 56 divisions as the grip so the print stays on its skin.
	var ink := Formed.new()
	for i in range(8,16):
		var a := X.rotated(Z, TAU*i/56)
		var b := X.rotated(Z, TAU*(i+1)/56)
		var face := Z * 0.3184
		ink._face(&"ivory", PackedVector3Array([
			face + a * 0.169, face + a * 0.175, face + b * 0.175, face + b * 0.169
		]), Z)
	var head := X.rotated(Z, TAU*16/56)
	var tip := X.rotated(Z, TAU*17/56) * 0.172 + Z * 0.3184
	for side: float in [-1,1]:
		ink._face(&"ivory", PackedVector3Array([
			head * 0.172 + Z * 0.3184, head * (0.172 + side * 0.008) + Z * 0.3163, tip
		]), Z)
	var print_mesh := ink.fit(valve, "OpeningDirection", "west_bypass_print")
	print_mesh.set_meta(&"finish_only", true)
	print_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
