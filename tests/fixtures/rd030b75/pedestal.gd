extends "res://tests/fixtures/rd030b73/bay.gd"
## Reuse the Hall N order and opposite OEM assembly. No setup fasteners
## on the work face, no changes to the target geometry or live tool pose.
func work() -> void:
	optic = world.optics
	pilot = optic.pilot
	panel_face = parts[Bay.PANEL]
	bracket = parts[Bay.BRACKET]
	gun = parts[Bay.GUN]
	var machine: Dictionary = world.machines.describe(parts[0])
	await wait_ticks(35)
	if "stock" in OS.get_cmdline_user_args():
		await stock()
		return
	if not await pilot_from_menu(machine): return
	shift_key(KEY_Y)
	if "ind" in OS.get_cmdline_user_args(): tap(KEY_Z)
	if "follow" in OS.get_cmdline_user_args():
		tap(KEY_Z)
		tap(KEY_Z)
	var expected := "Locked"
	if "ind" in OS.get_cmdline_user_args(): expected = "Independent"
	if "follow" in OS.get_cmdline_user_args(): expected = "Follow"
	check(optic.steering.label()==expected,"Selected "+expected)
	var launch: Vector3 = parts[0].global_position
	if reverse_hand:
		press(KEY_RIGHT,true)
		for i in 260:
			await physics_frame
			if parts[0].global_basis.z.dot(panel_face.global_basis.z)<.055: break
		press(KEY_RIGHT,false)
		await wait_ticks(45)
	else: tap(KEY_TAB)
	await approach(1.012)
	mouse(MOUSE_BUTTON_MIDDLE,true)
	await point_at(gun.global_position)
	mouse(MOUSE_BUTTON_MIDDLE,false)
	tap(KEY_E)
	await wait_ticks(16)
	check(pilot.equipped==gun,"Equip "+pilot.readout())
	if not pilot.equipped: return
	if "mate" in OS.get_cmdline_user_args():
		await mate_and_shoot(launch)
		return
	await frame_tool()
	mouse(MOUSE_BUTTON_RIGHT,true)
	await wait_ticks(10)
	await shoot("dry", bracket,Vector3(0,.012,-.048),panel_face,false)
	await shoot("ledge",parts[14],Vector3(-.025,0,.065),panel_face,true)
	mouse(MOUSE_BUTTON_RIGHT,false)

func shoot(label: String, part: PhysicsBody3D, mark: Vector3, backing: PhysicsBody3D, install: bool) -> void:
	await point_at(part.to_global(mark))
	await wait_ticks(135)
	var view := optic.camera
	var origin := gun.to_global(FasteningTool.MUZZLE)
	var axis := -gun.global_basis.z
	var probe := gun.feedback_ray(origin,axis,gun)
	var hit := optic.aim_hit(8.,[gun.get_rid()])
	var cross: Control = world.get_node("InteractionUI").crosshair
	var q: Vector3 = hit.get("position",Vector3.ZERO)
	var intended := FasteningSystem.logical_body(hit.collider,hit.shape) if not hit.is_empty() else null
	check(intended==part and q.distance_to(part.to_global(mark))<.010,"Reticle on selected face")
	check(probe.get("a")==part and probe.get("b")==backing and probe.point.distance_to(q)<.010,"Matching bore endpoints")
	check(cross.get_global_rect().get_center().distance_to(root.get_visible_rect().get_center())<=1.,"Reticle pixel")
	print("SIGHT ",label," ",optic.steering.label()," hand ",pilot.arm.name," eye ",view.global_transform," center ",cross.get_global_rect().get_center()," intended ",part.to_global(mark)," hit ",q," wrist ",pilot.gun.grip_pose()," muzzle ",origin," axis ",axis," lateral mm ",(q-origin).cross(axis).length()*1000.," probe ",probe," fastener m ",FasteningSystem.REACH," clear ",pilot.tool._hint=="Ready to install"," hint ",pilot.tool._hint)
	var shot: InstalledFastener = gun.rounds.back()
	if not install:
		check(absf(probe.get("gap",0.)-.040)<.001 and "GAP 40" in pilot.tool._hint,"Dry 40 mm gap correctly rejected")
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	await wait_ticks(5)
	if not install:
		check(shot in gun.rounds,"Dry gap consumes no ammunition")
		return
	check(shot.a==part and shot.b==backing and not shot in gun.rounds,"Endpoints "+pilot.readout())
	if shot in gun.rounds: return
	tap(KEY_R)
	await point_at(shot.head())
	await wait_ticks(90)
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	await wait_ticks(4)
	check(shot in gun.rounds,"Same round recovered "+pilot.readout())

func otis_press(action: StringName, down := true) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	check(world.get_node("InteractionUI").handle_fastening_input(event),"Otis routes "+action)

class PointerCapture extends OtisLocomotion:
	func input_active() -> bool:
		return actor.controls_enabled

func traverse(actor: OtisController) -> void:
	if DisplayServer.get_name()=="headless":
		actor.locomotion.free()
		actor.locomotion = PointerCapture.new()
		actor.add_child(actor.locomotion)
	var spawn := actor.global_position
	var target := panel_face.global_position
	print("Start ",spawn," panel ",target," speed ",actor.movement_speed)
	await otis_point(actor.camera.global_position+Vector3.BACK)
	Input.action_press("move_forward")
	for i in 600:
		await physics_frame
		if i%60==0: print("Walk ",i," ",actor.global_position)
		if actor.global_position.z>=target.z+.12: break
	Input.action_release("move_forward")
	await wait_ticks(30)
	await otis_point(actor.camera.global_position+Vector3.LEFT)
	Input.action_press("move_left")
	await wait_ticks(4)
	Input.action_release("move_left")
	await wait_ticks(35)
	print("Stop ",actor.global_position," travel ",spawn.distance_to(actor.global_position))
	check(spawn.distance_to(actor.global_position)>10. and actor.global_position.distance_to(target)<2.,"Walk from Systems Chamber through Hall door")

