extends "res://tests/fixtures/rd030b73/stride.gd"
## Same drilled RF-II and 24 kg battery for each pair. Enter Pilot and
## route movement through the viewport. Sample the rigid trunk and soles.
const Bay := preload("res://scripts/scrap/walking_bay.gd")
var readings := {}

func run() -> void:
	var models := ["LW-1","LW-2","LW-3","LD-2","limited"]
	# Optional stress probe of the established high-speed drive on a
	# different release phase. Its 72/181-tick trials live in B.7.5.
	if "LW-2H" in OS.get_cmdline_user_args(): models.append("LW-2H")
	for model in models:
		if OS.get_cmdline_user_args().size() and not model in OS.get_cmdline_user_args(): continue
		world = preload("res://scenes/facility.tscn").instantiate()
		root.add_child(world)
		current_scene = world
		while not world.world_ready: await physics_frame
		var source := world.scrap_supply as ScrapSupply
		var plan := Bay.sprint_layout(source)
		var family: String = model if model!="limited" else "LD-2"
		for row in source.oem_catalog:
			if row.get("leg_family")==family:
				plan[1 if row.handedness<0 else 3].entry = row
		if model=="limited":
			for row in source.vehicle_catalog:
				if row.recipe=="veh_battery_2": plan[5].entry = row
		var kit := OemPlatform.assemble_plan(source,plan,AABB(Vector3(-.575,0,-.75),Vector3(1.15,2.1,1.31)),[PI])
		check(kit.ok,"Build "+model+" "+kit.error)
		if kit.ok:
			var machine: Dictionary = world.machines.describe(kit.parts[0])
			check(world.optics.pilot.start(machine.cluster).is_empty(),"Pilot "+model)
			await walk(machine,model)
			world.optics.finish()
		world.queue_free()
		await process_frame
	if readings.has("LD-2"):
		var spring: Dictionary = readings["LD-2"]
		if readings.has("LW-2"):
			check(spring.rise>readings["LW-2"].rise*1.5 and spring.feet>readings["LW-2"].feet*1.5,"More vertical travel than standard knee")
		if readings.has("limited"):
			check(spring.rise>readings.limited.rise+.015 and spring.watts>readings.limited.watts+150.,"Shorter hop on smaller supply")
	if readings.has("LW-1") and readings.has("LW-3"):
		check(readings["LW-1"].watts<readings["LW-3"].watts*.6,"Scout costs less to move than reinforced")
	print("B.7.7 walker trials · %d checks · %d failures"%[checks,failures])
	quit(int(failures>0))

func walk(machine: Dictionary,model: String) -> void:
	var body: RigidBody3D = machine.root
	var leg: VehicleModule = machine.roles.leg[0]
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	var gait: OemGait = world.robotics.gait
	for i in 90: await physics_frame
	var start := body.global_position
	var forward: Vector3 = -machine.cluster.global_basis.z.slide(Vector3.UP).normalized()
	var feet := Vector2(INF,-INF)
	var upright := 1.
	var cruising := start
	var initial: float = machine.batteries[0].charge_wh
	send(KEY_W,true)
	for i in 108:
		await physics_frame
		var y: float = rig.datum.global_position.y
		feet = Vector2(minf(feet.x,y),maxf(feet.y,y))
		upright = minf(upright,body.global_basis.y.y)
		if i==47: cruising = body.global_position
	send(KEY_W,false)
	var speed := forward.dot(body.global_position-cruising)
	var travel := forward.dot(body.global_position-start)
	var watts: float = (initial-machine.batteries[0].charge_wh)*2000.
	for i in 105:
		await physics_frame
		if model=="LW-2H" and (i%15==0 or i==104):
			print("Sprint coast ",i," · ",body.global_position," up ",body.global_basis.y.y," support ",gait.supported)
	var height := body.global_position.y
	var peak := height
	var airborne := 0
	var coil := 1.
	send(KEY_SPACE,true)
	for i in 130:
		await physics_frame
		peak = maxf(peak,body.global_position.y)
		upright = minf(upright,body.global_basis.y.y)
		if gait.supported==0: airborne += 1
		if rig.family=="LD-2": coil = minf(coil,rig.joints[1].get_node("Accumulator").scale.y)
		if i==5: send(KEY_SPACE,false)
	print("%s · %.1f kg · %.1f kg rated · %.2f W · %.3f m/s · %.3f m · foot %.1f mm · jump %.1f mm · air %d · up %.3f · %s"%[
		model,machine.mass_kg,2.*leg.rated_capacity_kg,watts,speed,travel,1000.*(feet.y-feet.x),1000.*(peak-height),airborne,upright,gait.status])
	check(upright>.87 and gait.supported==2,"Stand after "+model)
	check(speed>.15 and feet.y-feet.x>.005 and watts>250.,"Walk "+model)
	if rig.family=="LD-2":
		check(airborne>12 and peak-height>.12 and coil<.95,"Wind, jump, clear deck and land "+model)
		if model=="LD-2": await overhead(body,machine.cluster)
	readings[model] = {"rise":peak-height,"feet":feet.y-feet.x,"speed":speed,"watts":watts}
