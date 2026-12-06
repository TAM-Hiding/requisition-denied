class_name WorkshopSkin
extends RefCounted
## Unit-envelope templates for the resizable Hall layout. Static detail shares
## meshes between machines of the same type. The original layout owns all contact.

static func lathe(parent: Node3D) -> void:
	if MachineSkin.cached(parent, "GearedEngineLathe", "engine_lathe"):
		return
	var s := MachineSkin.new()
	# The wall bay opens onto +Z. Keep the headstock on the operator's left.
	s.mirror_depth = true
	for x in [-0.354, 0.358]:
		s.casting(Vector3(x, 0.024, 0), Vector3(0.256, 0.048, 0.84), &"graphite", 0.02)
		s.casting(Vector3(x, 0.257, 0), Vector3(0.225, 0.426, 0.742), &"teal", 0.030)
		s.block(Vector3(x, 0.255, -0.375), Vector3(0.173, 0.315, 0.012), &"slate")
		for y in [0.16, 0.19, 0.22]:
			s.block(Vector3(x, y, -0.382), Vector3(0.115, 0.009, 0.007), &"graphite")
	s.casting(Vector3(0, 0.487, 0), Vector3(0.997, 0.053, 0.825), &"graphite", 0.018)
	s.casting(Vector3(0, 0.547, 0.04), Vector3(0.978, 0.096, 0.42), &"teal", 0.011)
	for z in [-0.119, 0.155]:
		s.casting(Vector3(0, 0.604, z), Vector3(0.965, 0.025, 0.070), &"machined", 0.005)
	# Apron, longitudinal leadscrew and a separate feed rod on the operator side.
	for y in [0.495, 0.543]:
		s.tube(Vector3(-0.344, y, -0.222), Vector3(0.443, y, -0.222), 0.011, &"machined", 12)
	s.casting(Vector3(-0.353, 0.774, 0.008), Vector3(0.274, 0.335, 0.548), &"teal", 0.037)
	s.casting(Vector3(-0.354, 0.936, 0.008), Vector3(0.277, 0.038, 0.554), &"slate", 0.022)
	s.block(Vector3(-0.355, 0.772, -0.268), Vector3(0.225, 0.195, 0.009), &"ivory")
	for x in [-0.409, -0.350, -0.294]:
		var boss := Vector3(x, 0.794, -0.269)
		s.tube(boss, boss+Vector3.FORWARD*0.022, 0.026, &"graphite", 20)
		s.tube(boss+Vector3.FORWARD*0.024, boss+Vector3(0.015, -0.036, -0.044), 0.005, &"machined", 8)
		s.tube(boss+Vector3(0.015, -0.036, -0.044), boss+Vector3(0.020, -0.051, -0.049), 0.009, &"red", 10)
	s.tube(Vector3(-0.228, 0.792, 0), Vector3(-0.192, 0.792, 0), 0.129, &"graphite", 28)
	s.tube(Vector3(-0.205, 0.792, 0), Vector3(-0.149, 0.792, 0), 0.115, &"machined", 28, 0.028)
	for i in 3:
		var spin := Basis(Vector3.RIGHT, TAU*i/3)
		s.block(Vector3(-0.138, 0.792, 0)+spin*Vector3(0, 0.065, 0), Vector3(0.026, 0.068, 0.026), &"cast", spin)
	s.casting(Vector3(0.018, 0.643, 0.0), Vector3(0.207, 0.060, 0.510), &"cast", 0.015)
	s.casting(Vector3(0.018, 0.704, 0.024), Vector3(0.127, 0.066, 0.286), &"machined", 0.009)
	s.casting(Vector3(-0.002, 0.758, -0.025), Vector3(0.078, 0.052, 0.137), &"graphite", 0.008)
	s.block(Vector3(-0.047, 0.772, -0.042), Vector3(0.104, 0.017, 0.022), &"machined")
	s.casting(Vector3(0.018, 0.579, -0.272), Vector3(0.176, 0.149, 0.089), &"teal", 0.012)
	flywheel(s, Vector3(0.019, 0.565, -0.340), 0.066)
	s.casting(Vector3(0.346, 0.66, 0.027), Vector3(0.208, 0.084, 0.345), &"teal", 0.014)
	s.casting(Vector3(0.348, 0.747, 0.020), Vector3(0.160, 0.132, 0.237), &"teal", 0.022)
	s.tube(Vector3(0.258, 0.792, 0), Vector3(0.43, 0.792, 0), 0.058, &"teal", 20)
	s.tube(Vector3(0.217, 0.792, 0), Vector3(0.266, 0.792, 0), 0.030, &"machined", 16)
	s.fit(parent, "GearedEngineLathe", "engine_lathe")

