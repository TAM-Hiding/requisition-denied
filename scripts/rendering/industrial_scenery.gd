class_name IndustrialScenery
extends RefCounted
## Authored installations use the shell's coordinates, independent of saved layout bodies.
static func install(facility: Node3D) -> void:
	var hall: Node3D = facility.get_node("EngineeringTestHall")
	bench_bay(hall)
	east_run(hall)
	rear_exchange(hall)
	chamber_service(facility)

static func bench_bay(hall: Node3D) -> void:
	# The personnel bench and mill share the western perimeter beneath this service run.
	var k := IndustrialKit.new(hall, "WestServiceWall", Vector3(-hall.width * 0.5 + 0.025, 0, 13.5), PI / 2)
	k.add_support()
	k.conduit_tray(-8.8, 11.8, 5.36, 0.73)
	for level in 2:
		var y := 4.32 + level * 0.36
		var z := 0.66 + level * 0.02
		k.pipe(Vector3(-8.4,y,z),Vector3(11.65,y,z),0.114 if level == 0 else 0.081, "teal" if level == 0 else "machined")
		for i in 9:
			var x := -8.0 + i * 2.35
			k.flange(Vector3(x,y,z), Vector3.RIGHT, 0.135 if level == 0 else 0.095)
			if level == 0:
				k.bracket(Vector3(x, y - 0.265, 0), 0.87)
		k.route([Vector3(11.65,y,z),Vector3(12.12,y,z),Vector3(12.12,y,-0.11)],0.114 if level == 0 else 0.081,0.18,"teal" if level == 0 else "machined")
	# Both ends of the bypass pump return to the header. Two different pipe sizes
	# and a handwheel distinguish isolation hardware from its electrical supply.
	var motor := Vector3(-1.33,3.06,0.66)
	k.pump(motor)
	k.route([motor + Vector3(0.64,0,0),Vector3(0.12,3.06,0.66),Vector3(0.12,4.32,0.66)],0.090,0.17,"teal")
	k.route([motor + Vector3(0.46,0.21,0),Vector3(-0.87,3.78,0.66),Vector3(-2.59,3.78,0.66),Vector3(-2.59,4.32,0.66)],0.075,0.12,"slate")
	k.valve(Vector3(0.65,4.32,0.66),0.114)
	for i in 3:
		var x := 1.9 + i * 0.64
		var panel_y := 1.52 if i == 2 else 2.67
		k.panel_box(Vector3(x,panel_y,0.059),Vector2(0.57,0.86),"olive" if i == 2 else "teal",&"coolant" if i == 2 else &"")
		k.route([Vector3(x,panel_y + 0.44,0.18), Vector3(x,3.55 + i * 0.12,0.18), Vector3(4.04 + i * 0.15,3.55 + i * 0.12,0.18), Vector3(4.04 + i * 0.15,5.36,0.18), Vector3(4.04 + i * 0.15,5.36,0.72)],0.033,0.12,"machined")
	k.enamel(Vector3(-0.25,1.95,0.0),Vector2(2.7,0.36),"PERSONNEL EQUIPMENT","02")
	k.grille(Vector3(-3.49,3.23,0.09),Vector2(2.05,1.05),"slate")
	k.finish()
	bench_ventilation(hall)

static func bench_ventilation(hall: Node3D) -> void:
	var k := IndustrialKit.new(hall, "BenchVentilation", Vector3(-hall.width * 0.5 + 0.026, 0, 13.5), PI / 2)
	k.add_support()
	var center := Vector3(-0.65, 3.96, 1.62)
	var duct_size := Vector3(6.8, 0.58, 0.86)
	k.box(center, duct_size, "galvanized")
	k.solid_box(center, duct_size)
	for x: float in [-4.04, -2.34, -0.64, 1.06, 2.74]:
		var seam_size := Vector3(0.036, 0.625, 0.91)
		var seam := Vector3(x, center.y, center.z)
		k.box(seam, seam_size, "stainless")
		k.solid_box(seam, seam_size)
		for y in [-0.24, 0.24]:
			var stud := seam + Vector3(0.01, y, 0.454)
			k.pipe(stud, stud + Vector3.BACK * 0.014, 0.013, "cast", "rivet")
	for x: float in [-3.91, 2.60]:
		var elbow := Vector3(x, center.y, 0.61)
		var size := Vector3(0.79, duct_size.y, 1.19)
		k.box(elbow, size, "galvanized")
		k.solid_box(elbow, size)
		k.bracket(Vector3(x, 3.50, 0.0), 1.94)
	var hatch := Vector3(0.80, center.y, 2.058)
	k.box(hatch, Vector3(0.66, 0.42, 0.009), "rubber")
	k.box(hatch + Vector3.BACK * 0.010, Vector3(0.62, 0.38, 0.022), "slate")
	# The lip and pull show bare metal at the two service contact points.
	k.box(hatch + Vector3(-0.236, -0.174, 0.025), Vector3(0.115, 0.013, 0.010), "stainless")
	k.box(hatch + Vector3(0.233, 0, 0.040), Vector3(0.025, 0.11, 0.035), "stainless")
	for x in [-1.5, -1.03]:
		k.strut(Vector3(x - 0.10, center.y - 0.22, 2.053),
			Vector3(x + 0.10, center.y + 0.22, 2.053), 0.014, 0.011, "stainless")
	k.fasten_plate(hatch + Vector3.BACK * 0.021, 0.52, 0.29)
	k.enamel(Vector3(-0.9, center.y, 2.05), Vector2(1.12, 0.19), "BENCH EXTRACT", "VE 04")
	# A sealed surface patch marks the bench service footprint on the slab.
	k.box(Vector3(-0.32, 0.0005, 2.55), Vector3(2.88, 0.001, 1.24), "concrete_sealed")
	k.box(Vector3(-0.32, 0.004, 3.14), Vector3(3.42, 0.006, 0.055), "floor_yellow")
	k.finish()
	var lamp := Node3D.new()
	lamp.name = "ExtractServiceLight"
	k.mount.add_child(lamp)
	lamp.position = Vector3(-0.4, 3.62, 1.73)
	FacilityLighting.build_luminaire(lamp, Vector2(1.18, 0.24))
	var pool := SpotLight3D.new()
	pool.name = "ExtractServicePool"
	pool.rotation.x = -PI / 2
	pool.position.y = -0.11
	pool.spot_range = 5.3
	pool.spot_angle = 53.0
	pool.spot_attenuation = 0.72
	pool.spot_angle_attenuation = 1.4
	lamp.add_child(pool)

