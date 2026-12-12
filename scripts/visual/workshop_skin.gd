class_name WorkshopSkin
extends RefCounted
## Unit-envelope templates for the resizable Hall layout. Static detail shares
## meshes between machines of the same type. The original layout owns all contact.

static func lathe(parent: Node3D) -> void:
	if MachineSkin.cached(parent, "GearedEngineLathe", "engine_lathe"):
		return
	var s := MachineSkin.new()
	s.metres_per_unit = LayoutCatalog.definition("engine_lathe").size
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
	# Folded coolant splashback, drain return and a tray with rolled edges.
	s.casting(Vector3(0.105,0.643,0.292),Vector3(0.766,0.268,0.024),&"olive",0.008)
	s.block(Vector3(0.105,0.782,0.281),Vector3(0.768,0.014,0.046),&"slate")
	for x: float in [-0.18,0.03,0.24,0.45]:
		s.block(Vector3(x,0.656,0.277),Vector3(0.009,0.164,0.010),&"olive")
	s.block(Vector3(0.02,0.520,-0.395),Vector3(0.925,0.025,0.018),&"slate")
	for i in 7:
		s.block(Vector3(-0.438+i*0.005,0.735,-0.274),Vector3(0.002,0.020,0.002),&"cast")
	var tail := Vector3(0.448,0.792,0)
	s.tube(tail-Vector3.RIGHT*0.021,tail+Vector3.RIGHT*0.017,0.020,&"machined")
	s.tube(tail+Vector3.RIGHT*0.013,tail+Vector3.RIGHT*0.022,0.077,&"graphite",24,0.063)
	for i in 3:
		var spoke := Vector3(0,cos(TAU*i/3),sin(TAU*i/3))*0.068
		s.tube(tail+Vector3.RIGHT*0.017,tail+Vector3.RIGHT*0.017+spoke,0.007,&"machined",8)
	s.tube(tail+Vector3(0.017,0.068,0),tail+Vector3(0.043,0.068,0),0.012,&"graphite",10)
	s.fit(parent, "GearedEngineLathe", "engine_lathe")

static func mill(parent: Node3D) -> void:
	if MachineSkin.cached(parent, "VerticalKneeMill", "milling_machine"):
		return
	var s := MachineSkin.new()
	s.metres_per_unit = LayoutCatalog.definition("milling_machine").size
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
	# Bellows over the column way, motor cooling fins and the independently
	# cantilevered three-axis readout retain a clear sightline to the spindle.
	for i in 8:
		s.casting(Vector3(0,0.523+i*0.021,0.063),Vector3(0.221,0.013,0.040),&"rubber",0.004)
	for i in 16:
		var theta := TAU*i/16
		var fin := Vector3(cos(theta)*0.079,0.936,sin(theta)*0.079-0.165)
		s.block(fin,Vector3(0.012,0.078,0.012),&"cast")
	s.block(Vector3(-0.170,0.693,0.214),Vector3(0.050,0.090,0.085),&"cast")
	var elbow := Vector3(-0.320,0.734,0.214)
	s.tube(Vector3(-0.179,0.719,0.214),elbow,0.022,&"machined")
	s.tube(elbow,Vector3(-0.320,0.734,-0.022),0.019,&"machined")
	s.casting(Vector3(-0.320,0.755,-0.063),Vector3(0.238,0.159,0.087),&"cream",0.022)
	s.block(Vector3(-0.320,0.754,-0.109),Vector3(0.208,0.127,0.009),&"graphite")
	for row in 3:
		var y := 0.791 - row*0.036
		s.block(Vector3(-0.331,y,-0.115),Vector3(0.136,0.024,0.005),&"service_green")
		for digit in 4:
			var x := -0.373 + digit*0.027
			s.block(Vector3(x,y,-0.1185),Vector3(0.015,0.015,0.002),&"cream")
			s.block(Vector3(x,y,-0.120),Vector3(0.008,0.010,0.002),&"service_green")
		s.tube(Vector3(-0.245,y,-0.114),Vector3(-0.245,y,-0.120),0.009,&"yellow" if row == 0 else &"slate",12)
	var lamp := Vector3(0.218,0.667,-0.188)
	s.tube(Vector3(0.130,0.728,0.005),Vector3(0.223,0.762,-0.057),0.013,&"graphite")
	s.tube(Vector3(0.223,0.762,-0.057),lamp,0.012,&"machined")
	s.tube(lamp,lamp+Vector3(0,-0.025,-0.01),0.052,&"teal",24)
	s.tube(lamp+Vector3(0,-0.025,-0.01),lamp+Vector3(0,-0.028,-0.011),0.045,&"ivory",24)
	s.fit(parent, "VerticalKneeMill", "milling_machine")

