extends "res://tests/fixtures/rd030a/optics.gd"
## Direct the same input route as the HUD. The real physics clock drives
## grip acquisition, arm servos and control loss throughout these checks.
var view: OemOptics

func key(code: Key,down := true) -> void:
	var event := press(code,false)
	event.pressed = down
	check(view.route(event),"Pilot consumes %s" % code)

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready:
		await physics_frame
	view = world.optics
	await _mobile()
	await _withdraw()
	await _mixed()
	await _biped()
	await _arms()
	print("RD-030B pilot · %d checks · %d failures" % [checks,failures])
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)

func _mobile() -> void:
	var kit := OemPlatform.assemble(world.scrap_supply,1)
	check(kit.ok,kit.error)
	if not kit.ok: return
	var vc: VehicleModule = kit.parts[6]
	var main: VehicleModule = kit.parts[7]
	var rear: VehicleModule = kit.parts[8]
	world.robotics.assign(main,"Ahead",1,true)
	world.robotics.assign(rear,"Aft",10,false)
	var pilot := view.pilot
	var ui := world.get_node("InteractionUI")
	check(&"pilot_machine" in ui.available_actions(vc) and &"rotate_forward" in ui.available_actions(vc),"Control menu actions")
	world.vehicle_operation.assign(vc,"follow")
	check(not pilot.start(vc).is_empty(),"Refuse active route")
	world.vehicle_operation.assignments.erase(vc)
	var initial: Vector3 = world.machines.describe(vc).forward
	world.robotics.act(vc,&"rotate_forward")
	check(absf(initial.dot(world.machines.describe(vc).forward)) < .001,"Quarter turn forward")
	var issue: String = world.robotics.act(vc,&"pilot_machine")
	check(issue.is_empty() and view.selected == main,"Take primary "+issue)
	if not view.active(): return
	check(not pilot.start(rear).is_empty() and not view.actor.controls_enabled,"Exclusive pilot")
	world.vehicle_operation.assign(vc,"follow")
	check(not world.vehicle_operation.assignments.has(vc) and world.machines.describe(vc).owner == "Remote pilot","Refuse competing route")
	var facing: Vector3 = world.machines.describe(vc).forward
	root.push_input(press(KEY_W,false))
	root.push_input(press(KEY_0))
	await physics_frame
	check(view.selected == rear and pilot.move == Vector2.DOWN,"Forward command survives camera change")
	check(facing.dot(world.machines.describe(vc).forward) > .999,"Chassis axis independent of camera")
	view.route(press(KEY_TAB))
	check(view.selected == main and pilot.control == vc,"Primary without changing owner")
	key(KEY_ESCAPE)
	check(not view.active() and view.actor.controls_enabled and pilot.control == null and pilot.move == Vector2.ZERO,"Explicit exit clears commands")
	check(pilot.start(vc).is_empty(),"Second session")
	kit.parts[5].charge_wh = 0
	await physics_frame
	await physics_frame
	check(not view.active() and view.actor.controls_enabled,"Loss of power returns control")
	for body in kit.parts: body.queue_free()
	await physics_frame
	await physics_frame

func _arms() -> void:
	var kit := OemPlatform.assemble(world.scrap_supply,0)
	check(kit.ok,kit.error)
	if not kit.ok: return
	var pilot := view.pilot
	var issue := pilot.start(kit.parts[5])
	preload("res://tests/fixtures/rd030b71/engineering.gd").enter(view)
	check(issue.is_empty() and pilot.arm != null,"Enter three-arm frame "+issue)
	if not pilot.arm: return
	for step in 36: await physics_frame
	var used := []
	for i in 3:
		if not pilot.arm: break
		check(pilot.arm not in used,"Independent arm selected")
		used.append(pilot.arm)
		var rig: Dictionary = pilot.arm.get_meta(&"oem_rig")
		var palm: Marker3D = rig.datum
		view.route(press(KEY_1+i))
		check(view.camera.is_position_in_frustum(palm.global_position) and pilot.arm == used.back(),"Matching optic sees active jaw")
		key(KEY_G)
		await physics_frame
		check(not pilot.held and pilot.status.contains("No contact"),"Empty jaw refuses remote grab "+pilot.status)
		var block := article("solid_block_130mm",palm.to_global(Vector3.UP*.068)-center,palm.global_basis)
		block.freeze = false
		world.fastening.sync_body_transform(block)
		key(KEY_G)
		await physics_frame
		check(pilot.held == block,"Capture real block on arm %d · %s" % [i,pilot.status])
		var before := block.global_position
		key(KEY_J)
		for frame in 7: await physics_frame
		key(KEY_J,false)
		print("Arm %d · %s · travel %.1f mm" % [i,pilot.status,1000*before.distance_to(block.global_position)])
		check(not rig.targets.is_empty() and pilot.held == block and before.distance_to(block.global_position) > .001,"Carry load through joint travel")
		key(KEY_G)
		check(not pilot.held and block.get_parent() != palm and not block.freeze,"Free release")
		block.queue_free()
		await physics_frame
		key(KEY_TAB)
	check(used.size()==3,"Three separate powered manipulators")
	if not pilot.arm: return
	var datum: Marker3D = pilot.arm.get_meta(&"oem_rig").datum
	var door := LockerDoor.new()
	door.build(Vector3(.12,.12,.012),null)
	world.add_child(door)
	door.global_transform = datum.global_transform*Transform3D(Basis(Vector3.RIGHT,-PI/2),Vector3(-.06,.15,0))
	key(KEY_E)
	await physics_frame
	check(door.target_angle == 0.0,"No remote hinge action")
	door.global_position = datum.to_global(Vector3(-.06,.031,0))
	world.fastening.sync_body_transform(door)
	key(KEY_E)
	await physics_frame
	check(door.target_angle != 0.0 and view.active(),"Workspace hinge operation "+pilot.status)
	pilot.arm.definition.condition = "Broken"
	await physics_frame
	check(pilot.arm != used.front(),"Switch away from broken manipulator")
	view.selected.definition.condition = "Broken"
	await physics_frame
	check(not view.active() and pilot.control == null and view.actor.controls_enabled,"Lost optics release control")