static func east_run(hall: Node3D) -> void:
	var k := IndustrialKit.new(hall,"EastHighLevelServices",Vector3(hall.width * 0.5 - 0.025,0,0.8),-PI/2)
	k.add_support()
	var finish_z: float = hall.depth - 1.5
	# The east run stays outboard of the crane runway and above the stair head.
	k.conduit_tray(0.4,finish_z,6.85,0.71)
	var main_y := 5.83
	k.route([Vector3(0.25,main_y,-0.12),Vector3(0.25,main_y,0.65),Vector3(finish_z,main_y,0.65),Vector3(finish_z,main_y,-0.10)],0.16,0.18,"ivory")
	for i in 9:
		var x := 1.0 + i * 2.55
		k.bracket(Vector3(x,main_y - 0.31,0),0.88)
		k.flange(Vector3(x,main_y,0.65),Vector3.RIGHT,0.19)
	for x: float in [2.15,8.1,14.15]:
		k.grille(Vector3(x,4.36,0.055),Vector2(2.02,0.69),"slate")
	k.finish()

static func rear_exchange(hall: Node3D) -> void:
	var k := IndustrialKit.new(hall,"RearVentilationExchange",Vector3(0,0,hall.depth - 0.03),PI)
	for side: float in [-1,1]:
		var center := Vector3(side * 6.1,5.50,0.165)
		k.grille(center,Vector2(2.18,1.02),"teal")
		k.route([center + Vector3.UP * 0.54,center + Vector3.UP * 1.65,Vector3(side * 7.62,7.8,0.165),Vector3(side * 7.62,8.85,0.165),Vector3(side * 7.62,8.85,-0.13)],0.12,0.25,"slate")
		k.bracket(Vector3(side * 7.03,7.51,0),0.38)
	k.extractor(Vector3(1.70,7.40,0.08),1.80)
	k.panel_box(Vector3(4.50,4.88,0.06),Vector2(0.88,1.12),"olive",&"extractor")
	k.route([Vector3(4.50,5.44,0.19),Vector3(4.50,8.39,0.19),Vector3(3.16,8.39,0.19)],0.052,0.18,"machined")
	k.enamel(Vector3(4.50, 4.15, -0.005), Vector2(2.44, 0.22), "LOG ISOLATION BEFORE ENTRY", "EX 2")
	k.finish()

static func chamber_service(facility: Node3D) -> void:
	var k := IndustrialKit.new(facility,"ChamberDistribution",Vector3(-5.977,0,0),PI/2)
	k.conduit_tray(-5.65,5.65,3.33,0.23)
	k.route([Vector3(-5.74,2.92,-0.15),Vector3(-5.74,2.92,0.25),Vector3(5.67,2.92,0.25),Vector3(5.67,2.92,-0.16)],0.075,0.16,"teal")
	for x: float in [-5.1,-2.5,0.1,2.6,5.05]:
		k.bracket(Vector3(x,2.68,0),0.40)
		k.flange(Vector3(x,2.92,0.25),Vector3.RIGHT,0.096)
	k.grille(Vector3(-3.28,2.22,0.085),Vector2(1.56,0.59),"slate")
	k.panel_box(Vector3(3.86,1.60,0.05),Vector2(0.53,0.71),"teal",&"generator")
	k.route([Vector3(3.86,1.96,0.18),Vector3(3.86,3.33,0.18)],0.035,0.10,"machined")
	k.finish()
	var north := IndustrialKit.new(facility,"ChamberTerminalWall",Vector3(0,0,-5.984))
	north.enamel(Vector3(0, 2.91, 0.009), Vector2(2.36, 0.26), "RECORD EVERY INTERVENTION", "QA")
	for side: float in [-1,1]:
		north.grille(Vector3(side*2.10,2.99,0.04),Vector2(0.68,0.37))
		north.route([Vector3(side*1.40,0.08,0.076),Vector3(side*1.40,2.44,0.076),Vector3(side*0.63,2.44,0.076),Vector3(side*0.63,1.60,0.076)],0.031,0.095,"slate")
	north.finish()