static func mill(parent: Node3D) -> void:
	if MachineSkin.cached(parent, "VerticalKneeMill", "milling_machine"):
		return
	var s := MachineSkin.new()
	s.casting(Vector3(0, 0.032, 0.03), Vector3(0.69, 0.064, 0.91), &"graphite", 0.052)
	s.casting(Vector3(0, 0.098, 0.11), Vector3(0.57, 0.091, 0.69), &"teal", 0.044)
	s.casting(Vector3(0, 0.416, 0.268), Vector3(0.32, 0.59, 0.38), &"teal", 0.048)
	s.block(Vector3(0, 0.423, 0.072), Vector3(0.211, 0.515, 0.024), &"machined")
	s.casting(Vector3(0, 0.361, -0.075), Vector3(0.364, 0.176, 0.408), &"teal", 0.034)
	s.tube(Vector3(0, 0.147, -0.095), Vector3(0, 0.284, -0.095), 0.037, &"machined")
	s.casting(Vector3(0, 0.442, -0.142), Vector3(0.386, 0.050, 0.358), &"cast", 0.012)
	s.casting(Vector3(0, 0.489, -0.226), Vector3(0.812, 0.054, 0.276), &"machined", 0.010)
	for z in [-0.30, -0.225, -0.15]:
		s.block(Vector3(0, 0.5162, z), Vector3(0.792, 0.0008, 0.009), &"graphite")
	for sign_x in [-1.0, 1.0]:
		var at := Vector3(sign_x*0.409, 0.479, -0.226)
		s.tube(at, at+Vector3.RIGHT*sign_x*0.034, 0.015, &"machined")
		var hub: Vector3 = at+Vector3.RIGHT*sign_x*0.037
		s.tube(hub, hub+Vector3.RIGHT*0.012, 0.055, &"slate", 22, 0.045)
		for i in 3:
			var d := Vector3(0, cos(TAU*i/3), sin(TAU*i/3))
			s.tube(hub, hub+d*0.050, 0.006, &"machined", 8)
	flywheel(s, Vector3(0.09, 0.382, -0.304), 0.054)
	s.casting(Vector3(0, 0.747, 0.055), Vector3(0.28, 0.105, 0.567), &"teal", 0.032)
	s.tube(Vector3(0, 0.729, -0.235), Vector3(0, 0.840, -0.235), 0.094, &"ivory", 24)
	s.casting(Vector3(0, 0.857, -0.210), Vector3(0.227, 0.100, 0.293), &"slate", 0.040)
	s.tube(Vector3(0, 0.883, -0.165), Vector3(0, 0.99, -0.165), 0.081, &"cast", 24)
	s.tube(Vector3(0, 0.653, -0.235), Vector3(0, 0.733, -0.235), 0.046, &"machined", 20)
	s.tube(Vector3(0, 0.608, -0.235), Vector3(0, 0.664, -0.235), 0.028, &"graphite", 16)
	s.tube(Vector3(0, 0.574, -0.235), Vector3(0, 0.609, -0.235), 0.010, &"machined", 10)
	var boss := Vector3(0.095, 0.782, -0.236)
	for i in 3:
		var d := Vector3(0, cos(i*TAU/3), sin(i*TAU/3))
		s.tube(boss, boss+Vector3.RIGHT*0.027+d*0.089, 0.006, &"machined", 8)
		s.tube(boss+Vector3.RIGHT*0.027+d*0.087, boss+Vector3.RIGHT*0.029+d*0.108, 0.012, &"graphite", 10)
	s.fit(parent, "VerticalKneeMill", "milling_machine")

static func flywheel(s: MachineSkin, hub: Vector3, r: float) -> void:
	s.tube(hub, hub+Vector3.FORWARD*0.015, r, &"graphite", 24, r*0.80)
	for i in 3:
		var spoke := Vector3(cos(TAU*i/3), sin(TAU*i/3), 0)
		s.tube(hub, hub+spoke*r*0.9, r*0.09, &"machined", 8)
	s.tube(hub+Vector3.RIGHT*r*0.82, hub+Vector3.RIGHT*r*0.82+Vector3.FORWARD*0.05, r*0.14, &"slate", 10)