## Bench drill with a separate column collar, rack lift, chuck, depth stop,
## and pulley cover. All dimensions remain inside the catalog's unit envelope.
static func drill_press(parent: Node3D) -> void:
	if MachineSkin.cached(parent, "BeltDrivePillarDrill", "drill_press"):
		return
	var s := MachineSkin.new()
	s.metres_per_unit = LayoutCatalog.definition("drill_press").size
	s.casting(Vector3(0, 0.030, 0), Vector3(0.81, 0.060, 0.94), &"cast", 0.095)
	s.casting(Vector3(0, 0.065, 0.21), Vector3(0.41, 0.070, 0.44), &"teal", 0.075)
	s.tube(Vector3(0, 0.084, 0.205), Vector3(0, 0.817, 0.205), 0.083, &"machined", 32)
	for x: float in [-0.27, 0.27]:
		for z: float in [-0.34, 0.32]:
			s.tube(Vector3(x, 0.058, z), Vector3(x, 0.068, z), 0.026, &"graphite", 6)
	s.block(Vector3(0.076, 0.405, 0.238), Vector3(0.024, 0.59, 0.035), &"cast")
	for i in 27:
		s.block(Vector3(0.088, 0.155 + i * 0.018, 0.238), Vector3(0.010, 0.006, 0.038), &"machined")
	s.tube(Vector3(0, 0.39, 0.205), Vector3(0, 0.465, 0.205), 0.114, &"teal", 24)
	s.casting(Vector3(0, 0.421, 0.034), Vector3(0.198, 0.086, 0.41), &"teal", 0.028)
	s.casting(Vector3(0, 0.473, -0.128), Vector3(0.64, 0.043, 0.52), &"machined", 0.052)
	for x: float in [-0.192, 0, 0.192]:
		s.block(Vector3(x, 0.495, -0.128), Vector3(0.022, 0.002, 0.39), &"graphite")
	var crank := Vector3(0.12, 0.421, 0.19)
	s.tube(crank, crank + Vector3.RIGHT * 0.037, 0.023, &"machined")
	s.block(crank + Vector3(0.044,-0.03,0), Vector3(0.018,0.078,0.024), &"teal")
	s.tube(crank + Vector3(0.044,-0.061,0), crank + Vector3(0.11,-0.061,0), 0.014, &"graphite")
	s.casting(Vector3(0, 0.805, -0.012), Vector3(0.36, 0.153, 0.66), &"teal", 0.07)
	s.casting(Vector3(0, 0.922, 0.010), Vector3(0.55, 0.119, 0.91), &"olive", 0.13)
	s.casting(Vector3(0, 0.87, 0.010), Vector3(0.558, 0.018, 0.916), &"graphite", 0.13)
	s.tube(Vector3(0, 0.651, 0.311), Vector3(0, 0.850, 0.311), 0.116, &"cast", 24)
	for i in 12:
		var theta := TAU * i / 12.0
		var offset := Vector3(cos(theta), 0, sin(theta)) * 0.116
		s.block(Vector3(0, 0.752, 0.311) + offset, Vector3(0.017, 0.142, 0.015), &"teal")
	for i in 5:
		s.block(Vector3(-0.106 + i * 0.053, 0.982, 0.267), Vector3(0.018, 0.002, 0.143), &"graphite")
	var spindle := Vector3(0, 0.793, -0.218)
	s.tube(spindle - Vector3.UP * 0.104, spindle, 0.062, &"machined", 24)
	s.tube(spindle - Vector3.UP * 0.148, spindle - Vector3.UP * 0.091, 0.053, &"graphite", 20)
	s.tube(spindle - Vector3.UP * 0.169, spindle - Vector3.UP * 0.142, 0.033, &"machined", 16)
	s.tube(spindle - Vector3.UP * 0.216, spindle - Vector3.UP * 0.162, 0.009, &"cast", 8)
	s.tube(spindle + Vector3.LEFT * 0.101, spindle + Vector3(-0.101,-0.094,0), 0.010, &"machined", 10)
	s.block(spindle + Vector3(-0.065,-0.093,0), Vector3(0.095,0.012,0.03), &"slate")
	var hub := spindle + Vector3.RIGHT * 0.189
	s.tube(hub - Vector3.RIGHT * 0.026, hub + Vector3.RIGHT * 0.055, 0.048, &"cast", 20)
	for i in 3:
		var theta := TAU * i / 3.0 + 0.32
		var ray := Vector3(0.36, cos(theta) * 0.61, sin(theta)).normalized()
		var origin := hub + Vector3.RIGHT * 0.044
		s.tube(origin, origin + ray * 0.142, 0.009, &"machined", 10)
		s.tube(origin + ray * 0.135, origin + ray * 0.172, 0.019, &"graphite", 12)
	s.casting(Vector3(0,0.809,-0.345), Vector3(0.175,0.078,0.034), &"ivory", 0.009)
	for i in 2:
		var button := Vector3(-0.043 + i * 0.086,0.81,-0.363)
		s.tube(button, button + Vector3.FORWARD * 0.013, 0.022, &"red" if i == 0 else &"teal", 16)
	s.fit(parent, "BeltDrivePillarDrill", "drill_press")

