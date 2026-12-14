extends "res://tests/fixtures/rd030b/skis.gd"
## Put the only power source on the far side of three bearings.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	center = world.get_node("EngineeringTestHall").to_global(Vector3(2,0,5))
	graph = world.fastening
	var base := stock("flat_plate_750mm",center+Vector3.UP*.009)
	var leg := stock("oem_leg_2_left",center+Vector3.UP*.018)
	bolt(leg,base,leg.to_global(Vector3(.062,.026,-.062)))
	var vc := stock("veh_cluster",center+Vector3(.23,.026,0)) as VehicleModule
	bolt(vc,base,vc.to_global(Vector3(.108,.019,0)))
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	var foot: RigidBody3D = rig.joints.back()
	var sole: Vector3 = rig.datum.global_position
	var deck := stock("flat_plate_750mm",sole+Vector3.UP*.009)
	bolt(deck,foot,sole+Vector3(0,.032,.07))
	var pack := stock("veh_battery_1",sole+Vector3(-.20,.026,0))
	bolt(pack,deck,pack.to_global(Vector3(-.129,.019,0)))
	var data: Dictionary = world.machines.describe(pack)
	check(data.controlled and data.cluster == vc and data.root == graph.physics_root(base),"Electrical path through pivot")
	check(data.roots.size()==1+rig.joints.size() and data.batteries==[pack],"Distinct islands, one pack")
	var mass := 0.0
	for member in data.members: mass += graph.uncombined_mass(member)
	check(is_equal_approx(mass,data.mass_kg),"Count each stock article and link once")
	check(graph.joint_conflict(deck,base) and not graph.joint_conflict(deck,pack),"Deny bearing short circuit, permit reinforcement")
	check(world.machines.assemblies().filter(func(domain): return pack in domain.members).size()==1,"One debit domain")
	var initial: float = pack.charge_wh
	for tick in 30: await physics_frame
	var watts: float = (initial-pack.charge_wh)*7200
	print("Across bearings ",watts," W · ",mass," kg")
	check(absf(watts-4.) < .15,"Only one standby debit")
	# Curtail actuator effort when available output falls under rated demand.
	var sample: Dictionary = world.machines.assembly(pack)
	var rating: float = pack.power_w
	leg.pose_goal = .5
	pack.power_w = MachinePower.STANDBY_W + leg.power_w*.25
	MachinePower.sample(sample,1./60.)
	check(is_equal_approx(sample.oem_scale,.25) and is_equal_approx(sample.oem_w,leg.power_w*.25),"25 percent available motor effort")
	pack.power_w = rating
	leg.pose_goal = 0
	world.robotics.act(vc,&"rotate_forward")
	check(world.machines.describe(pack).forward.dot(vc.global_basis.x)>.999,"Configure reference from controller")
	var second := stock("veh_cluster",deck.to_global(Vector3(.214,.017,0)),deck.global_basis)
	bolt(second,deck,second.to_global(Vector3(.108,.019,0)))
	check(world.machines.describe(vc).clusters.size()==2 and not world.machines.describe(pack).controlled,"Controller conflict across bearings")
	if not failures:
		check(graph.remove(graph.between(second,deck).bolts.front()),"Remove remote controller")
		check(world.machines.describe(pack).controlled,"Single authority restored")
		check(graph.remove(graph.between(foot,deck).bolts.front()),"Unbolt weighted foot")
		check(not world.machines.describe(vc).controlled and pack not in world.machines.members_of(leg),"Immediate split removes supply")
	world.queue_free()
	for tick in 3: await physics_frame
	print("RD-030B domain %d checks, %d failures" % [checks, failures])
	quit(int(failures>0))
