extends "res://tests/fixtures/rd030b73/bay.gd"
## Input goes through the same HUD as Hall N. Angles in this fixture are
## positive to the right, mirroring the normalized pilot yaw command.
var vc_id := ""
var vc: VehicleModule

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await wait_ticks(15)
	optic = world.optics
	pilot = optic.pilot
	var order := Bay.new().order(world.scrap_supply)
	check(order.ok,"N "+order.error)
	if order.ok:
		parts.assign(order.parts)
		await wait_ticks(65)
		vc = world.machines.describe(parts[0]).cluster
		vc_id = WorldEntities.id_for(vc)
		check(pilot.start(vc).is_empty(),"Pilot LW-2")
		if pilot.control: await exercise()
	world.queue_free()
	await process_frame
	if not saved.is_empty(): await reload_mode()
	await cart()
	await cart(true)
	print("B.7.4 steering · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func look(right: float,up := 0.) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(deg_to_rad(right),-deg_to_rad(up))/optic.actor.mouse_sensitivity
	event.screen_relative = event.relative
	root.push_input(event,true)

func heading() -> Vector3:
	return world.machines.describe(vc).forward.slide(Vector3.UP).normalized()

func turn_from(start: Vector3) -> float:
	return -rad_to_deg(start.signed_angle_to(heading(),Vector3.UP))

func exercise() -> void:
	var steer = optic.steering
	check(steer.label()=="Locked" and vc.pilot_steering==-1,"Default steering on LW-2")
	tap(KEY_Z)
	tap(KEY_Z)
	check(steer.label()=="Follow","Glance mode selection")
	shift_key(KEY_Y)
	check(optic.precision_walk and optic.camera_relative,"Precision walk leaves movement reference unchanged")
	await wait_ticks(30)
	var start := heading()
	look(27.,77.)
	await wait_ticks(26)
	for i in 10:
		look(2. if i%2==0 else -2.)
		await wait_ticks(2)
		check(steer.command==0.,"Small glances are free")
	check(absf(turn_from(start))<2.,"Pitch and subthreshold jitter keep chassis still")
	look(38.)
	var last: float = steer.command
	var slew := 0.
	var gaze := Vector3.ZERO
	var drift := 0.
	for i in 185:
		await physics_frame
		slew = maxf(slew,absf(steer.command-last))
		last = steer.command
		if i==18: gaze = -optic.camera.global_basis.z
		if i>18 and i<110: drift = maxf(drift,rad_to_deg(gaze.angle_to(-optic.camera.global_basis.z)))
		if i%30==0: print("Follow ",i," heading ",turn_from(start)," residual ",rad_to_deg(steer.residual)," drive ",steer.command," ",steer.reason)
	print("Gaze drift ° ",drift," slew ",slew)
	check(slew<=.0501,"Bounded yaw slew")
	check(drift<2.,"Keep world gaze at steep pitch through turn")
	check(absf(65.-turn_from(start))<11. and absf(steer.command)<.01,"Settle near the look direction")
	tap(KEY_Z)
	check(steer.label()=="Locked" and "Locked" in pilot.readout(),"Pilot key and HUD cue")
	start = heading()
	await wait_ticks(12)
	check(absf(turn_from(start))<2.,"Mode selection does not turn")
	look(-17.,-77.)
	await wait_ticks(148)
	print("Locked ",turn_from(start)," residual ",rad_to_deg(steer.residual))
	check(absf(turn_from(start)+17.)<4.,"Locked responds to small yaw")
	var initial_sight := -optic.camera.global_basis.z.slide(Vector3.UP).normalized()
	for i in 45:
		look(1.2)
		await physics_frame
	await wait_ticks(5)
	var sight := -optic.camera.global_basis.z.slide(Vector3.UP).normalized()
	var sweep := -rad_to_deg(initial_sight.signed_angle_to(sight,Vector3.UP))
	print("Mouse sweep 54° · measured ",sweep)
	check(absf(sweep-54.)<2.,"Continuous input excludes chassis spin")
	press(KEY_LEFT,true)
	await wait_ticks(8)
	check(pilot.yaw<0. and steer.command==0.,"Manual turn wins")
	press(KEY_LEFT,false)
	await wait_ticks(22)
	check(steer.command==0. and steer.residual==0.,"Released manual input discards request")
	for i in 3:
		tap(KEY_C)
		look(80.)
		await wait_ticks(7)
		check(optic.external and steer.command==0.,"Orbit does not turn in "+steer.label())
		tap(KEY_C)
		tap(KEY_Z)
	tap(KEY_M)
	look(72.)
	await wait_ticks(10)
	tap(KEY_M)
	await wait_ticks(4)
	check(steer.command==0.,"No steering in engineering or on exit")
	tap(KEY_T)
	await wait_ticks(2)
	check(world.get_node("InteractionUI").inventory.construct_pilot==pilot,"Mounted inventory open")
	look(44.)
	await wait_ticks(4)
	check(steer.command==0.,"UI motion does not steer")
	tap(KEY_T)
	await wait_ticks(4)
	check(steer.command==0. and not world.get_node("InteractionUI").inventory.construct_pilot,"No delayed steering on UI close")
	# A blocked spin is emulated on the test body only. The steering
	# controller cannot read this joint lock and must measure the stall.
	var frame: RigidBody3D = world.machines.describe(vc).root
	frame.axis_lock_angular_y = true
	look(54.)
	await wait_ticks(43)
	print("Blocked ",pilot.readout())
	check("Turn blocked" in pilot.readout() and absf(steer.residual)>.6,"Blocked turn reports residual")
	await wait_ticks(55)
	check(steer.command==0.,"No indefinite effort into a stop")
	frame.axis_lock_angular_y = false
	await wait_ticks(15)
	check(steer.command==0.,"Unblocking cannot resume a cancelled turn")
	tap(KEY_Z)
	check(steer.label()=="Independent","Independent selected")
	start = heading()
	look(194.)
	await wait_ticks(58)
	check(steer.command==0. and absf(turn_from(start))<2.,"Independent full pan")
	var controls = optic.actor.placement.mechanical_settings
	var config: Dictionary = controls.values.duplicate(true)
	config.controls.pilot_steering_key = "Semicolon"
	check(controls.apply(config).is_empty(),"Remap action")
	tap(KEY_Z)
	check(steer.label()=="Independent","Former binding is free")
	tap(KEY_SEMICOLON)
	check(steer.label()=="Follow","Updated binding")
	shift_key(KEY_SEMICOLON)
	check(steer.is_locked() and vc.pilot_steering==-1,"Shift with the remapped key clears preference")
	tap(KEY_SEMICOLON)
	tap(KEY_SEMICOLON)
	config.controls.pilot_steering_key = "Z"
	controls.apply(config)
	# Reverse the requested translation and the head while walking.
	tap(KEY_Y)
	press(KEY_W,true)
	look(50.)
	await wait_ticks(23)
	check(steer.command>.25 and pilot.move.y>0.,"Walking right turn")
	press(KEY_W,false)
	press(KEY_S,true)
	look(-100.)
	await wait_ticks(35)
	check(steer.command<-.25 and pilot.move.y<0.,"Reverse while turning left")
	press(KEY_S,false)
	tap(KEY_C)
	tap(KEY_C)
	await wait_ticks(35)
	look(181.)
	await wait_ticks(4)
	check(steer.command<0. and steer.residual<0.,"Shortest turn around 180°")
	tap(KEY_Z)
	tap(KEY_Z)
	optic.finish()
	check(pilot.start(vc).is_empty() and steer.label()=="Independent","Per-controller reentry")
	var snapshot := WorldPersistence.capture(world)
	var issue := WorldPersistence.validate(snapshot.data) if snapshot.ok else String(snapshot.error)
	check(issue.is_empty(),"Save pilot choice "+issue)
	if issue.is_empty():
		saved = JSON.parse_string(JSON.stringify(snapshot.data,"",false,true))
		var old := saved.duplicate(true)
		old.entities.records[vc_id].erase("pilot_steering")
		check(WorldPersistence.validate(old).is_empty(),"Optional for older saves")
		old.entities.records[vc_id].pilot_steering = 3
		check(not WorldPersistence.validate(old).is_empty(),"Reject unknown VC mode")
	optic.finish()

func reload_mode() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.pending_world = saved
	root.add_child(world)
	current_scene = world
	var issue: String = await world.world_restored
	check(issue.is_empty(),"Continue "+issue)
	if issue.is_empty():
		await wait_ticks(40)
		vc = WorldEntities.resolve(world,vc_id) as VehicleModule
		optic = world.optics
		check(optic.pilot.start(vc).is_empty() and optic.steering.label()=="Independent","Reload choice")
		check(optic.steering.residual==0. and optic.steering.command==0.,"No turn request restored")
		shift_key(KEY_Z)
		check(vc.pilot_steering==-1 and optic.steering.is_locked(),"Reset saved choice to hardware default")
		check(not optic.precision_walk,"Precision walk cleared on reentry")
		var start := heading()
		look(45.)
		await physics_frame
		check(optic.steering.command>0.,"Locked heading demand within first physics update")
		await wait_ticks(130)
		print("Normal walk Locked 45° ",turn_from(start)," residual ",rad_to_deg(optic.steering.residual))
		check(absf(turn_from(start)-45.)<5.,"Normal walk follows mouse")
		optic.finish()
	world.queue_free()
	await process_frame

func cart(stationary := false) -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await wait_ticks(12)
	optic = world.optics
	pilot = optic.pilot
	if stationary:
		var plan := OemPlatform.preview(1)
		for i in 4: plan.remove_at(1)
		for row in plan: row.pose.origin.y -= VehicleReference.DECK_Y-.009
		var rig := OemPlatform.assemble_plan(world.scrap_supply,plan,AABB(Vector3(-.5,0,-.65),Vector3(1.,1.,1.2)))
		check(rig.ok,"Stationary two-eye deck")
		if rig.ok:
			await wait_ticks(40)
			vc = rig.parts[2]
			check(pilot.start(vc).is_empty() and optic.steering.label()=="Independent","No drive default")
			tap(KEY_Z)
			look(55.)
			await wait_ticks(20)
			check(optic.steering.command==0. and "Need wheels" in pilot.readout(),"Explain missing drive")
			check(absf(optic.selected.get_node("Azimuth").rotation_degrees.y+55.)<1.,"Stationary rig can still look")
			optic.finish()
		world.queue_free()
		await process_frame
		return
	var kit := OemPlatform.assemble(world.scrap_supply,1)
	check(kit.ok,"Two-eye cart")
	if kit.ok:
		vc = kit.parts[6]
		vc.forward_quarters = 1
		await wait_ticks(45)
		check(pilot.start(vc).is_empty() and optic.steering.label()=="Independent","Wheels default independent")
		var start := heading()
		world.vehicle_drive.set_parking_brake(vc,true)
		for i in 3:
			for code in [KEY_2,KEY_1]:
				var e := InputEventKey.new()
				e.ctrl_pressed = true
				e.physical_keycode = code
				e.pressed = true
				root.push_input(e,true)
				e.pressed = false
				root.push_input(e,true)
				await wait_ticks(2)
				check(optic.steering.command==0. and optic.selected==kit.parts[code-KEY_1+7],"Camera switch is neutral")
				look(44.)
				await wait_ticks(14)
				if i>0: check("Parked" in pilot.readout() and optic.steering.command==0.,"Blocked turn explains park")
			tap(KEY_Z)
		check(vc.parking_brake and absf(turn_from(start))<2.,"Pan cannot release wheel brake")
		press(KEY_W,true)
		await wait_ticks(12)
		press(KEY_W,false)
		await wait_ticks(25)
		check(not vc.parking_brake,"Deliberate drive unlocks wheels")
		tap(KEY_Z)
		var rear := InputEventKey.new()
		rear.ctrl_pressed = true
		rear.physical_keycode = KEY_2
		rear.pressed = true
		root.push_input(rear,true)
		rear.pressed = false
		root.push_input(rear,true)
		await wait_ticks(5)
		start = heading()
		look(48.)
		await wait_ticks(165)
		print("Rear camera, transverse VC heading ",turn_from(start)," ",optic.steering.reason)
		check(turn_from(start)>20. and turn_from(start)<65.,"Rear pan turns from configured heading")
		optic.finish()
	world.queue_free()
	await process_frame
