extends "res://tests/fixtures/rd030b/gait.gd"
## Free-floor repeat, standard RF-II frame and hand tools. Only the matched
## pair of cartridges is exchanged between runs. Inputs use the live viewport.
func run() -> void:
	for family in ["LW-1","LW-2","LW-3"]:
		if OS.get_cmdline_user_args().size() and not family in OS.get_cmdline_user_args(): continue
		world = preload("res://scenes/facility.tscn").instantiate()
		root.add_child(world)
		current_scene = world
		while not world.world_ready: await physics_frame
		var plan := OemPlatform.preview(10)
		for i in [1,3]:
			for entry in OemLimbs.wayfarer_legs():
				if entry.leg_family==family and entry.handedness==plan[i].entry.handedness: plan[i].entry=entry
		var kit := OemPlatform.assemble_plan(world.scrap_supply,plan,AABB(Vector3(-.575,0,-.75),Vector3(1.15,2.1,1.31)))
		check(kit.ok,"Build "+family+" "+kit.error)
		if kit.ok:
			var machine: Dictionary = world.machines.describe(kit.parts[0])
			check(world.optics.pilot.start(machine.cluster).is_empty(),"Pilot "+family)
			await drive(machine,family)
			world.optics.finish()
		world.queue_free()
		await process_frame
	print("B.7.3 walking · %d checks · %d failures"%[checks,failures])
	quit(int(failures>0))

func send(code: Key,down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode=code
	ev.keycode=code
	ev.pressed=down
	root.push_input(ev,true)

func drive(machine: Dictionary,family: String) -> void:
	var root_body: RigidBody3D = machine.root
	var leg: VehicleModule = machine.roles.leg[0]
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	for i in 72: await physics_frame
	for action in [KEY_W,KEY_D,KEY_RIGHT,KEY_S]:
		var origin := root_body.global_position
		var basis: Basis = machine.cluster.global_basis
		var low := 1.
		var lowest := origin.y
		var high := origin.y
		var slip := 0.
		var plant := 0
		var prior: Vector3 = rig.datum.global_position
		var excursion := Vector2(INF,-INF)
		var highest := 0.
		var start: float = machine.batteries[0].charge_wh
		send(action,true)
		for i in 108:
			await physics_frame
			var at: Vector3 = rig.datum.global_position
			if rig.joints.back().get_contact_count()>0:
				slip += (at-prior).slide(Vector3.UP).length()
				plant += 1
			prior=at
			var x := leg.to_local(at).x
			excursion=Vector2(minf(excursion.x,x),maxf(excursion.y,x))
			highest=maxf(highest,at.y)
			low=minf(low,-leg.global_basis.y.y)
			lowest=minf(lowest,root_body.global_position.y)
			high=maxf(high,root_body.global_position.y)
		send(action,false)
		var watts: float = (start-machine.batteries[0].charge_wh)*2000.
		var stop := root_body.global_position
		var shift := basis.inverse()*(stop-origin)
		var angle := basis.z.signed_angle_to(machine.cluster.global_basis.z,Vector3.UP)
		for i in 90: await physics_frame
		print("STRIDE ",family," ",OS.get_keycode_string(action)," kg ",machine.mass_kg," mean m/s ",shift/1.8," yaw deg ",rad_to_deg(angle)," range x m ",excursion.y-excursion.x," lift m ",highest," heave m ",high-lowest," slip m/s ",slip*60/maxi(plant,1)," overrun m ",stop.distance_to(root_body.global_position)," watts ",watts," up ",low," ",world.robotics.gait.status)
		check(low>.90 and root_body.global_basis.y.y>.90,"Stable "+family)
		if low<.85: return
		match action:
			KEY_W: check(shift.z<-.25,"Forward "+family)
			KEY_D: check(shift.x>.15 and excursion.y-excursion.x>.015,"Lateral placement "+family)
			KEY_RIGHT: check(angle<-.15,"Turn "+family)
			KEY_S: check(shift.z>.12,"Reverse "+family)
	if family=="LW-2": await overhead(root_body,machine.cluster)

func overhead(trunk: RigidBody3D,cluster: VehicleModule) -> void:
	var height := trunk.global_position.y
	send(KEY_ALT,true)
	send(KEY_ALT,false)
	for i in 130: await physics_frame
	var low := trunk.global_position.y
	check(height-low>.025,"Fold legs before entering confined space")
	var top := low
	for shape in world.fastening.active_shapes(trunk):
		var box := ContainerPacking.shape_bounds(shape.shape,shape.global_transform)
		top = maxf(box.end.y,top)
	var beam := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var solid := BoxShape3D.new()
	solid.size = Vector3(1.5,.04,1.5)
	collider.shape = solid
	beam.add_child(collider)
	world.add_child(beam)
	beam.global_position = Vector3(trunk.global_position.x,top+.035,trunk.global_position.z)
	for i in 3: await physics_frame
	send(KEY_ALT,true)
	send(KEY_ALT,false)
	send(KEY_SPACE,true)
	send(KEY_SPACE,false)
	for i in 85: await physics_frame
	var gait: OemGait = world.robotics.gait
	print("CEILING ",height," folded ",low," blocked ",trunk.global_position.y," ",gait.status)
	check(gait.status.begins_with("Ceiling") and trunk.global_position.y-low<.015,"Refuse extension under beam")
	check(gait._jump_wait==0. and gait._compression==0.,"Inhibit jump")
	world.optics.finish()
	for i in 50: await physics_frame
	check(world.robotics.balancing(cluster) and absf(trunk.global_position.y-low)<.015,"Stay folded after releasing control")
	check(world.optics.pilot.start(cluster).is_empty(),"Take control under beam")
	for i in 30: await physics_frame
	check(gait.status.begins_with("Ceiling") and absf(trunk.global_position.y-low)<.015,"Stay folded on re-entry")
	beam.queue_free()
	for i in 130: await physics_frame
	check(absf(height-trunk.global_position.y)<.02,"Recover when beam removed")
