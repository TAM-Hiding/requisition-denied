extends "res://tests/fixtures/rd030a/platform.gd"
## The stock cart must move its arm to a freestanding tube before
## gripping it. Player inputs only after the ordinary order.
var view: OemOptics

func button(code: Key,down: bool,shift := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	event.shift_pressed = shift
	root.push_input(event)

func look(radians: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = radians/view.actor.mouse_sensitivity
	event.screen_relative = event.relative
	root.push_input(event)

func run() -> void:
	for precision in [false,true]: await trial(precision)
	print("B.7.1 natural arm · %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

func trial(precision: bool) -> void:
	var world := preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = int(OS.get_environment("TRIAL"))
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 12: await physics_frame
	var plan := OemPlatform.preview(14)
	var stock: Dictionary = world.scrap_supply.catalog.filter(func(entry): return entry.recipe=="square_tube_750mm").front()
	plan.append({"entry":stock,"pose":Transform3D(Basis(Vector3.BACK,PI/2),Vector3(0,.375,-.870))})
	var kit := OemPlatform.assemble_plan(world.scrap_supply,plan,AABB(Vector3(-.5,0,-.97),Vector3(1.,.92,1.45)),[PI/2,-PI/2])
	check(kit.ok,kit.error)
	if kit.ok:
		for i in 90: await physics_frame
		view = world.optics
		var data: Dictionary = world.machines.describe(kit.parts[0])
		check(world.robotics.act(data.cluster,&"pilot_machine").is_empty(),"Pilot stock cart")
		if view.active(): await exercise(kit.parts[-1],precision)
	world.queue_free()
	await process_frame

func exercise(stock: InteractableObject,precision: bool) -> void:
	var pilot := view.pilot
	var arm := pilot.arm
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	var palm: Marker3D = rig.datum
	var before := palm.global_position
	look(Vector2(0,.3))
	for i in 20: await physics_frame
	var hit := view.aim_hit(8.)
	check(hit.get("collider")==stock,"Gimbal sees the workpiece")
	check(not pilot.engineering and rig.targets.is_empty(),"Looking leaves empty arms at rest")
	button(KEY_E,true)
	button(KEY_E,false)
	await physics_frame
	check(not pilot.held and pilot.readout().contains("kg"),"Inspect without grabbing")
	button(KEY_G,true)
	button(KEY_G,false)
	await physics_frame
	check(not pilot.grips[arm].active(),"A short tap leaves the jaw empty")
	button(KEY_G,true,precision)
	var started := Time.get_ticks_usec()
	while Time.get_ticks_usec()-started < 225000: await physics_frame
	button(KEY_G,false,precision)
	for i in 165:
		await physics_frame
		if pilot.held: break
	print("Precision ",precision," reach m ",palm.global_position.distance_to(before)," · ",pilot.status)
	check(pilot.held==stock and pilot.grips[arm].precision==precision,"Hold moves jaw onto steel in selected mode")
	check(palm.global_position.distance_to(before)>.05,"Real arm travels")
	if pilot.held:
		var start := stock.global_position
		var hand := palm.global_position
		look(Vector2(-.49,0))
		for i in 45: await physics_frame
		print("Carry m ",palm.global_position-hand," stock ",stock.global_position-start," · ",pilot.status)
		check(pilot.held==stock and palm.global_position.distance_to(hand)>.018 and stock.global_position.distance_to(start)>.012,"Move steel with mouse")
		if precision:
			var drag := InputEventMouseButton.new()
			drag.button_index = MOUSE_BUTTON_MIDDLE
			drag.pressed = true
			root.push_input(drag)
			var bearing: float = view._yaw_target
			var wrist: float = rig.targets[2]
			look(Vector2(.05,0))
			drag.pressed = false
			root.push_input(drag)
			for i in 10: await physics_frame
			check(is_equal_approx(bearing,view._yaw_target) and absf(wrist-rig.targets[2])>.5,"Precision drag turns the wrist independently")
			for code in [KEY_B,KEY_J]:
				button(code,true)
				button(code,false)
				await physics_frame
				check(not pilot.grips[arm]._carry.message.is_empty() and pilot.held==stock,"Alignment gives feedback and preserves grip")
		button(KEY_G,true)
		button(KEY_G,false)
		await physics_frame
		check(not pilot.held and stock.state==InteractableObject.State.WORLD and not stock.freeze,"G releases original article")
	view.finish()
