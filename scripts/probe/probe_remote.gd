class_name ProbeRemote
extends RefCounted
## A transient pilot, independent optics and one physically simulated chassis.
const MAX_BANK := deg_to_rad(65.0)
const ROLL_RATE := deg_to_rad(105.0)
const TILT_STEP := deg_to_rad(14.0)
var actor: OtisController
var probe: ObservationProbe
var camera: Camera3D
var keys := {}
var buttons := {}
var fpv := true
var roll_angle := 0.0
var roll_target := 0.0
var aim := Quaternion.IDENTITY
var exterior := false
var nesting := false
var connected := false
var _tilt_hold := 0.0
var _exit_keys := {}
var _exit_buttons := {}

func active() -> bool:
	return connected

func start(item: ObservationProbe) -> bool:
	if connected or not actor.controls_enabled or not is_instance_valid(item) or actor.vehicle_seated or actor.physical_grip.active or actor.placement.is_active() or actor.locomotion.climbing or not item.deployable(): return false
	var ui := actor.get_parent().get_node("InteractionUI")
	if ui.crane_control.active() or ui.strap_mode.active or actor.equipment.dumping or actor.view_camera.orbiting:
		return false
	if item.mode == "idle" and not item.launch(): return false
	probe = item
	if probe.mode == "nested": probe.mode = "surface"
	keys.clear()
	buttons.clear()
	_remember_depressed_inputs()
	_release_actions()
	connected = true
	exterior = false
	nesting = false
	roll_angle = 0.0
	roll_target = 0.0
	_tilt_hold = 0.0
	# Heading is also present in older world saves. Select a well-defined
	# meridian when reconnecting to a probe looking directly up or down.
	var reference := Vector3.BACK if absf(probe.heading.y) > 0.999 else Vector3.UP
	aim = Basis.looking_at(probe.heading, reference).get_rotation_quaternion()
	actor.set_tool_aiming(false)
	actor.locomotion.cancel_input()
	ui.cancel_hold()
	ui.suspend_tool_input()
	ui.turning = null
	actor.controls_enabled = false
	actor.probe_piloting = true
	camera = Camera3D.new()
	camera.near = .006
	camera.fov = 76
	camera.cull_mask = actor.view_camera.cull_mask
	actor.get_parent().add_child(camera)
	probe.tree_exiting.connect(finish,CONNECT_ONE_SHOT)
	FacilitySound.play(probe,&"probe_latch",.45)
	tick(0.0)
	camera.make_current()
	return true

func finish() -> void:
	if not connected: return
	connected = false
	if is_instance_valid(probe):
		if probe.tree_exiting.is_connected(finish): probe.tree_exiting.disconnect(finish)
		probe.set_command(Vector3.ZERO,false)
		probe.shell.show()
		FacilitySound.play(probe,&"probe_latch",.35)
	_exit_keys.merge(keys, true)
	_exit_buttons.merge(buttons, true)
	keys.clear()
	buttons.clear()
	_release_actions()
	if is_instance_valid(actor) and actor.is_inside_tree():
		actor.controls_enabled = true
		actor.probe_piloting = false
		actor.locomotion.cancel_input()
		actor.view_camera.restore_view()
	if is_instance_valid(camera): camera.queue_free()
	camera = null
	probe = null

# A key can remain physically held while its Otis action is released at
# entry. Consume its eventual release even if Esc ends this session first.
func _remember_depressed_inputs() -> void:
	for action in InputMap.get_actions():
		if not Input.is_action_pressed(action):
			continue
		for binding in InputMap.action_get_events(action):
			if binding is InputEventKey:
				var key := _key(binding)
				if Input.is_physical_key_pressed(key):
					_exit_keys[key] = true
			elif binding is InputEventMouseButton and Input.is_mouse_button_pressed(binding.button_index):
				_exit_buttons[binding.button_index] = true

func _release_actions() -> void:
	for action in InputMap.get_actions():
		if Input.is_action_pressed(action):
			Input.action_release(action)