static func door(parent: Node3D, size: Vector3, side: float, locker: bool) -> void:
	var key := "leaf%s%s%s" % [str(size), side, locker]
	if MachineSkin.cached(parent, "StampedDoor", key):
		return
	var s := MachineSkin.new()
	var face := &"olive" if locker else &"slate"
	var z := -size.z*0.5
	s.casting(Vector3.ZERO, size, face, 0.009)
	for x in [-1, 1]:
		s.block(Vector3(x*(size.x*0.5-0.012), 0, z-0.001), Vector3(0.009, size.y-0.026, 0.003), &"graphite")
	for y in [-1, 1]:
		s.block(Vector3(0, y*(size.y*0.5-0.015), z-0.001), Vector3(size.x-0.034, 0.007, 0.003), &"graphite")
	var pull := Vector3(side*size.x*0.33, 0.02, z-0.001)
	s.casting(pull, Vector3(size.x*0.20, 0.119, 0.006), &"graphite", 0.004)
	s.block(pull+Vector3(0, 0.032, -0.005), Vector3(size.x*0.14, 0.026, 0.009), &"machined")
	s.tube(pull+Vector3(0, -0.019, -0.001), pull+Vector3(0, -0.019, -0.007), 0.009, &"machined", 12)
	var hinge_x := -side*(size.x*0.5-0.012)
	for y in [-0.29, 0.29]:
		var h := Vector3(hinge_x, size.y*y, z+0.004)
		s.tube(h-Vector3.UP*0.040, h+Vector3.UP*0.040, 0.008, &"machined", 10)
	if locker:
		for y in [-0.30, 0.32]:
			for i in 4:
				var v := Vector3(0, size.y*y+i*0.023, z-0.001)
				s.block(v, Vector3(size.x*0.54, 0.009, 0.002), &"graphite")
				s.block(v+Vector3(0, 0.006, -0.003), Vector3(size.x*0.56, 0.006, 0.008), face, Basis(Vector3.RIGHT, -0.23))
	else:
		for x in [-0.23, 0.23]:
			s.casting(Vector3(x*size.x, 0, z-0.0005), Vector3(0.021, size.y*0.74, 0.006), face, 0.002)
	s.fit(parent, "StampedDoor", key)

static func bench(parent: Node3D, bench_type: String) -> void:
	var key := "welded_" + bench_type
	if MachineSkin.cached(parent, "ChannelFrame", key):
		return
	var s := MachineSkin.new()
	var long_table := bench_type == "fabrication_table_long"
	var leg_width := 0.035 if long_table else 0.062
	var stations := [-0.44, -0.15, 0.15, 0.44] if long_table else [-0.42, 0.42]
	for x: float in stations:
		for z in [-0.41, 0.41]:
			s.casting(Vector3(x, 0.013, z), Vector3(leg_width*1.36, 0.026, 0.118), &"cast", 0.005)
			s.block(Vector3(x, 0.790, z), Vector3(leg_width*1.18, 0.140, 0.103), &"slate")
	for z in [-0.487, 0.487]:
		s.block(Vector3(0, 0.917, z), Vector3(0.966, 0.016, 0.020), &"graphite")
		for x in [-0.42, 0.42]:
			var at := Vector3(x, 0.919, z)
			s.tube(at, at+Vector3.BACK*signf(z)*0.01, 0.009, &"machined", 6)
	s.fit(parent, "ChannelFrame", key)

static func shelving(parent: Node3D) -> void:
	if MachineSkin.cached(parent, "ShelfBraces", "shelf_braces"):
		return
	var s := MachineSkin.new()
	for x in [-0.475, 0.475]:
		for z in [-0.44, 0.44]:
			s.casting(Vector3(x, 0.013, z), Vector3(0.057, 0.026, 0.095), &"graphite", 0.004)
		for y in [0.12, 0.40, 0.66, 0.86]:
			s.block(Vector3(x, y-0.023, 0), Vector3(0.038, 0.037, 0.90), &"graphite")
	for x in [-0.235, 0.235]:
		var a := Vector3(x-0.204, 0.15, 0.432)
		var b := Vector3(x+0.204, 0.843, 0.432)
		s.tube(a, b, 0.009, &"slate", 6)
		s.tube(Vector3(b.x, a.y, a.z), Vector3(a.x, b.y, b.z), 0.009, &"slate", 6)
	s.fit(parent, "ShelfBraces", "shelf_braces")

