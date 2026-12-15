extends "res://tests/fixtures/rd030b/gait.gd"
## A fixed sample window after acceleration. Compare the same catalog machines
## and input sequence against the parent commit using this identical fixture.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for variant: int in [10,11,12,4,111,112]:
		if OS.get_cmdline_user_args().size() and not str(variant) in OS.get_cmdline_user_args(): continue
		await physics_frame
		var kit := OemPlatform.assemble(world.scrap_supply,variant%100)
		check(kit.ok,"Build %d" % variant)
		if not kit.ok: continue
		var machine: Dictionary = world.machines.describe(kit.parts[0])
		var carrier: RigidBody3D = machine.root
		var leg: VehicleModule = machine.roles[&"leg"][0]
		var rig: Dictionary = leg.get_meta(&"oem_rig")
		var half: Vector2 = [Vector2(.032,.032), Vector2(.068,.1225), Vector2(.139,.205)][leg.stage-1]
		if variant == 111: carrier.mass += 320.
		if variant == 112:
			carrier.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
			carrier.center_of_mass += Vector3.RIGHT*.035
		check(world.optics.pilot.start(machine.cluster).is_empty(),"Start")
		for i in 72: await physics_frame
		var ignore: Array[RID] = []
		for island in machine.roots: ignore.append(island.get_rid())
		var foot: Vector3 = rig.datum.global_position
		var query := PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.15,foot+Vector3.DOWN*.50,1,ignore)
		var hit := carrier.get_world_3d().direct_space_state.intersect_ray(query)
		check(not hit.is_empty(),"Hall floor")
		var floor_y: float = hit.position.y
		key(KEY_W,true)
		for i in 60: await physics_frame
		var start := carrier.global_position
		var charge: float = machine.batteries[0].charge_wh
		var low := 1.
		var grounded := 0
		var prev: Vector3 = rig.datum.global_position
		var slip := 0.
		var stance := 0
		var excursions := []
		var lift := []
		var heights := []
		var joints := []
		for j in rig.angles.size(): joints.append([])
		for i in 180:
			await physics_frame
			var basis: Basis = rig.datum.global_basis
			var at: Vector3 = rig.datum.global_position
			var clearance := at.y-floor_y-absf(basis.x.y)*half.x-absf(basis.z.y)*half.y
			lift.append(clearance)
			excursions.append(leg.global_position.z-at.z)
			heights.append(carrier.global_position.y)
			low = minf(low,-leg.global_basis.y.y)
			grounded += int(world.robotics.gait.supported > 0)
			if rig.joints.back().get_contact_count():
				stance += 1
				slip += absf(at.z-prev.z)
			prev = at
			for j in joints.size(): joints[j].append(rig.angles[j])
			if OS.has_environment("STRIDE_TRACE"): print("S ",variant," ",i," ",excursions.back()," ",clearance," ",rig.angles)
		key(KEY_W,false)
		var speed := (start.z-carrier.global_position.z)/3.
		var watts: float = (charge-machine.batteries[0].charge_wh)*1200.
		var spans := joints.map(func(values): return snappedf(values.max()-values.min(),.1))
		print("Trial %d fore-aft %.0f mm clear %.0f mm heave %.0f mm speed %.3f m/s grounded %d/180 minimum up %.3f draw %.0f W slip %.3f m/s angles " % [variant,1000*(excursions.max()-excursions.min()),1000*lift.max(),1000*(heights.max()-heights.min()),speed,grounded,low,watts,slip*60/maxi(1,stance)],spans)
		check(grounded>=165 and low>.9,"Stable %d" % variant)
		check(speed>.2 and watts>4,"Powered advance %d" % variant)
		if variant!=4:
			check(excursions.max()-excursions.min()>.24,"Extended stride %d" % variant)
			check(lift.max()>.035 and stance>10,"Clear and replant %d" % variant)
			check(slip*60/maxi(1,stance)<.53,"Limit fore-aft slip %d" % variant)
			if leg.stage == 2:
				check(spans[0]>35 and spans[1]>48 and spans[2]>35,"LS-2 hip, knee and ankle range")
				check(excursions.max()-excursions.min()>.42 and lift.max()>.075,"LS-2 long step and toe clearance")
			if leg.stage==3:
				check(spans[2]>18,"Digitigrade hock travel")
		world.optics.finish()
		for part in kit.parts: part.queue_free()
		await process_frame
	world.queue_free()
	await process_frame
	print("Stride: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
