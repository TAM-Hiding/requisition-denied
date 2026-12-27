extends "res://tests/fixtures/rd030a/platform.gd"
## Isolated Jolt fixture. A clamped shoulder and real gun measure physical
## bore error independent of movement, sight acquisition and UI dispatch.
const Lock := preload("res://scripts/robotics/equipped_gun.gd")
const Aim := preload("res://scripts/robotics/manipulator_tool.gd")

func run() -> void:
	var world := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	world.robotics.set_physics_process(false)
	var tools := []
	for entry in OemCatalog.entries():
		if entry.kind!="arm" or entry.get("arm_family","WA-1")!="WA-1": continue
		var arm := VehicleModule.new()
		arm.definition = ObjectDefinition.new()
		arm.definition.object_id = entry.recipe
		arm.configure(entry)
		var side: int = entry.handedness
		var shoulder := Basis(Vector3.UP*side,Vector3.RIGHT*side,Vector3.FORWARD)
		var heading := Basis(Vector3.UP,.42*side)
		arm.transform = Transform3D(heading*shoulder,Vector3(4*tools.size(),30,0))
		root.add_child(arm)
		arm.freeze = true
		var lock := Lock.new(arm)
		var aim := Aim.new()
		aim._arm = arm
		aim._blend = 1.
		var supply: ScrapSupply = world.scrap_supply
		var tool := supply.create_article(supply.equipment_catalog[4],supply.next_id,lock.grip_pose()) as FasteningTool
		var data := {"controlled":true,"owner":"Remote pilot","oem_powered":true,"oem_scale":1.,"members":[arm],"roots":[arm]}
		var reason := lock.equip(tool,data,true)
		check(reason.is_empty(),"Fixture draw "+reason)
		if reason: continue
		check(tool.global_basis.y.dot(Vector3.UP)>.85,"Upright gun on side plate")
		tools.append([arm,tool,lock,aim,data,heading])
	check(tools.size()==6,"Both hands of the six original general manipulators")
	for point in [Vector3(.40,-.13,-.56),Vector3(.18,.32,-1.45),Vector3(-.23,-.52,-1.18),Vector3(.42,.02,-1.05)]:
		for row in tools:
			var arm: VehicleModule = row[0]
			var side: int = arm.get_meta(&"oem_rig").hand
			var origin := arm.to_global(OemLimbs.anchor(arm.stage,true,0).origin)
			var aim = row[3]
			var delta := Vector3(-side*point.x,point.y,point.z)*(1.5 if arm.stage==3 else 1.)
			aim._target = {"position":origin+row[5]*delta,"collider":null}
		for tick in 165:
			for row in tools:
				row[3]._track(row[4],row[2].seat)
				OemLimbs.drive(row[0],1./60.,1.)
			await physics_frame
		for row in tools:
			var arm: VehicleModule = row[0]
			var gun: FasteningTool = row[1]
			var offset: Vector3 = row[3]._target.position-gun.to_global(FasteningTool.MUZZLE)
			var direction := -gun.global_basis.z
			var error := direction.cross(offset).length()
			var reference := Vector3.UP.slide(direction).normalized()
			var roll := rad_to_deg(reference.angle_to(gun.global_basis.y))
			print(arm.definition.object_id," ",point," mm %.3f roll %.3f° range %.3f m" % [error*1000.,roll,direction.dot(offset)])
			check(roll<1.,"Roll stabilized")
			check(error<.010 and direction.dot(offset)>0,"Bore on work")
	for row in tools:
		row[2].release()
		row[0].queue_free()
	world.queue_free()
	await process_frame
	print("B.7.3 powered wrists · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))
