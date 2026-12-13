class_name CraneLoadObstruction
extends RefCounted
## Check the load side of a lift. The cable brake already monitors the hook side.
const STRETCH_M := 0.065
const CONFIRM_SECONDS := 0.16
const RECHECK_SECONDS := 0.15
var _stationary_seconds := 0.0
var _recheck_delay := 0.0
var _blocker: WeakRef
var _height := 0.0
var _body_origin := Vector3.ZERO
var _hook_origin := Vector3.ZERO
var _body_rotation := Quaternion.IDENTITY

func reset() -> void:
	_stationary_seconds = 0.0
	_blocker = null
	_recheck_delay = 0.0

func message() -> String:
	var body := _blocker.get_ref() as Node if _blocker else null
	if not is_instance_valid(body):
		return ""
	var label := String(body.name).capitalize()
	if body is InteractableObject and body.definition:
		label = body.definition.display_name
	return "Load obstructed by %s during upward travel. Lower or reposition the rig." % label

func stop_raising(crane: BridgeCrane, delta: float) -> bool:
	var rig := crane.rigging
	if not rig.is_attached():
		reset()
		return false
	var load_body := rig.load_body
	var hook_shift := rig.hook_point() - _hook_origin
	if _blocker and (not _blocker.get_ref() or crane.suspension.target < _height - 0.005
			or load_body.global_position.distance_to(_body_origin) > 0.06
			or load_body.global_basis.get_rotation_quaternion().angle_to(_body_rotation) > 0.12
			or Vector2(hook_shift.x, hook_shift.z).length() > 0.15):
		reset()
	_recheck_delay = maxf(0.0, _recheck_delay - delta)
	var wants_raise := crane.suspension.target > crane.suspension.height + 0.0001
	if wants_raise and _blocker:
		# Repeated raise inputs against the same barrier must not keep winding in
		# a fraction more line. Recheck so removing the obstacle permits recovery.
		if _recheck_delay > 0.0:
			return true
		_recheck_delay = RECHECK_SECONDS
		var blocking_body := upward_blocker(load_body)
		if blocking_body:
			_blocker = weakref(blocking_body)
			return true
		reset()
	if not wants_raise or rig.tension_newtons < rig.load_mass_kg * 6.0:
		_stationary_seconds = 0.0
		return false
	var stretch := rig.hook_point().distance_to(rig.load_point()) - rig.length_m
	if rig.second_length_m > 0:
		stretch = maxf(stretch, rig.hook_point().distance_to(load_body.to_global(rig.second_local)) - rig.second_length_m)
	if stretch < STRETCH_M or absf(load_body.linear_velocity.y) > 0.06 or load_body.angular_velocity.length() > 0.16:
		_stationary_seconds = 0.0
		return false
	_stationary_seconds += delta
	if _stationary_seconds < CONFIRM_SECONDS:
		return false
	_stationary_seconds = 0.0
	var body := upward_blocker(load_body)
	if body == null:
		_blocker = null
		return false
	_blocker = weakref(body)
	_recheck_delay = RECHECK_SECONDS
	_height = crane.suspension.height
	_body_origin = load_body.global_position
	_hook_origin = rig.hook_point()
	_body_rotation = load_body.global_basis.get_rotation_quaternion()
	return true

static func upward_blocker(body: RigidBody3D) -> PhysicsBody3D:
	var probe := PhysicsTestMotionParameters3D.new()
	probe.from = body.global_transform
	probe.motion = Vector3.UP * 0.025
	probe.max_collisions = 16
	probe.margin = 0.0005
	var result := PhysicsTestMotionResult3D.new()
	if not PhysicsServer3D.body_test_motion(body.get_rid(), probe, result):
		return null
	for i in result.get_collision_count():
		if result.get_collision_normal(i).dot(Vector3.UP) < -0.35:
			return result.get_collider(i) as PhysicsBody3D
	return null
