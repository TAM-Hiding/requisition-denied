extends "res://tests/fixtures/rd024/operator_grip.gd"
## Same G acquisition, input sequence and crane hardware used for both builds.

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 42
	root.add_child(facility)
	current_scene = facility
	actor = facility.get_node("Otis")
	hall = facility.get_node("EngineeringTestHall")
	crane = facility.overhead_crane
	grip = actor.physical_grip
	actor.remove_child(actor.locomotion)
	actor.locomotion.free()
	actor.locomotion = HeadlessLocomotion.new()
	actor.add_child(actor.locomotion)
	await frames(12)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	facility.get_node("InteractionUI").application_focused = true
	var rail := fixed_beam(PAD + Vector3.UP * 3.5, Vector3(2.8,.11,.12))
	await trial(rail, false)
	rail.queue_free()
	await trial(crane.hook, false)
	crane.suspension.request_height(crane.suspension.height + 1.0)
	crane.suspension.height = crane.suspension.target
	await trial(crane.hook, true)
	await trial(crane.hook, true, true)
	facility.queue_free()
	await frames(3)
	print("B.4 suspension %d checks, %d failures" % [checks,failures])
	quit(int(failures > 0))

func trial(body: PhysicsBody3D, moving: bool, bowl := false) -> void:
	var cable := body == crane.hook
	if cable:
		crane.clear_controls()
		body.global_transform = Transform3D(Basis.IDENTITY, crane.outlet_position() - Vector3.UP * crane.suspension.length())
		crane.hook.linear_velocity = Vector3.ZERO
		crane.hook.angular_velocity = Vector3.ZERO
		facility.fastening.sync_body_transform(body)
		await frames(10)
	var face := body.to_global(Vector3(0,-.05,.175) if cable else Vector3(0,-.05,.055))
	if bowl: face = body.to_global(Vector3(0,-.45,0))
	actor.global_basis = Basis.IDENTITY
	actor.global_position = face + Vector3(0,-1.98,.29)
	actor.velocity = Vector3.ZERO
	facility.fastening.sync_body_transform(actor)
	await frames(2)
	check(start_grip(face), "Latch exposed lower edge")
	if not grip.active: return
	await frames(60)
	var start := crane.outlet_position()
	if moving: crane.set_controls(.5,0,false)
	var low := INF
	var high := -INF
	var max_speed := 0.0
	var radius := 0.0
	var angle := 0.0
	var block_speed := 0.0
	var first_angle := 0.0
	var first_arc := 0.0
	var peak_force := 0.0
	var half_period := roundi(60 * PI * sqrt(crane.suspension.length()/actor.gravity)) if cable else 45
	for tick in 5 * half_period:
		var forward := tick % (2 * half_period) < half_period
		Input.action_release("move_back" if forward else "move_forward")
		Input.action_press("move_forward" if forward else "move_back")
		await physics_frame
		if not grip.active: break
		peak_force = maxf(peak_force, grip.force_n.length())
		if tick == half_period:
			first_arc = high - low
			first_angle = angle
		var offset: Vector3 = grip.anchor() - (actor.global_position + Vector3.UP * 1.465)
		var excursion := rad_to_deg(atan2(offset.z, offset.y))
		low = minf(low,excursion)
		high = maxf(high,excursion)
		max_speed = maxf(max_speed,absf(actor.velocity.z))
		radius = maxf(radius,offset.length())
		angle = maxf(angle,rad_to_deg(crane.swing_angle()))
		block_speed = maxf(block_speed,absf(crane.hook.linear_velocity.z))
	Input.action_release("move_forward")
	Input.action_release("move_back")
	crane.clear_controls()
	check(grip.active and not actor.is_on_floor(),"Retain airborne support")
	check(low < -40.0 and high > 40.0 and high-low > first_arc + 15.0,
		"Timed effort builds a two-sided arc beyond the first half cycle")
	check(radius < .67 and max_speed > 1.1, "Useful speed within arm reach")
	check(peak_force <= actor.chassis.effective(AndroidChassis.Attribute.MANIPULATION_NEWTONS) + .01,
		"Arm actuator limit holds")
	if cable:
		check(angle > 5.0 and block_speed > .55, "Suspended block responds to effort")
	if bowl:
		check(grip._surface.shape is CapsuleShape3D, "Held actual curved hook")
	var velocity := actor.velocity
	key_tap(KEY_G)
	check(not grip.active and actor.velocity.distance_to(velocity)<.001,"Continuous release")
	var travel := start.distance_to(crane.outlet_position())
	check(travel > 1.0 if moving else travel < .01, "Expected trolley travel")
	check(velocity.length() > .25, "Release during movement")
	print("length=%.3f first block=%.2f first arc=%.2f peak force=%.1f" % [crane.suspension.length(), first_angle, first_arc, peak_force])
	print("cable=%s moving=%s range=%.2f..%.2f peak=%.3f reach=%.3f blockAngle=%.2f blockSpeed=%.3f travel=%.2f release=%s" % [cable,moving,low,high,max_speed,radius,angle,block_speed,travel,velocity])
	await frames(3)
	check(actor.velocity.slide(Vector3.UP).distance_to(velocity.slide(Vector3.UP)) < .10, "Release coasts through three free frames")
