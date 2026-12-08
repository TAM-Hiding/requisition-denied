extends SceneTree
## Exercise the actual mouse routing in fixed angular steps, including both
## vertical crossings. Flight and the connection lifecycle have their own trials.
var session: ProbeRemote
var probe: ObservationProbe
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func mouse(delta: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = delta / session.actor.mouse_sensitivity
	session.route(event)

func button(index: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.pressed = down
	session.route(event)

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	session.route(event)

func loop_trial(inspection: bool) -> void:
	session.fpv = not inspection
	var initial := session.optical_basis()
	var worst_step := 0.0
	for step in 72:
		var previous := session.optical_basis().get_rotation_quaternion()
		mouse(Vector2(0, -TAU / 72.0))
		session.tick()
		var pose := session.camera.global_basis
		worst_step = maxf(worst_step, previous.angle_to(pose.get_rotation_quaternion()))
		if step == 17:
			check(-pose.z.dot(initial.y) > .999, "Looks straight up")
		elif step == 35:
			check(pose.y.dot(initial.y) < -.999, "Inverted after half a loop")
			button(MOUSE_BUTTON_RIGHT, true)
			session.tick()
			check(probe.command.dot(Vector3.UP) > .999, "RMB stays gravity-up while inverted")
			button(MOUSE_BUTTON_RIGHT, false)
			button(MOUSE_BUTTON_LEFT, true)
			session.tick()
			check(probe.command.dot(Vector3.DOWN) > .999, "LMB stays gravity-down while inverted")
			button(MOUSE_BUTTON_LEFT, false)
	check(session.optical_basis().is_equal_approx(initial) and rad_to_deg(worst_step)<5.1,
		"Completes continuous loop without a discontinuity at either pole")

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready: await physics_frame
	session = facility.get_node("InteractionUI").probe_remote
	probe = facility.scrap_supply.dispense_probe()
	check(session.start(probe), "Native pilot session")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(640,0)
	motion.screen_relative = Vector2(32,0)
	var initial := session.aim
	session.route(motion)
	check(absf(initial.angle_to(session.aim) - 32.0 * session.actor.mouse_sensitivity) < .0001, "Uses physical pixels when viewport stretches relative motion")
	session.aim = initial
	loop_trial(false)
	loop_trial(true)
	session.fpv = true
	for pulse in 10: button(MOUSE_BUTTON_WHEEL_RIGHT, true)
	for step in 85: session.tick()
	check(is_equal_approx(rad_to_deg(session.roll_angle),65.0), "Wheel bank saturates at 65 degrees")
	var banked := session.optical_basis()
	key(KEY_D,true)
	session.tick()
	check(probe.command.dot(banked.x)>.999, "Strafing follows the optical right axis in bank")
	key(KEY_D,false)
	mouse(Vector2(-.3,.2))
	session.tick()
	check(absf(session.optical_basis().determinant()-1)<.00001, "Mixed-axis optical steering stays orthonormal")
	var bank := session.roll_angle
	for step in 100: session.tick()
	check(is_equal_approx(session.roll_angle,bank), "FPV holds intentional bank after release")
	key(KEY_V,true)
	key(KEY_V,false)
	for step in 100: session.tick()
	check(is_zero_approx(session.roll_angle), "Inspection gently releases intentional bank")
	var settings := session.actor.placement.mechanical_settings
	var older := settings.values.duplicate(true)
	older.controls.erase("probe_roll_sensitivity")
	check(settings.apply(older).is_empty() and settings.values.controls.probe_roll_sensitivity==1.0, "Earlier operator settings use default sensitivity")
	var configured := settings.values.duplicate(true)
	configured.controls.probe_roll_sensitivity = .5
	var path := "user://rd025a-roll-%d.json" % OS.get_process_id()
	check(settings.apply(configured).is_empty() and settings.save_file(path).is_empty(), "Store sensitivity through operator settings")
	var reloaded := MechanicalInteractionSettings.new()
	check(reloaded.load_file(path).is_empty() and reloaded.values.controls.probe_roll_sensitivity==.5, "Saved sensitivity survives reopening")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	button(MOUSE_BUTTON_WHEEL_LEFT,true)
	session.tick()
	check(is_equal_approx(rad_to_deg(session.roll_target),-7), "Sensitivity scales wheel tilt")
	session.finish()
	facility.queue_free()
	await process_frame
	# The audio mixer releases the physical latch/hover voices on its own
	# clock, even when a fixed-fps headless run advances much faster.
	var drain := Time.get_ticks_msec() + 180
	while Time.get_ticks_msec() < drain: await process_frame
	print("RD-025A optical controls: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