func stock() -> void:
	var actor := optic.actor
	var tool: FasteningTool = world.bolt_tool
	check(actor.equipment.pick_up(tool).ok,"Otis equips original")
	tool.configure_removal("Toggle",5.)
	await traverse(actor)
	await wait_ticks(24)
	otis_press(&"tool_secondary_aim")
	await wait_ticks(20)
	await stock_shot(bracket,Vector3(0,.012,-.048),false)
	await stock_shot(parts[14],Vector3(-.025,0,.065),true)
	otis_press(&"tool_secondary_aim",false)
	await otis_point(bracket.to_global(Vector3(0,.012,-.048)))
	check(actor.placement.begin_world(bracket),"Take angle")
	if not actor.placement.is_grabbing(): return
	await wait_ticks(20)
	var event := InputEventKey.new()
	event.physical_keycode = KEY_J
	event.pressed = true
	check(actor.placement.alignment_input(event),"J")
	await wait_ticks(50)
	print("OTIS J ",actor.placement.alignment.feedback," ",panel_face.to_local(bracket.global_position))
	otis_press(&"tool_secondary_aim")
	await wait_ticks(22)
	await stock_shot(bracket,Vector3(0,.012,-.048),true)
	otis_press(&"tool_secondary_aim",false)
	await refusal_controls(tool)

func otis_point(mark: Vector3) -> void:
	var actor := optic.actor
	# The headless DisplayServer cannot capture a physical mouse. Drive the
	# same signed mouse mapping and body turn as OtisController.
	for i in 4:
		var ray := actor.camera.to_local(mark).normalized()
		var gain := actor.tool_aim_sensitivity if actor.precision_aiming else 1.
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(atan2(ray.x,-ray.z),-asin(ray.y))/(gain*actor.mouse_sensitivity)
		actor._unhandled_input(motion)
		await wait_ticks(2)

func stock_shot(part: PhysicsBody3D, mark: Vector3, install: bool) -> void:
	var actor := optic.actor
	var tool: FasteningTool = world.bolt_tool
	await otis_point(part.to_global(mark))
	var probe := tool.aim_feedback(actor.camera,actor)
	print("OTIS ",part.name," ",actor.camera.global_transform," mark ",part.to_global(mark)," probe ",probe)
	var shot: InstalledFastener = tool.rounds.back()
	if not install:
		check(absf(probe.get("gap",0.)-.040)<.001 and "GAP 40" in probe.issue,"Otis measures same dry gap")
	otis_press(&"tool_primary")
	await wait_ticks(5)
	if not install:
		check(shot in tool.rounds and probe.get("a")==part and probe.get("b")==panel_face,"Otis rejects separated backing")
		return
	check(shot.a==part and shot.b==panel_face and not shot in tool.rounds,"Otis endpoints")
	if shot in tool.rounds: return
	otis_press(&"tool_mode_toggle")
	await otis_point(shot.head())
	otis_press(&"tool_primary")
	await wait_ticks(5)
	check(shot in tool.rounds,"Otis same round recovered")
	otis_press(&"tool_mode_toggle")

func grip_bar() -> void:
	mouse(MOUSE_BUTTON_MIDDLE,true)
	await super.grip_bar()
	mouse(MOUSE_BUTTON_MIDDLE,false)

func frame_tool() -> void:
	if "chase" in OS.get_cmdline_user_args():
		shift_key(KEY_C)
		var orbit := InputEventMouseMotion.new()
		# Look over the free shoulder. A loaded right arm otherwise screens the dot.
		var rotation := Vector2(.75,.8) if reverse_hand and "mate" in OS.get_cmdline_user_args() else Vector2(-.55,.72)
		orbit.relative = rotation/optic.actor.mouse_sensitivity
		orbit.screen_relative = orbit.relative
		root.push_input(orbit,true)
		await wait_ticks(30)

# Isolate negative controls above the hall after the full physical trial.
# These exercise the shared transaction with specific test rays.
func refusal_controls(tool: FasteningTool) -> void:
	var coupon : InteractableObject = world.stock_piece(&"one","Single sheet",2.,Vector3(0,30,0),Vector3(.3,.3,.012),null)
	var block : InteractableObject = world.stock_piece(&"two","Thick primary",30.,Vector3(1,30,0),Vector3(.3,.3,.20),null)
	var sheet : InteractableObject = world.stock_piece(&"three","Backing",2.,Vector3(1,30,-.106),Vector3(.3,.3,.012),null)
	for part in [coupon,block,sheet]: part.gravity_scale = 0.
	await wait_ticks(3)
	var original := tool.rounds.duplicate()
	var reasons := ["NO TARGET SURFACE","NO SECONDARY MATERIAL","FASTENER TOO SHORT"]
	for i in reasons.size():
		var result := tool.fire_ray(Vector3(i-1,30,.5),Vector3.FORWARD,tool)
		check(result==reasons[i] and tool.rounds==original,reasons[i]+" preserves every round · "+result)
