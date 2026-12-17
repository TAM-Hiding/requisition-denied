class_name OemPilot
extends RefCounted
## One Development operator owns a VC, independently of the optical feed.
## All key and grip state disappears with the live session.
const PAIRS := [[KEY_J,KEY_L],[KEY_I,KEY_K],[KEY_U,KEY_O]]
var optics: Node
var control: VehicleModule
var arm: VehicleModule
var move := Vector2.ZERO
var yaw := 0.0
var boost := false
var crouch := false
var jump := false
const Grip := preload("res://scripts/robotics/manipulator_grip.gd")
var grips := {}
var _draw_w := 0.0
var _supply := 1.0
var _selected: Grip
var status: String:
	get: return _selected.status if _selected else "No powered arm"
var held: PhysicsBody3D:
	get: return _selected.held if _selected and is_instance_valid(_selected.held) else null
var aim_assist: bool:
	get: return _selected != null and _selected.aim_assist
var _aim_point: Vector3:
	get: return _selected._aim_point if _selected else Vector3.ZERO
var _anchor: Vector3:
	get: return _selected._anchor if _selected else Vector3.ZERO
var _offset: Vector3:
	get: return _selected._offset if _selected else Vector3.ZERO
var _keys := {}
var _steering := 0.0
var _arms: Array[VehicleModule] = []
var _has_legs := false
var _linked := false

func _init(host: Node) -> void:
	optics = host

func start(part: VehicleModule) -> String:
	if not (OS.is_debug_build() or String(ProjectSettings.get_setting("application/config/version","")).ends_with("-dev")):
		return "Development controls unavailable"
	if optics.active() or not is_instance_valid(part): return "Finish the current operation"
	var machine: Dictionary = optics.world.machines.describe(part)
	if not machine.controlled or not machine.oem_powered: return "Fit one healthy controller and a charged pack"
	if machine.owner != "Idle": return "Stop the current operator or route first"
	var primary: VehicleModule = optics.primary(machine)
	if not primary: return "Install an optical package"
	var issue: String = optics.start(primary)
	if not issue.is_empty(): return issue
	control = machine.cluster
	_refresh(machine)
	return ""

func _refresh(machine: Dictionary) -> void:
	_arms.clear()
	_has_legs = machine.roles.has(&"leg")
	for part: VehicleModule in machine.roles.get(&"arm",[]):
		if part.functional(): _arms.append(part)
	_arms.sort_custom(func(a,b): return WorldEntities.id_for(a).naturalnocasecmp_to(WorldEntities.id_for(b)) < 0)
	for part in grips.keys():
		if not is_instance_valid(part) or part not in _arms:
			grips[part].disconnect_arm()
			grips.erase(part)
	for part in _arms:
		if not grips.has(part): grips[part] = Grip.new(part,optics)
	if arm not in _arms: _select(0)

func _select(index: int) -> void:
	# Jog keys do not transfer to another arm. Existing joint targets,
	# grips and assisted reach jobs remain owned by their cartridges.
	for pair in PAIRS:
		for key in pair: _keys.erase(key)
	arm = null if _arms.is_empty() else _arms[index%_arms.size()]
	_selected = grips.get(arm)

func clear() -> void:
	if is_instance_valid(control):
		optics.world.vehicle_drive.clear_command(control)
		optics.world.vehicle_drive.set_parking_brake(control,true)
	control = null
	for grip in grips.values(): grip.disconnect_arm()
	grips.clear()
	_linked = false
	_arms.clear()
	_select(0)
	_keys.clear()
	move = Vector2.ZERO
	yaw = 0
	_steering = 0
	boost = false
	crouch = false
	jump = false

func _axis(negative: int,positive: int) -> float:
	return float(_keys.has(positive))-float(_keys.has(negative))

func route(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if optics.external:
			optics.orbit_motion(event.relative)
			return
		optics.tilt(event.relative.y)
		_steering = clampf(_steering+event.relative.x*.015,-1,1)
		return
	if not event is InputEventKey or event.echo: return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if event.pressed:
		if event.ctrl_pressed or event.meta_pressed: return
		_keys[key] = true
		match key:
			KEY_TAB:
				if _arms.size(): _select(_arms.find(arm)+1)
			KEY_SPACE: jump = true
			KEY_SHIFT:
				for pair in PAIRS:
					if _keys.has(pair[0]) or _keys.has(pair[1]): _linked = true
			KEY_F,KEY_G,KEY_E:
				if key == KEY_G and event.shift_pressed:
					for grip in grips.values(): grip.release()
					_linked = true
				elif _selected:
					_selected.request(key)
			KEY_J,KEY_L,KEY_I,KEY_K,KEY_U,KEY_O:
				_linked = event.shift_pressed or _keys.has(KEY_SHIFT)
	else:
		_keys.erase(key)
		if key == KEY_SHIFT: _linked = false
	move = Vector2(_axis(KEY_A,KEY_D),_axis(KEY_S,KEY_W)).limit_length()
	crouch = _keys.has(KEY_ALT)
	boost = _keys.has(KEY_SHIFT) and not _linked

func _jog(part: VehicleModule) -> Vector3:
	if part != arm and not (_linked and grips.has(part) and is_instance_valid(grips[part].held)):
		return Vector3.ZERO
	var drive := Vector3.ZERO
	for i in PAIRS.size():
		drive[i] = _axis(PAIRS[i][0],PAIRS[i][1])
	# A linked elbow stroke backs off the shoulder and wrist so the
	# jaws follow the rail while the elbows fold. Explicit jogs win.
	if _linked and drive.y != 0. and is_instance_valid(grips[part].held):
		if drive.x == 0.: drive.x = -.42*drive.y
		if drive.z == 0.: drive.z = -.65*drive.y
	return drive

func working(part: VehicleModule = null) -> bool:
	if part == null: part = arm
	return is_instance_valid(part) and grips.has(part) and (grips[part].active() or not _jog(part).is_zero_approx())

func readout() -> String:
	var text := status
	if _selected:
		text = "Arm %d/%d · %s" % [_arms.find(arm)+1,_arms.size(),_selected.readout()]
		for i in _arms.size():
			var other: Grip = grips[_arms[i]]
			if other != _selected and other.active():
				text += " · #%d %s" % [i+1, "%.0f N" % other.load_n if other.held else "reach"]
	text += " · %.0f W" % _draw_w
	if _supply < .999: text += " · Limited %.0f%%" % (100. * _supply)
	if _has_legs: text += "\n"+optics.world.robotics.gait.status
	return text

func tick(machine: Dictionary,scale: float,delta: float) -> void:
	if not is_instance_valid(control) or machine.cluster != control or machine.owner != "Remote pilot" or not machine.controlled or not machine.oem_powered:
		optics.finish()
		return
	_draw_w = machine.oem_w
	_supply = scale
	yaw = clampf(_axis(KEY_Q,KEY_R)+_steering,-1,1)
	_steering = move_toward(_steering,0,delta*5)
	_refresh(machine)
	for part in _arms:
		var grip: Grip = grips[part]
		grip.tick(machine,scale,delta,_jog(part),part==arm)