func _mixed() -> void:
	var kit := OemPlatform.assemble(world.scrap_supply,14)
	check(kit.ok,kit.error)
	if not kit.ok: return
	var vc: VehicleModule = kit.parts[6]
	var pilot := view.pilot
	check(pilot.start(vc).is_empty() and pilot.arm != null,"Mixed drive and manipulation")
	preload("res://tests/fixtures/rd030b71/engineering.gd").enter(view)
	if not pilot.arm: return
	for step in 25: await physics_frame
	var rig: Dictionary = pilot.arm.get_meta(&"oem_rig")
	var palm: Marker3D = rig.datum
	var block := article("solid_block_130mm",palm.to_global(Vector3.UP*.068)-center,palm.global_basis)
	block.freeze = false
	world.fastening.sync_body_transform(block)
	key(KEY_G)
	await physics_frame
	check(pilot.held == block,"Wheel fixture grip "+pilot.status)
	var origin := vc.global_position
	var start := block.global_position
	var forward: Vector3 = world.machines.describe(vc).forward
	key(KEY_W)
	for step in 42: await physics_frame
	key(KEY_W,false)
	var moved := forward.dot(vc.global_position-origin)
	var load := forward.dot(block.global_position-start)
	print("Mixed drive · chassis %.3f m · load %.3f m · %s" % [moved,load,pilot.status])
	check(moved > .05 and load > .05 and pilot.held == block,"Powered arm carries stock while driving")
	var peak := load
	key(KEY_S)
	for step in 138:
		await physics_frame
		peak = maxf(peak,forward.dot(block.global_position-start))
	key(KEY_S,false)
	print("Mixed reverse · load %.3f m · %s" % [forward.dot(block.global_position-start)-peak,pilot.status])
	check(pilot.held == block and forward.dot(block.global_position-start)-peak < -.04,"Pull stock on reverse")
	key(KEY_ESCAPE)
	check(not pilot.held and not block.freeze,"Piloting exit frees cargo")
	block.queue_free()
	for body in kit.parts: body.queue_free()
	await physics_frame
	await physics_frame

func _withdraw() -> void:
	for pack in [true,false]:
		var kit := OemPlatform.assemble(world.scrap_supply,4)
		check(kit.ok,kit.error)
		if not kit.ok: return
		var machine: Dictionary = world.machines.describe(kit.parts[0])
		check(view.pilot.start(machine.cluster).is_empty(),"Pilot radial platform")
		key(KEY_W)
		var issue: String = world.robotics.withdraw(machine.batteries.front() if pack else machine.cluster)
		check(issue.is_empty(),"Withdraw %s %s" % ["pack" if pack else "controller",issue])
		await physics_frame
		check(not view.active() and view.actor.controls_enabled and view.pilot.move.is_zero_approx(),"Withdrawal revokes pilot")
		for body in kit.parts: body.queue_free()
		await physics_frame
		await physics_frame

func _biped() -> void:
	var kit := OemPlatform.assemble(world.scrap_supply,10)
	check(kit.ok,kit.error)
	if not kit.ok: return
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	var pilot := view.pilot
	check(pilot.start(machine.cluster).is_empty() and pilot.arm != null,"Pilot standard biped")
	preload("res://tests/fixtures/rd030b71/engineering.gd").enter(view)
	if not pilot.arm: return
	for step in 45: await physics_frame
	var rig: Dictionary = pilot.arm.get_meta(&"oem_rig")
	var palm: Marker3D = rig.datum
	var rod := article("steel_rod_350mm",palm.to_global(Vector3.UP*.042)-center,palm.global_basis)
	rod.freeze = false
	world.fastening.sync_body_transform(rod)
	key(KEY_E)
	await physics_frame
	check(pilot.status.contains("kg"),"Inspect rod at jaw "+pilot.status)
	key(KEY_G)
	await physics_frame
	check(pilot.held == rod,"Grip steel rod "+pilot.status)
	var origin := rod.global_position
	key(KEY_K)
	for step in 26: await physics_frame
	key(KEY_K,false)
	var moved := rod.global_position-origin
	print("Biped elbow · %.3f m vertical · %s" % [moved.y,pilot.status])
	check(pilot.held == rod and moved.y > .02 and machine.cluster.global_basis.y.y > .95,"Rod follows biped arm while upright")
	key(KEY_E)
	check(pilot.held == rod,"Only explicit grip release drops the rod")
	rod.linear_velocity = Vector3.FORWARD*14
	for frame in 4: await physics_frame
	check(not pilot.held and pilot.status == "Grip slipped","An impulse can break the grip")
	key(KEY_ESCAPE)
	rod.queue_free()
	for body in kit.parts: body.queue_free()
	await physics_frame
	await physics_frame
