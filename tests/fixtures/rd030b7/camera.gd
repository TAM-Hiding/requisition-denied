extends "res://tests/fixtures/rd030b6/mobility.gd"
## Exercise actual viewport ownership, optical authority and wall sweep.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = 317
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for id in [4,1,11,14]:
		await chase(id)
	world.queue_free()
	await process_frame
	print("B.7 chase · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func wheel(button: MouseButton,count: int) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	for i in count: world.optics.route(event)

func chase(id: int) -> void:
	for i in 12: await physics_frame
	var kit := OemPlatform.assemble(world.scrap_supply,id)
	check(kit.ok,"Camera kit %d "%id+kit.error)
	if not kit.ok: return
	for i in 30: await physics_frame
	var view: OemOptics = world.optics
	var data: Dictionary = world.machines.describe(kit.parts[0])
	var pilot := view.pilot
	var issue := pilot.start(data.cluster)
	check(issue.is_empty(),"Pilot kit %d "%id+issue)
	if not issue.is_empty(): return
	key(KEY_M)
	key(KEY_C)
	for i in 5: await physics_frame
	var first := view.camera.global_position.distance_to(view._focus)
	check(view.external and view.camera.is_position_in_frustum(data.cluster.global_position),"Chase frame")
	check(view._revealed.is_empty() and not view.camera_relative,"Body relative, no UV")
	wheel(MOUSE_BUTTON_WHEEL_UP,16)
	for i in 25: await physics_frame
	var near := view.camera.global_position.distance_to(view._focus)
	check(near<first*.75 and is_equal_approx(view.zoom,.48),"Bounded zoom in")
	wheel(MOUSE_BUTTON_WHEEL_DOWN,24)
	for i in 32: await physics_frame
	var far := view.camera.global_position.distance_to(view._focus)
	check(far>near*1.4 and is_equal_approx(view.zoom,2.4),"Bounded zoom out")
	var wall := StaticBody3D.new()
	var stop := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.,1.,.04)
	stop.shape = box
	wall.add_child(stop)
	world.add_child(wall)
	var axis := view._focus.direction_to(view.camera.global_position)
	wall.global_transform = Transform3D(Basis.looking_at(-axis),view._focus+axis*far*.72)
	world.fastening.sync_body_transform(wall)
	await physics_frame
	await physics_frame
	var retracted := view.camera.global_position.distance_to(view._focus)
	check(retracted<far*.73 and retracted>.1,"Wall retracts before lens")
	wall.queue_free()
	for i in 3: await physics_frame
	var partial := view.camera.global_position.distance_to(view._focus)
	check(partial>retracted and partial<far,"Smooth outward recovery")
	print("Kit ",id," near/default/far/wall m ",Vector4(near,first,far,retracted))
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(PI*.5/view.actor.mouse_sensitivity,0)
	view.route(mouse)
	for i in 26: await physics_frame
	check(pilot.move.is_zero_approx() and absf(pilot.yaw)<.001,"Orbit alone sends no commands")
	var drive := InputEventKey.new()
	drive.keycode = KEY_W
	drive.pressed = true
	view.route(drive)
	check(view.motion_intent(data).move==Vector2.DOWN,"Default W stays chassis forward")
	drive.pressed = false
	view.route(drive)
	view.motion_intent(data)
	key(KEY_Y)
	drive.pressed = true
	view.route(drive)
	var held: Vector2 = view.motion_intent(data).move
	check(absf(held.x)>.95,"Camera-relative forward maps to strafe after quarter turn")
	view.route(mouse)
	view._follow_external(data,.1)
	check(view.motion_intent(data).move.is_equal_approx(held),"Orbit leaves held direction alone")
	key(KEY_C)
	check(view.motion_intent(data).move.is_equal_approx(held) and pilot.control==data.cluster,"Onboard preserves drive and owner")
	key(KEY_C)
	key(KEY_F)
	var orbit := view._orbit_yaw
	view.route(mouse)
	if pilot.arm:
		check(view._orbit_yaw==orbit and view._aim_look.x!=0.,"Aim pans independently")
	else:
		check(not pilot.aim_assist and view._orbit_yaw!=orbit,"No grasper, orbit remains available")
	if id==14:
		for cell in data.batteries: cell.charge_wh=0.
		for i in 4: await physics_frame
	else:
		view.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not view.active() and not view.external and view.actor.controls_enabled and pilot.move.is_zero_approx()
		and not pilot.aim_assist and not view.camera_relative and view.zoom==1., "Focus or power loss clears transient control")
	for part in kit.parts: part.queue_free()
	for i in 4: await physics_frame