## The same visual tree is mounted on the world body and instanced in the search
## viewport. Its interior floor and wall faces match the packing volume exactly.
static func carry_case(body: PhysicalContainer, size: Vector3) -> void:
	var model := Node3D.new()
	model.name = "CaseModel"
	body.add_child(model)
	body.case_model = model
	var inner := body.capacity
	var half := size * 0.5
	var floor_y := -inner.y * 0.5
	var style := body.interior_style
	var finish := &"slate" if style == &"bin" else &"olive"
	var s := MachineSkin.new()
	var gauge := (size.x - inner.x) * 0.5
	s.block(Vector3(0, (floor_y-half.y)*0.5, 0), Vector3(size.x, half.y+floor_y, size.z), &"graphite")
	for side: float in [-1, 1]:
		s.block(Vector3(side*(half.x-gauge*0.5), 0, 0), Vector3(gauge,inner.y,size.z), finish)
		s.block(Vector3(0, 0, side*(half.z-gauge*0.5)), Vector3(inner.x,inner.y,gauge), finish)
		# Center the folded rim across the wall thickness, clear of the opening.
		s.block(Vector3(side*(half.x-gauge*0.5),inner.y*0.5+0.002,0),Vector3(gauge,0.004,size.z),&"cast")
		s.block(Vector3(0,inner.y*0.5+0.002,side*(half.z-gauge*0.5)),Vector3(inner.x,0.004,gauge),&"cast")
		if style == &"crate":
			for end: float in [-1, 1]:
				s.casting(Vector3(side*(half.x-0.008),0,end*(half.z-0.008)),Vector3(0.021,inner.y-0.003,0.022),&"graphite",0.002)
			s.casting(Vector3(side*(half.x+0.002),0.009,0),Vector3(0.005,0.034,size.z*0.33),&"graphite",0.003)
			for end: float in [-1, 1]:
				s.block(Vector3(side*(half.x+0.006),0.007,end*size.z*0.13),Vector3(0.014,0.024,0.012),&"machined")
			s.block(Vector3(side*(half.x+0.012),0.014,0),Vector3(0.009,0.012,size.z*0.28),&"cast")
	s.fit(model,"CaseShell")
	var front := Vector3(0,-inner.y*0.12,half.z)
	case_badge(model, body.markings, front, size.x*0.62)
	if style == &"bin":
		return
	var hinge := Node3D.new()
	hinge.name = "LidHinge"
	hinge.position = Vector3(0,inner.y*0.5+0.009,-half.z)
	model.add_child(hinge)
	body.lid_hinge = hinge
	var lid := Node3D.new()
	lid.name = "Lid"
	hinge.add_child(lid)
	lid.position.z = half.z
	body.lid_visual = lid
	s = MachineSkin.new()
	s.casting(Vector3.ZERO,Vector3(size.x,0.010,size.z),finish,0.004)
	for side: float in [-1, 1]:
		s.casting(Vector3(side*size.x*0.32,0.006,0), Vector3(0.014,0.009,size.z*0.77),finish,0.003)
		s.block(Vector3(side*size.x*0.36,-0.0065,0),Vector3(0.008,0.003,size.z*0.78),&"cast")
		var joint := Vector3(side*size.x*0.31,0,-half.z)
		s.tube(joint-Vector3.RIGHT*0.018,joint+Vector3.RIGHT*0.018,0.0065,&"machined",10)
		if style == &"toolbox":
			s.casting(Vector3(side*0.055,0.011,-0.001),Vector3(0.025,0.013,0.036),&"graphite",0.004)
			s.tube(Vector3(side*0.055,0.017,0),Vector3(side*0.055,0.023,0.040),0.005,&"machined",10)
	if style == &"toolbox":
		s.tube(Vector3(-0.055,0.023,0.040),Vector3(0.055,0.023,0.040),0.008,&"rubber",14)
	s.fit(lid,"PressedLid")
	# A maker's strip on the underside becomes readable as the lid swings up.
	var strip := Node3D.new()
	lid.add_child(strip)
	strip.transform = Transform3D(Basis(Vector3.RIGHT, PI*0.5),Vector3(0,-0.005,0))
	case_badge(strip,body.markings,Vector3.ZERO,size.x*0.57)
	s = MachineSkin.new()
	for side: float in [-1, 1]:
		var latch := Vector3(side*size.x*0.31, inner.y*0.34,half.z+0.002)
		s.casting(latch,Vector3(0.023,0.030,0.007),&"machined",0.002)
		s.block(latch+Vector3(0,0.001,0.005),Vector3(0.012,0.017,0.003),&"cast")
	s.fit(model,"Latches")

static func case_badge(parent: Node3D, caption: String, at: Vector3, width: float) -> void:
	var height := width * 0.12
	var plate := MachineSkin.new()
	plate.block(at + Vector3.BACK * 0.0006, Vector3(width, height, 0.0012), &"graphite")
	plate.fit(parent, "AssetTag")
	# Mesh lettering also travels through the held-item mesh projection.
	var type := TextMesh.new()
	type.text = caption
	type.depth = 0.0
	type.pixel_size = 0.001
	type.font_size = 32
	var bounds := type.get_aabb()
	var factor := minf(width * 0.91 / bounds.size.x, height * 0.68 / bounds.size.y)
	var letters := MeshInstance3D.new()
	letters.name = "AssetMarking"
	letters.mesh = type
	letters.material_override = FacilityPalette.get_surface(&"ivory")
	letters.scale = Vector3.ONE * factor
	letters.position = at + Vector3.BACK * 0.0018 - bounds.get_center() * factor
	parent.add_child(letters)
