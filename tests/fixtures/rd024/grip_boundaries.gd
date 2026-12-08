extends "res://tests/fixtures/rd024/operator_grip.gd"

const SAVE := "user://rd024-gripped-world.json"

func open_world() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	actor = facility.get_node("Otis")
	hall = facility.get_node("EngineeringTestHall")
	ui = facility.get_node("InteractionUI")
	grip = actor.physical_grip
	while not facility.world_ready:
		await physics_frame
	await frames(8)

func run() -> void:
	await open_world()
	if "--restore" in OS.get_cmdline_user_args():
		var saved := WorldPersistence.load_candidate(SAVE)
		check(saved.ok, "Cold process reads the checkpoint captured with both hands occupied")
		if saved.ok:
			check(WorldPersistence.restore(facility, saved.data).is_empty(), "Restore complete saved world")
			check(not grip.active and not grip.pending and not grip.airborne_release and actor.controls_enabled, "Restored operator has free hands and live controls")
	else:
		if DisplayServer.get_name() == "headless":
			actor.remove_child(actor.locomotion)
			actor.locomotion.free()
			actor.locomotion = HeadlessLocomotion.new()
			actor.add_child(actor.locomotion)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		ui.application_focused = true
		var rail := fixed_beam(PAD + Vector3.UP * 1.58, Vector3(2.8,.12,.12))
		stand_over(rail.global_position + Vector3(0,-1.58,.56))
		await frames(15)
		var point := rail.to_global(Vector3(0,0,.06))
		check(start_grip(point), "Reach the fixed handrail with empty hands")
		var saved := WorldPersistence.save(facility, SAVE)
		check(saved.ok and grip.active, "Saving an active grip preserves the live interaction")
		ui._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
		check(not grip.active and not grip.pending, "Lost focus releases the grip")
		ui._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
		check(start_grip(point), "Can reacquire immediately")
		var face := grip._surface as CollisionShape3D
		var previous := face.shape
		face.shape = previous.duplicate()
		await frames(2)
		check(not grip.active, "Replacing the struck collision geometry invalidates its anchors")
		check(start_grip(point), "Can grab the replacement shape")
		rail.queue_free()
		await frames(3)
		check(not grip.active, "Deleting the struck geometry releases both hands")
		await authored_rail()
		await grounded_cart()
		actor.gravity = 0
		actor.global_position = hall.to_global(PAD + Vector3(0,3,0))
		actor.velocity = Vector3(.37,.21,0)
		facility.fastening.sync_body_transform(actor)
		await frames(2)
		var drift := actor.velocity
		Input.action_press("move_right")
		await frames(40)
		Input.action_release("move_right")
		check(not actor.is_on_floor() and actor.velocity.distance_to(drift) < .001, "Unattached zero-gravity WASD preserves linear momentum")
	facility.queue_free()
	await frames(2)
	print("RD-024 grip boundaries: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func grounded_cart() -> void:
	var cart := VehicleReference.build(facility.scrap_supply)
	check(cart.ok, "Cart assembled with ordinary fasteners")
	if not cart.ok: return
	await frames(40)
	var seat: VehicleModule = cart.seat
	var near := seat.to_global(Vector3(.71,0,.165))
	stand_over(Vector3(near.x,hall.global_position.y,near.z))
	actor.locomotion.request_posture(OtisLocomotion.Posture.CROUCHING)
	await frames(25)
	actor.rotation.y = seat.global_rotation.y + PI/2
	var target := seat.to_global(Vector3(.15,.52,.165))
	facility.vehicle_operation.select_parking(cart.cluster,false)
	check(start_grip(target), "Reach bolted seat frame from floor")
	if grip.active:
		var direction := -actor.global_basis.z
		var before := seat.global_position
		Input.action_press("move_forward")
		await frames(65)
		Input.action_release("move_forward")
		var pushed := seat.global_position
		Input.action_press("move_back")
		await frames(110)
		Input.action_release("move_back")
		var push := (pushed-before).dot(direction)
		var pull := (pushed-seat.global_position).dot(direction)
		print("RD-024 neutral cart grip push %.3f m, pull %.3f m" % [push,pull])
		check(grip.active and push > .03 and pull > .03, "Grounded physical grip pushes and pulls the neutral cart")
		var joint := facility.fastening.between(seat,cart.plates[1]) as FastenerConnection
		check(facility.fastening.remove(joint.bolts[0]), "Unbolt the seat under grip")
		await frames(3)
		check(not grip.active, "A split compound releases stale surface anchors")

func authored_rail() -> void:
	var mezzanine := hall.get_node("Mezzanine")
	var top: Node3D
	for member: Node3D in mezzanine.find_children("DeckRail*", "Node3D", false, false):
		if top == null or member.position.y > top.position.y:
			top = member
	check(is_instance_valid(top), "Authored mezzanine contains a top rail")
	if top == null: return
	var target := top.global_position + Vector3.RIGHT * .37
	stand_over(target + Vector3(0, -hall.GUARD_HEIGHT, .48))
	actor.locomotion.request_posture(OtisLocomotion.Posture.CROUCHING)
	await frames(25)
	check(start_grip(target), "Normal aim grabs the authored rail from its deck")
	if grip.active:
		var body := grip._solver as StaticBody3D
		check(body != null and WorldFixedAnchors.known(WorldEntities.id_for(body)), "The rail maps to the original saveable guard datum")
		key_tap(KEY_ESCAPE)
