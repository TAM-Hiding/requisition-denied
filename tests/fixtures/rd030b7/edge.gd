extends "res://tests/fixtures/rd030b/gait.gd"
## Place a complete stock biped on a narrow shelf. No floor under
## the projected step, then no support under either foot.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	var kit := OemPlatform.assemble(world.scrap_supply,10)
	check(kit.ok,"Stock service biped")
	if not kit.ok:
		quit(1)
		return
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	var center := Vector3.ZERO
	var graph: FasteningSystem = world.fastening
	for island in machine.roots:
		island.global_position += Vector3.UP
		graph.sync_body_transform(island)
	for leg in machine.roles[&"leg"]:
		center += leg.get_meta(&"oem_rig").datum.global_position*.5
	center.y = world.get_node("EngineeringTestHall").global_position.y+1.
	var shelf := StaticBody3D.new()
	var pad := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.5,.10,.42)
	pad.shape = box
	shelf.add_child(pad)
	world.add_child(shelf)
	shelf.global_position = center-Vector3.UP*.05
	graph.sync_body_transform(shelf)
	var pilot: OemPilot = world.optics.pilot
	check(pilot.start(machine.cluster).is_empty(),"Pilot raised machine")
	for tick in 90: await physics_frame
	var gait: OemGait = world.robotics.gait
	var body := machine.root as RigidBody3D
	var start := body.global_position
	check(gait.supported == 2,"Both soles on shelf")
	key(KEY_W,true)
	for tick in 60: await physics_frame
	var travel := start.distance_to(body.global_position)
	print("Shelf ",gait.status," drift ",travel)
	check(gait.status == "No safe landing" and travel < .04,"Refuse open step")
	shelf.queue_free()
	for tick in 12: await physics_frame
	check(gait.supported == 0 and gait.last_torque.is_zero_approx(),"No contact torque in flight")
	check(body.linear_velocity.y < -1.,"Drops after support removal")
	key(KEY_W,false)
	world.optics.finish()
	world.queue_free()
	await process_frame
	print("B.7 ledge · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