static func saw_drive(parent: Node3D) -> void:
	if MachineSkin.cached(parent, "SawWheelCovers", "saw_drive"):
		return
	var s := MachineSkin.new()
	s.metres_per_unit = LayoutCatalog.definition("horizontal_bandsaw").size
	# The two formed covers rotate with the fixed bow's slope. A slender
	# cutting run crosses the opening underneath and clears the stock rests.
	for x: float in [-0.298, 0.249]:
		var hub := Vector3(x, 0.866 - x * 0.10, -0.072)
		s.tube(hub, hub + Vector3.FORWARD * 0.028, 0.109, &"cast", 32)
		s.tube(hub + Vector3.FORWARD * 0.032, hub + Vector3.FORWARD * 0.026, 0.096, &"teal", 32)
		for i in 4:
			var theta := TAU * (i + 0.5) / 4
			var bolt := hub + Vector3(cos(theta)*0.078, sin(theta)*0.078,-0.032)
			s.tube(bolt, bolt + Vector3.FORWARD * 0.006, 0.009, &"machined", 6)
	s.block(Vector3(-0.03,0.757,0.012),Vector3(0.51,0.012,0.009),&"machined",Basis(Vector3.BACK,-0.10))
	for x: float in [-0.18,0.11]:
		s.casting(Vector3(x,0.781-x*0.1,0.012),Vector3(0.036,0.054,0.060),&"yellow",0.006)
	s.casting(Vector3(-0.004,0.370,-0.365),Vector3(0.62,0.297,0.016),&"slate",0.008)
	for i in 6:
		s.block(Vector3(-0.122,0.297+i*0.027,-0.378),Vector3(0.230,0.009,0.013),&"graphite")
	flywheel(s, Vector3(-0.16,0.675,-0.302),0.060)
	s.fit(parent, "SawWheelCovers", "saw_drive")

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
	# Captive inventory card sleeve and rivets. The pressed channel, lock rod
	# and guides on the inside become visible with the real hinged door open.
	var card := Vector3(-side * size.x * 0.17, size.y * 0.178, z)
	var sleeve_w := minf(size.x * 0.32, 0.148)
	s.block(card + Vector3.FORWARD * 0.003, Vector3(sleeve_w,0.053,0.006), &"machined")
	s.block(card + Vector3.FORWARD * 0.0065, Vector3(sleeve_w-0.012,0.039,0.001), &"ivory")
	for i in (3 if side > 0 else 2):
		s.block(card + Vector3(-sleeve_w * 0.27 + i * 0.012,0,-0.0075),Vector3(0.006,0.021,0.001),&"graphite")
	var rod := Vector3(side * size.x * 0.37, 0, -z + 0.008)
	s.tube(rod - Vector3.UP * size.y * 0.455, rod + Vector3.UP * size.y * 0.455, 0.005, &"machined", 8)
	for y: float in [-0.32, 0.32]:
		s.block(rod + Vector3.UP * size.y * y, Vector3(0.030,0.020,0.017), &"cast")
	s.block(Vector3(-side*size.x*0.17,0,-z+0.006),Vector3(0.029,size.y*0.87,0.012),face)
	s.fit(parent, "StampedDoor", key)

