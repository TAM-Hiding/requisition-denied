extends "res://tests/fixtures/rd030b/pilot.gd"
## Each trial uses the same stock deck. Fasten across the rear flange
## with the objective projecting past the lip to see the floor.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	view = world.optics
	await relink()
	for mobile in [false,true]:
		for entry in OemOptics.entries():
			await trial(entry,mobile)
	world.queue_free()
	await process_frame
	print("B.7.1 gimbals · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func look(yaw: float,pitch: float) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = -Vector2(deg_to_rad(yaw),deg_to_rad(pitch))/view.actor.mouse_sensitivity
	event.screen_relative = event.relative
	root.push_input(event)

func wall(at: Vector3, size: Vector3, label: String) -> StaticBody3D:
	var obstacle := StaticBody3D.new()
	obstacle.name = label
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	obstacle.add_child(shape)
	world.add_child(obstacle)
	obstacle.global_position = at
	world.fastening.sync_body_transform(obstacle)
	return obstacle

func trial(entry: Dictionary,mobile: bool) -> void:
	var plan := OemPlatform.preview(1).slice(0,7)
	if not mobile:
		for i in 4: plan.remove_at(1)
		for row in plan: row.pose.origin.y -= VehicleReference.DECK_Y-.009
	var top: float = plan[0].pose.origin.y+.009
	plan[-1].pose.origin = Vector3(.149,top+.008,.075)
	plan[-2].pose.origin = Vector3(-.169,top+.008,.075)
	var pad := float(entry.size.z)*.5-.016
	plan.append({"entry":entry,"pose":Transform3D(Basis.IDENTITY,Vector3(0,top,-.158-pad)),"bolt":Vector3(pad,.023,pad)})
	var kit := OemPlatform.assemble_plan(world.scrap_supply,plan,AABB(Vector3(-.5,0,-.65),Vector3(1.,1.,1.2)))
	var label := "%s · %s" % [entry.recipe,"cart" if mobile else "bench"]
	check(kit.ok,label+" "+kit.error)
	if not kit.ok: return
	var eye: VehicleModule = kit.parts.back()
	for i in 32: await physics_frame
	check(view.pilot.start(eye).is_empty() and view.selected==eye,label+" in control")
	if not view.active(): return
	var pan := eye.get_node("Azimuth") as Node3D
	var pitch := pan.get_node("Elevation") as Node3D
	var camera := view.camera
	check(view.camera_relative and not view.pilot.engineering and camera.fov==OemOptics.FIELD[entry.recipe],"Player view and native FOV")
	look(108,100)
	for i in 28: await physics_frame
	await process_frame
	var expected := eye.global_basis*Basis(Vector3.UP,deg_to_rad(108.))*Basis(Vector3.RIGHT,OemOptics.PITCH)
	check(camera.global_basis.is_equal_approx(expected),label+" yaw and upper stop")
	check(view.pilot.move.is_zero_approx() and view.pilot.yaw==0.,label+" look without steering")
	var shelf := wall(camera.global_position-camera.global_basis.z*.7,Vector3(.2,.024,.2),"Shelf")
	var found := view.aim_hit(1.)
	check(found.get("collider")==shelf,label+" overhead ray "+str(found.get("collider")))
	key(KEY_E)
	check(view.pilot.readout().contains("Shelf"),label+" inspect rail")
	shelf.queue_free()
	look(-108,-180)
	for i in 42: await physics_frame
	check(is_equal_approx(pitch.rotation.x,-OemOptics.PITCH) and absf(pan.rotation.y)<.001,label+" downward stop")
	# At a steep angle the flange itself may occupy the field.
	look(0,50)
	for i in 14: await physics_frame
	var floor_hit := view.aim_hit(2.)
	check(not floor_hit.is_empty() and floor_hit.normal.y>.95 and floor_hit.collider!=eye.assembly_root(),label+" down to floor "+str(floor_hit.get("collider")))
	look(0,32)
	for i in 21: await physics_frame
	var pos := camera.global_position
	var target := wall(pos-camera.global_basis.z*.8,Vector3(.08,.09,.08),"Stock")
	var block := wall(pos-camera.global_basis.z*.3,Vector3(.15,.16,.015),"Guard")
	found = view.aim_hit(1.)
	check(found.get("collider")==block,label+" wall occludes stock")
	key(KEY_E)
	check(view.pilot.readout().contains("Guard"),label+" inspect visible blocker")
	key(KEY_G)
	var begin := Time.get_ticks_usec()
	while Time.get_ticks_usec()-begin < 210000: await physics_frame
	key(KEY_G,false)
	check(not view.pilot.held and view.pilot.readout().contains("arm"),label+" camera alone cannot grip")
	block.queue_free()
	await process_frame
	await physics_frame
	await physics_frame
	check(view.aim_hit(1.).get("collider")==target,label+" sight opens again")
	target.queue_free()
	if not mobile:
		await chase_ray(eye,label)
	look(-110,0)
	for i in 28: await physics_frame
	check(absf(rad_to_deg(pan.rotation.y)+110)<.1,label+" other direction")
	if mobile:
		key(KEY_W)
		var move := view.motion_intent(world.machines.describe(eye)).move as Vector2
		check(absf(move.x)>.90,label+" travel relative to optic")
		key(KEY_W,false)
	key(KEY_C)
	check(view.external and view._revealed.is_empty(),label+" chase has no UV")
	key(KEY_C)
	check(absf(rad_to_deg(pan.rotation.y)+110)<.1,label+" aim survives camera change")
	print(label," ±82° · +108° / −110° · floor ",floor_hit.get("position"))
	view.finish()
	check(view.start(eye).is_empty(),label+" standalone viewer")
	look(70,12)
	for i in 19: await physics_frame
	check(absf(rad_to_deg(pan.rotation.y)+40)<.1 and absf(rad_to_deg(pitch.rotation.x)-12)<.1,label+" standalone gimbal")
	view.finish()
	for part in kit.parts: part.queue_free()
	for i in 4: await physics_frame

func chase_ray(eye: VehicleModule,label: String) -> void:
	var shoulder := press(KEY_C,false,true)
	view.route(shoulder)
	shoulder.pressed = false
	view.route(shoulder)
	look(0,rad_to_deg(.35))
	for i in 40: await physics_frame
	var camera := view.camera
	var aim := camera.global_position-camera.global_basis.z*(view._radius+1.)
	var stock := wall(aim,Vector3.ONE*.08,"ChaseTarget")
	check(view.aim_hit(2.).get("collider")==stock,label+" shoulder sight sees target")
	var pupil := eye.get_node(OemOptics.AXIS) as Node3D
	var shield := wall(pupil.global_position.lerp(aim,.6),Vector3.ONE*.15,"Occluder")
	check(view.aim_hit(2.).is_empty(),label+" chase cannot reach through a wall by the lens")
	shield.queue_free()
	stock.queue_free()
	key(KEY_C)

func send(code: Key,down := true,ctrl := false,repeat := false) -> void:
	var event := press(code,ctrl)
	event.keycode = code
	event.pressed = down
	event.echo = repeat
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func relink() -> void:
	for i in 10: await physics_frame
	var kit := OemPlatform.assemble(world.scrap_supply,1)
	check(kit.ok,"Two-eye cart")
	if not kit.ok: return
	for i in 45: await physics_frame
	var main: VehicleModule = kit.parts[7]
	var rear: VehicleModule = kit.parts[8]
	var control: VehicleModule = kit.parts[6]
	var previous := root.get_camera_3d()
	send(KEY_W)
	check(Input.is_action_pressed("move_forward"),"Otis owns movement before link")
	check(view.pilot.start(control).is_empty(),"Start cart")
	check(not Input.is_action_pressed("move_forward") and view.pilot.move.is_zero_approx(),"No held movement into pilot")
	send(KEY_W,false)
	look(20,12)
	for i in 10: await physics_frame
	send(KEY_2,true,true)
	send(KEY_2,false,true)
	check(view.selected==rear,"Switch to rear")
	look(-30,-18)
	for i in 10: await physics_frame
	send(KEY_1,true,true)
	send(KEY_1,false,true)
	check(view.selected==main and absf(main.get_node("Azimuth").rotation_degrees.y-20)<.01 and absf(main.get_node("Azimuth/Elevation").rotation_degrees.x-12)<.01,"Return to front gimbal")
	send(KEY_W)
	send(KEY_SHIFT)
	for i in 15: await physics_frame
	check(view.pilot.move.y>.9 and view.pilot.boost,"Drive with fresh controls")
	var graph: FasteningSystem = world.fastening
	check(graph.remove(kit.bolts[-2]),"Remove in-use optic")
	for i in 3: await physics_frame
	check(not view.active() and view.actor.controls_enabled and root.get_camera_3d()==previous,"Detachment restores Otis")
	check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("locomotion_sprint"),"No held input into Otis")
	send(KEY_W,true,false,true)
	check(not Input.is_action_pressed("move_forward"),"Stale echo suppressed")
	send(KEY_W,false)
	send(KEY_SHIFT,false)
	check(not view.start(main).is_empty(),"No disconnected vision")
	check(view.pilot.start(control).is_empty() and view.selected==rear,"Reconnect to surviving camera")
	check(absf(rear.get_node("Azimuth").rotation_degrees.y+30)<.01 and absf(rear.get_node("Azimuth/Elevation").rotation_degrees.x+18)<.01,"Independent gimbal pose retained")
	send(KEY_W)
	view.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not view.active() and not Input.is_action_pressed("move_forward") and view.pilot.move.is_zero_approx(),"Focus loss clears demands")
	send(KEY_W,false)
	send(KEY_W)
	check(Input.is_action_pressed("move_forward"),"New Otis command accepted")
	send(KEY_W,false)
	for part in kit.parts: part.queue_free()
	for i in 4: await physics_frame
