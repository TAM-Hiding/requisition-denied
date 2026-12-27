extends "res://tests/fixtures/rd030b73/stride.gd"
## One Hall Q order. Use the stand between sorties, without respawning or
## moving the carrier by hand. The terminal and E dialog have a separate test.
const Department := preload("res://scripts/scrap/service_department.gd")
const Exchange := preload("res://scripts/robotics/rack_exchange.gd")
const MeshCapture := preload("res://tests/fixtures/rd030b76/mesh_capture.gd")
var output := OS.get_environment("RD77_MODELS")

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await ticks(12)
	var kit := Department.order(world.scrap_supply)
	check(kit.ok,"Hall Q delivery "+kit.error)
	if kit.ok:
		await ticks(90)
		if not output.is_empty():
			var bay: Transform3D = kit.parts[9].global_transform.translated_local(Vector3.RIGHT*1.44)
			check(MeshCapture.save(output.path_join("station.json"),kit.parts,bay)==OK,"Capture Q")
		await route(kit.parts)
	kit.clear()
	world.queue_free()
	await ticks(8)
	print("B.7.7 service walks · %d checks · %d failures"%[checks,failures])
	quit(int(failures>0))

func ticks(frames: int) -> void:
	for i in frames: await physics_frame

func route(parts: Array) -> void:
	var bench := Exchange.new(world,parts[9])
	var bolts: int = world.fastening.installed_count()
	var frame: VehicleModule = parts[0]
	var home := frame.global_position
	for family in ["LW-1","LW-3","LD-2","LW-2"]:
		var problem := bench.exchange({"legL":family,"legR":family})
		check(problem.is_empty(),"Fit "+family+" pair · "+problem)
		if problem: return
		await ticks(48)
		var machine: Dictionary = world.machines.describe(frame)
		check(world.fastening.installed_count()==bolts,"All fasteners retained")
		check(machine.roles.leg.size()==2 and machine.roles.leg.all(func(leg):
			return leg.get_meta(&"oem_rig").family==family),"Complete pair "+family)
		if family=="LW-2":
			check(parts[1] in machine.members and parts[3] in machine.members and frame.global_basis.y.y>.99,"Restore both original serials")
			return
		check(world.optics.pilot.start(machine.cluster).is_empty(),"Pilot from Q · "+family)
		await ticks(24)
		var before := frame.global_position
		var goal: Vector3 = -machine.cluster.global_basis.z.slide(Vector3.UP).normalized()
		var rise := 0.
		var charge: float = machine.batteries[0].charge_wh
		if family=="LD-2":
			send(KEY_SPACE,true)
			for i in 112:
				await physics_frame
				if i==5: send(KEY_SPACE,false)
				rise = maxf(rise,frame.global_position.y-before.y)
			check(rise>.08 and world.robotics.gait.supported==2,"Powered Springheel takeoff and landing")
		var duration := 48 if family=="LD-2" else 72
		send(KEY_W,true)
		await ticks(duration)
		send(KEY_W,false)
		await ticks(48)
		var distance := goal.dot(frame.global_position-before)
		check(distance>.12 and frame.global_basis.y.y>.94,"Forward clearance "+family)
		if not output.is_empty():
			check(MeshCapture.save(output.path_join("frame-"+family+".json"),machine.members,frame.global_transform)==OK,"Capture "+family)
		send(KEY_S,true)
		# The reinforced pair accelerates much more slowly in reverse.
		# Release on approach to the starting line, then settle on contact.
		for i in 190:
			await physics_frame
			if goal.dot(frame.global_position-home)<.065: break
		send(KEY_S,false)
		await ticks(70)
		var offset := frame.global_position.distance_to(home)
		var spent: float = charge-machine.batteries[0].charge_wh
		print("%s · %.1f kg · advance %.3f m · return error %.3f m · rise %.1f mm · %.3f Wh · up %.4f"%[
			family,machine.mass_kg,distance,offset,1000.*rise,spent,frame.global_basis.y.y])
		check(offset<.20 and frame.global_basis.y.y>.98 and spent>0.,"Return to Q under power "+family)
		world.optics.finish()
		await ticks(42)