static func bench(parent: Node3D, bench_type: String) -> void:
	var key := "welded_" + bench_type
	if MachineSkin.cached(parent, "ChannelFrame", key):
		return
	var s := MachineSkin.new()
	s.metres_per_unit = LayoutCatalog.definition(bench_type).size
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

## This is the actual equipment issue station. Its mat, lower shelf and two
## pressed standards follow the original contact surfaces on both approach sides.
static func issue_station(parent: Node3D) -> void:
	var s := MachineSkin.new()
	for side: float in [-1,1]:
		var x := side * 1.06
		s.casting(Vector3(x,0.024,0),Vector3(0.165,0.048,0.69),&"graphite",0.015)
		for z: float in [-0.30,0.30]:
			s.casting(Vector3(x,0.445,z),Vector3(0.136,0.782,0.041),&"olive",0.011)
		var panel := Vector3(x + side*0.063,0.438,0)
		s.block(panel,Vector3(0.006,0.655,0.476),&"olive")
		for i in 8:
			var louvre := panel + Vector3(side*0.006,0.161-i*0.031,0)
			s.block(louvre,Vector3(0.008,0.012,0.295),&"graphite")
			s.block(louvre+Vector3(side*0.005,0.008,0),Vector3(0.010,0.010,0.304),&"olive",Basis(Vector3.BACK,side*-0.23))
		for z: float in [-0.208,0.208]:
			for y: float in [-0.285,0.285]:
				var stud := panel + Vector3(side*0.003,y,z)
				s.tube(stud,stud+Vector3.RIGHT*side*0.006,0.009,&"machined",8)
	for zsign: float in [-1,1]:
		var z := zsign*0.412
		s.casting(Vector3(0,0.912,z),Vector3(2.492,0.074,0.010),&"teal",0.003)
		s.block(Vector3(0,0.949,z+zsign*0.003),Vector3(2.475,0.009,0.007),&"machined")
		for x: float in [-1.15,-0.66,0.66,1.15]:
			var stud := Vector3(x,0.905,z+zsign*0.005)
			s.tube(stud,stud+Vector3.BACK*zsign*0.005,0.008,&"machined",8)
		# Rolled lip of the original shelf, below the item support plane.
		s.block(Vector3(0,0.426,zsign*0.352),Vector3(1.89,0.052,0.009),&"slate")
	s.fit(parent,"StationPressings")
	var plate := Vector3(-0.93,0.907,0.419)
	case_badge(parent,"EQUIPMENT  /  02",plate,0.282)
	case_badge(parent,"ISSUE   •   RETURNS",Vector3(0.46,0.427,0.358),0.26)

static func shelving(parent: Node3D) -> void:
	if MachineSkin.cached(parent, "ShelfBraces", "shelf_braces"):
		return
	var s := MachineSkin.new()
	s.metres_per_unit = LayoutCatalog.definition("material_storage_rack").size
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