func _key(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode

# A release or OS key repeat from a finished remote session still belongs to
# that session. A new physical press always belongs to the current operator.
func consume_pilot_release(event: InputEvent) -> bool:
	var held: Dictionary
	var code: int
	if event is InputEventKey:
		held = _exit_keys
		code = _key(event)
	elif event is InputEventMouseButton:
		held = _exit_buttons
		code = event.button_index
	else:
		return false
	if not held.has(code):
		return false
	if event.is_echo():
		for action in InputMap.get_actions():
			if event.is_action(action):
				Input.action_release(action)
		return true
	held.erase(code)
	return not event.is_pressed()

func optical_basis() -> Basis:
	return Basis(aim * Quaternion(Vector3.FORWARD, roll_angle))

func _steer(motion: Vector2) -> void:
	var delta := motion * actor.mouse_sensitivity
	var bank := Quaternion(Vector3.FORWARD, roll_angle)
	var view := aim * bank
	var yaw_axis := view * Vector3.UP if fpv else Vector3.UP
	view = Quaternion(yaw_axis, -delta.x) * view * Quaternion(Vector3.RIGHT, -delta.y)
	aim = (view * bank.inverse()).normalized()

func route(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		finish()
		return
	if not is_instance_valid(probe) or not probe.deployable():
		finish()
		return
	if event is InputEventMouseMotion:
		# Physical screen pixels keep captured mouse sensitivity independent of viewport stretch.
		var motion: Vector2 = event.screen_relative
		_steer(event.relative if motion.is_zero_approx() else motion)
	elif event is InputEventMouseButton:
		var button: MouseButton = event.button_index
		if button in [MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT] and event.pressed:
			var step := -1.0 if button == MOUSE_BUTTON_WHEEL_LEFT else 1.0
			var factor: float = event.factor if event.factor > 0.0 else 1.0
			roll_target = clampf(roll_target + step * factor * TILT_STEP * _sensitivity(), -MAX_BANK, MAX_BANK)
			_tilt_hold = 0.30
		elif button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if event.pressed: buttons[button] = true
			else: buttons.erase(button)
	elif event is InputEventKey and not event.echo:
		var key := _key(event)
		if event.pressed:
			keys[key] = true
			match key:
				KEY_C: exterior = not exterior
				KEY_V: fpv = not fpv
				KEY_SPACE:
					if probe.mode == "surface":
						nesting = false
						probe.jump_from_surface()
				KEY_E:
					nesting = false
					if probe.mode == "flight": probe.attach_surface(-optical_basis().z)
					else: probe.detach_surface()
				KEY_N:
					nesting = probe.nest(-optical_basis().z)
		else: keys.erase(key)

func _sensitivity() -> float:
	return actor.placement.mechanical_settings.values.controls.probe_roll_sensitivity

func _update_bank(delta: float) -> void:
	var direction := float(keys.has(KEY_R)) - float(keys.has(KEY_Q))
	var rate := ROLL_RATE * _sensitivity()
	_tilt_hold = maxf(0, _tilt_hold - delta)
	if not is_zero_approx(direction):
		roll_target = clampf(roll_target + direction * rate * delta, -MAX_BANK, MAX_BANK)
	elif not fpv and _tilt_hold <= 0:
		roll_target = move_toward(roll_target, 0, rate * delta)
	roll_angle = move_toward(roll_angle, roll_target, rate * delta)
	if not fpv:
		# Gently correct incidental bank towards the nearest level horizon.
		# Near a pole the horizon has no unique direction. Keeping the
		# current meridian there avoids a sudden half-turn during loops.
		var base := Basis(aim)
		var level := Vector3.UP.cross(base.z)
		if level.length_squared() > 0.02:
			level = level.normalized()
			if level.dot(base.x) < 0: level = -level
			var correction := base.x.signed_angle_to(level, -base.z)
			aim = (aim * Quaternion(Vector3.FORWARD, clampf(correction, -delta, delta))).normalized()

func tick(delta := 1.0 / 60.0) -> void:
	if not connected: return
	if not is_instance_valid(probe) or not probe.deployable() or (nesting and probe.mode=="nested"):
		finish()
		return
	if nesting and probe.mode == "flight": nesting = false
	_update_bank(delta)
	var look := optical_basis()
	var forward := -look.z
	var right := look.x
	var ascend := float(buttons.has(MOUSE_BUTTON_RIGHT)) - float(buttons.has(MOUSE_BUTTON_LEFT))
	if probe.mode=="surface":
		right = right.slide(probe.up_normal)
		if right.length_squared() < .01: right = forward.cross(probe.up_normal)
		right = right.normalized()
		forward = probe.up_normal.cross(right).normalized()
		if forward.dot(-look.z)<-.1 or (absf(forward.dot(-look.z))<=.1 and forward.y<0): forward = -forward
		ascend = 0
	var direction := forward*(float(keys.has(KEY_W))-float(keys.has(KEY_S))) + right*(float(keys.has(KEY_D))-float(keys.has(KEY_A))) + Vector3.UP*ascend
	probe.set_optical_basis(look)
	var fine := keys.has(KEY_CTRL)
	probe.set_command(direction, fine, keys.has(KEY_SHIFT) and not fine)
	probe.shell.visible = exterior
	var eye := probe.global_position-look.z*.018
	if exterior:
		var wanted := probe.global_position+look*Vector3(0,.095,.32)
		var hit := probe.ray(probe.global_position,wanted)
		eye = wanted if hit.is_empty() else Vector3(hit.position)+Vector3(hit.normal)*.009
		var sight := eye.direction_to(probe.global_position)
		if sight.length_squared() > 0.99:
			var up := look.y if absf(sight.dot(look.y)) < .99 else look.x
			look = Basis.looking_at(sight,up)
	camera.global_transform = Transform3D(look,eye)
