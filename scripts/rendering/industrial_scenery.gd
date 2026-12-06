class_name IndustrialScenery
extends RefCounted
## Render-only installations use the shell's coordinates, independent of saved layout bodies.
static func install(facility: Node3D) -> void:
	var hall: Node3D = facility.get_node("EngineeringTestHall")
	bench_bay(hall)
	east_run(hall)
	rear_exchange(hall)
	chamber_service(facility)
	mark_bench(facility.equipment_bench)

static func bench_bay(hall: Node3D) -> void:
	# The personnel bench and mill share the western perimeter beneath this service run.
	var k := IndustrialKit.new(hall, "WestServiceWall", Vector3(-hall.width * 0.5 + 0.025, 0, 13.5), PI / 2)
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
		k.panel_box(Vector3(x,2.67,0.059),Vector2(0.57,0.86),"olive" if i == 2 else "teal",i == 2)
		k.route([Vector3(x,3.15,0.18), Vector3(x,3.55 + i * 0.12,0.18), Vector3(4.04 + i * 0.15,3.55 + i * 0.12,0.18), Vector3(4.04 + i * 0.15,5.36,0.18), Vector3(4.04 + i * 0.15,5.36,0.72)],0.033,0.12,"machined")
	k.enamel(Vector3(2.54,3.30,0.072),Vector2(1.92,0.22),"COOLANT RETURN", "P2")
	k.enamel(Vector3(-0.25,1.95,0.08),Vector2(2.7,0.36),"PERSONNEL EQUIPMENT","02")
	k.grille(Vector3(-3.49,3.23,0.09),Vector2(2.05,1.05),"slate")
	k.enamel(Vector3(-3.49,2.54,0.072),Vector2(1.57,0.17),"EXTRACTION   /   E-12")
	# Hall compartment index. This is a painted wall face, not a billboard.
	k.lettering("02", Vector3(5.08,3.14,0.014), 1.4, 1.05, Color("#b9b387"))
	k.finish()

static func east_run(hall: Node3D) -> void:
	var k := IndustrialKit.new(hall,"EastHighLevelServices",Vector3(hall.width * 0.5 - 0.025,0,0.8),-PI/2)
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
	k.enamel(Vector3(5.28,3.72,0.064),Vector2(2.28,0.28),"INDUSTRIAL DELIVERY","D")
	k.finish()

static func rear_exchange(hall: Node3D) -> void:
	var k := IndustrialKit.new(hall,"RearVentilationExchange",Vector3(0,0,hall.depth - 0.03),PI)
	for side: float in [-1,1]:
		var center := Vector3(side * 6.1,5.50,0.165)
		k.grille(center,Vector2(2.18,1.02),"teal")
		k.route([center + Vector3.UP * 0.54,center + Vector3.UP * 1.65,Vector3(side * 7.62,7.8,0.165),Vector3(side * 7.62,8.85,0.165),Vector3(side * 7.62,8.85,-0.13)],0.12,0.25,"slate")
		k.bracket(Vector3(side * 7.03,7.51,0),0.38)
	k.extractor(Vector3(1.70,7.40,0.08),1.80)
	k.panel_box(Vector3(4.50,7.02,0.06),Vector2(0.88,1.12),"olive",true)
	k.route([Vector3(4.50,7.60,0.19),Vector3(4.50,8.39,0.19),Vector3(3.16,8.39,0.19)],0.052,0.18,"machined")
	k.enamel(Vector3(1.70,5.12,0.07),Vector2(2.65,0.31),"AIR EXCHANGE","EX 2")
	k.enamel(Vector3(-3.90,4.56,0.072),Vector2(3.30,0.27),"TEMPORARY PLANT   /   PERMANENT ACCESS")
	k.finish()

static func chamber_service(facility: Node3D) -> void:
	var k := IndustrialKit.new(facility,"ChamberDistribution",Vector3(-5.977,0,0),PI/2)
	k.conduit_tray(-5.65,5.65,3.33,0.23)
	k.route([Vector3(-5.74,2.92,-0.15),Vector3(-5.74,2.92,0.25),Vector3(5.67,2.92,0.25),Vector3(5.67,2.92,-0.16)],0.075,0.16,"teal")
	for x: float in [-5.1,-2.5,0.1,2.6,5.05]:
		k.bracket(Vector3(x,2.68,0),0.40)
		k.flange(Vector3(x,2.92,0.25),Vector3.RIGHT,0.096)
	k.grille(Vector3(-3.28,2.22,0.085),Vector2(1.56,0.59),"slate")
	k.panel_box(Vector3(3.86,2.27,0.05),Vector2(0.53,0.71),"teal",true)
	k.route([Vector3(3.86,2.64,0.18),Vector3(3.86,3.33,0.18)],0.035,0.10,"machined")
	k.enamel(Vector3(3.02,2.28,0.06),Vector2(0.92,0.22),"AUXILIARY POWER")
	k.finish()
	var north := IndustrialKit.new(facility,"ChamberTerminalWall",Vector3(0,0,-5.984))
	north.enamel(Vector3(0,3.04,0.035),Vector2(3.18,0.36),"SYSTEMS TEST CHAMBER","01")
	for side: float in [-1,1]:
		north.grille(Vector3(side*2.10,2.99,0.04),Vector2(0.68,0.37))
		north.route([Vector3(side*1.40,0.08,0.076),Vector3(side*1.40,2.44,0.076),Vector3(side*0.63,2.44,0.076),Vector3(side*0.63,1.60,0.076)],0.031,0.095,"slate")
	north.finish()

static func mark_bench(bench: Node3D) -> void:
	var k := IndustrialKit.new(bench,"BenchIdentification",Vector3.ZERO)
	k.enamel(Vector3(0,0.912,0.422),Vector2(1.24,0.076),"PERSONNEL EQUIPMENT   /   ENG-02")
	k.finish()
