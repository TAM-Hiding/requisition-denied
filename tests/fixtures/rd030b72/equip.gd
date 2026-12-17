extends "res://tests/fixtures/rd030b71/carrier.gd"
## Isolate grip retention from the camera, aiming, hotbar and transfer tests.
const GunLock := preload("res://scripts/robotics/equipped_gun.gd")

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 12: await physics_frame
	var kit := preload("res://scripts/scrap/service_carrier.gd").new().order(world.scrap_supply)
	check(kit.ok,kit.error)
	if kit.ok: await retention(kit.parts)
	world.queue_free()
	await process_frame
	print("B.7.2 handle lock · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func retention(stock: Array) -> void:
	for i in 120: await physics_frame
	var pilot: OemPilot = world.optics.pilot
	var machine: Dictionary = world.machines.describe(stock[0])
	check(pilot.start(machine.cluster).is_empty(),"Pilot equipped carrier")
	for i in 60: await physics_frame
	machine = world.machines.describe(stock[0])
	var tool := stock[13] as FasteningTool
	var lock := pilot.gun
	var old := tool.global_transform
	check(not lock.equip(world.bolt_tool,machine).is_empty(),"Reject remote tool")
	var denied := machine.duplicate()
	denied.oem_powered = false
	check(not lock.equip(tool,denied).is_empty(),"Reject unpowered pickup")
	var obstruction := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	collider.shape = SphereShape3D.new()
	collider.shape.radius = .045
	obstruction.add_child(collider)
	world.add_child(obstruction)
	var palm: Marker3D = pilot.arm.get_meta(&"oem_rig").datum
	obstruction.global_position = palm.global_position.lerp(tool.to_global(FasteningTool.HANDLE_CENTER),.5)
	world.fastening.sync_body_transform(obstruction)
	check(not lock.equip(tool,machine).is_empty(),"Reject blocked handle path")
	obstruction.global_transform = lock.grip_pose()
	world.fastening.sync_body_transform(obstruction)
	check(not lock.equip(tool,machine).is_empty(),"Reject obstructed receiver")
	check(tool.global_transform==old and not tool.has_meta(GunLock.OWNER),"Failure preserves tool and pose")
	obstruction.global_position = Vector3(0,20,0)
	world.fastening.sync_body_transform(obstruction)
	var issue := lock.equip(tool,machine)
	check(issue.is_empty(),"Pickup · "+issue)
	if not issue.is_empty(): return
	check(not GunLock.new(pilot.arm).equip(tool,machine).is_empty(),"Reject another claim on gun")
	check(not tool.freeze and tool.mass==3. and tool.collision_layer==1 and not tool.storage_owner,"Single dynamic world body")
	var peak := 0.
	var angle := 0.
	var start: Vector3 = stock[0].global_position
	var travel := 0.
	press(KEY_W,true)
	for i in 180:
		if i==60:
			press(KEY_W,false)
			press(KEY_S,true)
		if i==120: press(KEY_S,false)
		# A short torque about the barrel probes the locked hinge axis.
		if i==145: tool.apply_torque_impulse(tool.global_basis.z*.12)
		await physics_frame
		var pose := lock.grip_pose()
		peak = maxf(peak,pose.origin.distance_to(tool.global_position))
		angle = maxf(angle,rad_to_deg(pose.basis.get_rotation_quaternion().angle_to(tool.global_basis.get_rotation_quaternion())))
		travel = maxf(travel,start.distance_to(stock[0].global_position))
	print("Travel %.3f m · peak grip error %.3f mm / %.3f degrees" % [travel,peak*1000.,angle])
	check(travel>.10 and peak<.008 and angle<2.,"Hold through driving and braking")
	var before := tool.global_transform
	obstruction.global_transform = before
	world.fastening.sync_body_transform(obstruction)
	tap(KEY_X)
	check(pilot.equipped==tool and tool.global_transform==before,"Blocked X preserves ownership")
	obstruction.free()
	tap(KEY_X)
	check(not pilot.equipped and tool.global_transform==before,"X drops without teleport")
	check(not tool.has_meta(GunLock.OWNER) and not lock.jaw.has_node("HandlePads") and lock.jaw not in tool.get_collision_exceptions(),"Release clears lock, pads and collision exceptions")
	check(lock.equip(tool,machine).is_empty(),"Reacquire released tool")
	check(not lock.tick(machine,0.,.016).is_empty() and not lock.item and not tool.has_meta(GunLock.OWNER),"Loss of grip power frees real world gun")
	# Exercise teardown with live joint endpoints and no graceful pilot exit.
	check(lock.equip(tool,machine).is_empty(),"Reacquire for teardown")
