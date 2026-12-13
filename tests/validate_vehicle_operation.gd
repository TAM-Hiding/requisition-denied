extends SceneTree
## Ordinary bolted reference article, player targeting, UI actions and key routing.
var failures := 0
var checks := 0
var facility: Node3D
var actor: OtisController
var op: VehicleOperation
var ui: CanvasLayer
var rig: Dictionary

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func frames(n: int) -> void:
	for tick in n: await physics_frame

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	root.push_input(event,true)

func target(part: VehicleModule, offset: Vector3, point: Vector3) -> void:
	actor.global_position = part.global_position + offset
	actor.global_position.y = 0.03
	actor.velocity = Vector3.ZERO
	actor.camera.look_at(part.to_global(point))

func wall(at: Vector3, size: Vector3) -> StaticBody3D:
	var obstacle := StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	obstacle.add_child(collider)
	facility.add_child(obstacle)
	obstacle.global_position = at
	return obstacle

func designate(point: Vector3) -> void:
	actor.camera.look_at(point)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click,true)

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.load_approved_layout = false
	root.add_child(facility)
	current_scene = facility
	actor = facility.get_node("Otis")
	op = facility.vehicle_operation
	ui = facility.get_node("InteractionUI")
	await frames(8)
	rig = VehicleReference.build(facility.scrap_supply)
	check(rig.ok, "Reference jig failed: " + str(rig.error))
	if not rig.ok:
		quit(1)
		return
	await frames(50)
	var seat: VehicleModule = rig.seat
	var cluster: VehicleModule = rig.cluster
	var drive: VehicleDrive = facility.vehicle_drive
	var body := facility.fastening.physics_root(seat) as RigidBody3D
	var before := body.mass
	check(not op.mount(seat).is_empty(), "Distant seat access must be rejected.")
	target(seat, Vector3(1.0,0,0.1), Vector3(0,0.36,0))
	check(actor.target_hit().get("collider") == seat, "Aiming from the aisle resolves the physical seat.")
	ui.open_menu(seat)
	check(ui.menu_open and ui.menu_actions.has(&"mount_seat"), "The seat exposes its contextual mount action.")
	ui.perform_action(&"mount_seat")
	await frames(3)
	check(actor.vehicle_seated and op.controller == cluster, "Seat action transfers input to the installed control cluster.")
	if not actor.vehicle_seated:
		quit(1)
		return
	check(absf(body.mass-before-actor.supporting_load_kg()) < 0.01 and actor.collision_mask == 0, "One occupant mass is applied to the solver root.")
	check(actor.view_camera.is_current() and actor.view_camera.rig.visible, "Centered external seat camera shows occupied seat.")
	check(actor.global_position.distance_to(seat.to_global(seat.seat_point)) < 0.025, "Operator follows the actual cushion.")
	actor.view_camera.rig.animate(0.016,false,false)
	check(actor.view_camera.rig.limbs[0].thigh.rotation.x > 1.3 and actor.view_camera.rig.limbs[0].shin.rotation.x < -1.3, "Seated thighs and shins bend around the cushion.")
	key(KEY_C,true)
	key(KEY_C,false)
	await frames(2)
	check(actor.camera.is_current() and not actor.view_camera.rig.visible, "C selects the seated first person camera.")
	key(KEY_W,true)
	key(KEY_D,true)
	key(KEY_E,true)
	await frames(8)
	var state := drive.configuration(cluster)
	check(state.translation.x > 0.6 and state.translation.y > 0.6 and state.yaw > 0.9, "W/D/E reach the same physical drive command.")
	key(KEY_SHIFT,true)
	await frames(3)
	state = drive.configuration(cluster)
	check(is_equal_approx(state.translation.length(),0.25) and is_equal_approx(state.yaw,0.25),
		"Hold Shift scales both normalized translation and yaw to one quarter.")
	check(ui.prompt.text.is_empty() and "Shift Precision" in ui.help.text and "PRECISION" in ui.tool_readout.text,
		"Precision and control reminders remain visible at the HUD periphery.")
	key(KEY_SHIFT,false)
	await frames(2)
	check(is_equal_approx(drive.configuration(cluster).translation.length(),1.0) and "PRECISION" not in ui.tool_readout.text,
		"Releasing Shift restores normal demand and clears precision feedback.")
	ui._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	key(KEY_W,false)
	key(KEY_D,false)
	key(KEY_E,false)
	ui._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	await frames(2)
	state = drive.configuration(cluster)
	check(state.translation.is_zero_approx() and state.yaw == 0 and (state.brake or cluster.parking_brake) and op.keys.is_empty(),"Focus loss clears every drive input even when keys are released outside the game.")
	key(KEY_W,true)
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	await frames(2)
	check(ui.operator_menu.visible and op.keys.is_empty() and (cluster.parking_brake or drive.configuration(cluster).brake), "Esc immediately brakes and exposes Resume / Save and Quit.")
	key(KEY_W,false)
	key(KEY_D,true)
	key(KEY_D,false)
	ui.close_operator_menu()
	await frames(2)
	check(drive.configuration(cluster).translation.is_zero_approx() and not ui.operator_menu.visible, "Keys pressed during operator pause cannot restart propulsion.")
	key(KEY_W,true)
	await frames(16)
	var before_brake := body.linear_velocity.length()
	check(drive.configuration(cluster).operating_state=="Drive" and before_brake>0.1, "Fresh W releases Park and moves the occupied carrier.")
	key(KEY_SPACE,true)
	await frames(8)
	var braking := drive.configuration(cluster)
	check(braking.brake and braking.operating_state=="Braking" and braking.translation.is_zero_approx() and body.linear_velocity.length()<before_brake, "Space overrides held W and physically slows the occupied carrier.")
	key(KEY_W,false)
	key(KEY_SPACE,false)
	var parked := body.linear_velocity
	body.linear_velocity = Vector3.RIGHT * 1.5
	check(not op.dismount().is_empty() and not op.save_issue().is_empty() and actor.vehicle_seated, "Moving occupancy prohibits dismount and save.")
	ui.open_operator_menu()
	ui.save_operator_and_quit()
	check(ui.operator_menu.visible and not ui.operator_menu_message.text.is_empty(),"A denied moving save keeps the operator in the game.")
	ui.close_operator_menu()
	body.linear_velocity = parked
	await frames(80)
	var boundary: Array[StaticBody3D] = []
	var center := seat.global_position
	for side in [-1,1]:
		boundary.append(wall(center + Vector3(side * 0.9,0.55,0),Vector3(0.1,2.4,2.0)))
		boundary.append(wall(center + Vector3(0,0.55,side * 0.9),Vector3(2.0,2.4,0.1)))
	await frames(3)
	check(not op.dismount().is_empty() and actor.vehicle_seated, "A ring of walls blocks every exit without transporting Otis through it.")
	for obstacle in boundary: obstacle.queue_free()
	await frames(4)
	key(KEY_F,true)
	key(KEY_F,false)
	await frames(3)
	check(not actor.vehicle_seated and actor.collision_mask == 17 and absf(body.mass-before) < 0.01, "F releases seat mass, restores collider and finds a standing exit.")
	check(actor.locomotion.profile_clear(OtisLocomotion.Posture.STANDING,actor.global_transform), "Dismounted capsule is clear of wheels and chassis.")
	target(cluster,Vector3(0.55,0,-1.2), Vector3(0,0.10,0))
	ui.open_menu(cluster)
	check(ui.menu_open and ui.menu_actions.has(&"go_there"), "Physical controller exposes destination, follow, stop and resume.")
	ui.perform_action(&"follow_otis")
	actor.global_position = cluster.global_position + Vector3(2.9,-cluster.global_position.y+0.03,0.3)
	await frames(10)
	check(op.assignments.has(cluster) and op.assignments[cluster].mode == "follow", "Follow uses the real contextual command.")
	# A short ring surrounds, but never touches, the reference chassis.
	# The same follow assignment must stop and reconsider as the barriers move.
	var barricades: Array[StaticBody3D] = []
	var base := cluster.global_position
	base.y = 0.48
	for side in [-1,1]:
		barricades.append(wall(base + Vector3(side,0,0),Vector3(0.08,0.95,2.20)))
		barricades.append(wall(base + Vector3(0,0,side),Vector3(2.20,0.95,0.08)))
	await frames(8)
	check(op.assignments[cluster].status.begins_with("Route obstructed") and drive.configuration(cluster).brake,
		"Autonomy brakes with a blocked floor corridor and no safe detour.")
	for barricade in barricades: barricade.queue_free()
	await frames(4)
	var begin := cluster.global_position
	await frames(75)
	check(cluster.global_position.distance_to(begin) > 0.15, "Follow causes physical progress on clear floor.")
	target(cluster,Vector3(0.55,0,-1.2), Vector3(0,0.10,0))
	ui.open_menu(cluster)
	ui.perform_action(&"stop_vehicle")
	await frames(30)
	check(op.assignments[cluster].paused and (cluster.parking_brake or drive.configuration(cluster).brake), "Stop pauses the assignment and brakes.")
	target(cluster,Vector3(0.55,0,-1.2),Vector3(0,0.10,0))
	ui.open_menu(cluster)
	ui.perform_action(&"resume_vehicle")
	check(not op.assignments[cluster].paused, "Resume retains the assignment.")
	target(cluster,Vector3(0.55,0,-1.2),Vector3(0,0.10,0))
	ui.open_menu(cluster)
	ui.perform_action(&"go_there")
	check(op.designating == cluster, "Go There arms the floor designation cursor.")
	var target_point := cluster.global_position + Vector3(0,0,3.6)
	target_point.y = 0
	var plinth := wall(target_point+Vector3.UP*0.3,Vector3(1.0,0.6,1.0))
	await frames(3)
	designate(target_point + Vector3.UP * 0.6)
	check(op.designating == cluster and op.assignments[cluster].mode == "follow", "The top of a bench cannot become a floor destination.")
	plinth.queue_free()
	await frames(3)
	# Designate from the aisle so the camera ray clears the vehicle itself.
	actor.global_position = target_point + Vector3(1.9,0.025,1.4)
	designate(target_point)
	await frames(3)
	check(op.designating == null and op.assignments[cluster].mode == "go" and op.assignments[cluster].target.distance_to(target_point)<0.12, "A real crosshair click records the selected floor position.")
	var initial_distance := cluster.global_position.distance_to(target_point)
	for tick in 45:
		await frames(30)
		if op.assignments[cluster].status == "Destination reached": break
	var final_distance := cluster.global_position.distance_to(target_point)
	print("Go There range %.2f -> %.2f, %s" % [initial_distance,final_distance,op.assignments[cluster].status])
	check(final_distance < initial_distance - 0.35 and final_distance < 0.85 and op.assignments[cluster].status == "Destination reached", "The same physical motors approach the selected destination.")
	op.assignments[cluster].paused = true
	await frames(60)
	target(seat, Vector3(1.0,0,0.1),Vector3(0,0.36,0))
	ui.open_menu(seat)
	ui.perform_action(&"mount_seat")
	check(actor.vehicle_seated and op.assignments[cluster].paused, "Manual mount suspends autonomy.")
	print("Saved occupant ", op.capture())
	var last := facility.fastening.incident(seat) as Array
	facility.fastening.remove(last[0].bolts[0])
	await frames(12)
	check(not actor.vehicle_seated and op.controller == null and drive.configuration(cluster).occupant_kg == 0, "Physical seat detachment clears operator, drive and ballast.")
	print("RD-022 operator and autonomy: %d checks, %d failures" % [checks,failures])
	facility.queue_free()
	await process_frame
	quit(1 if failures else 0)
