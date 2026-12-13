class_name PhysicalGrip
extends RefCounted
## A pair of surface anchors. Only forces cross the grip; the character slide
## and the target's existing rigid-body solver retain ownership of both poses.
const MAX_REACH := 0.67
const TRAVEL_SPEED := 0.29
const FREQUENCY := 14.0

var actor: OtisController
var active := false
var pending := false
var airborne_release := false
var swing_input := 0.0
var force_n := Vector3.ZERO
var status := ""
var _pressed_at := 0
var _member: PhysicsBody3D
var _solver: PhysicsBody3D
var _shape_resource: Shape3D
var _surface: CollisionShape3D
var _center := Vector3.ZERO
var _tangent := Vector3.ZERO
var _normal := Vector3.ZERO
var _spread := 0.0
var _rest_offset := Vector3.ZERO
var _overloaded := 0.0
var _member_count := 0
var _revision := -1

func _init(owner: OtisController) -> void:
	actor = owner

func surface_normal() -> Vector3:
	return (_surface.global_basis * _normal).normalized() if is_instance_valid(_surface) else Vector3.UP

func shoulders() -> Vector3:
	return actor.to_global(Vector3(0, actor.camera.position.y - 0.11, 0))

func anchor() -> Vector3:
	return _surface.to_global(_center) if is_instance_valid(_surface) else shoulders()

func hand_point(side: float) -> Vector3:
	return _surface.to_global(_center + _tangent * side * _spread) if is_instance_valid(_surface) else shoulders()

func press() -> void:
	pending = true
	_pressed_at = Time.get_ticks_usec()

func advance(now := -1) -> void:
	if pending and (Time.get_ticks_usec() if now < 0 else now) - _pressed_at >= PrecisionPlacement.HOLD_THRESHOLD_USEC:
		pending = false
		begin(actor.target_hit(false))

func shape_from(hit: Dictionary) -> CollisionShape3D:
	var body := hit.get("solver_body", hit.get("collider")) as PhysicsBody3D
	if not is_instance_valid(body) or not hit.has("shape"):
		return null
	return body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D

func suitable(hit: Dictionary, shape: CollisionShape3D) -> bool:
	var body := hit.get("collider") as PhysicsBody3D
	if not is_instance_valid(shape) or shape.shape == null or shape.disabled or not is_instance_valid(body) or body is CharacterBody3D or body is AuroraProbe:
		return false
	if body is InteractableObject:
		if body.state != InteractableObject.State.WORLD or body.support_carrier != null:
			return false
		if body is MechanicalComponent and body.installed_mount != null:
			return false
		if body.mobility() != ObjectDefinition.Mobility.FIXED or body.fastened:
			return true
	if shape.shape is BoxShape3D:
		var size: Vector3 = shape.shape.size
		var long_axis := size.max_axis_index()
		return size[(long_axis+1)%3] < 0.38 and size[(long_axis+2)%3] < 0.38 and size[long_axis] > 0.18
	return false

func in_reach(hit: Dictionary) -> bool:
	return hit.has("position") and shoulders().distance_to(hit.position) <= MAX_REACH and suitable(hit, shape_from(hit))

func begin(hit: Dictionary) -> bool:
	if active or actor.vehicle_seated or actor.equipment.held_item() != null or actor.placement.is_active() or actor.locomotion.climbing:
		return false
	var shape := shape_from(hit)
	if not in_reach(hit):
		actor.placement.report_grab("Move within arm’s reach of exposed stock or a handhold.")
		return false
	_member = hit.collider
	_solver = actor.get_parent().fastening.physics_root(_member)
	_surface = shape
	_shape_resource = shape.shape
	_center = shape.to_local(hit.position)
	_normal = (shape.global_basis.inverse() * Vector3(hit.normal)).normalized()
	# Use the struck collision primitive, including the individual flange of
	# compound stock. Traversal remains on that exact surface.
	var bounds := surface_bounds()
	var dimensions := bounds.size
	var normal_axis := _normal.abs().max_axis_index()
	dimensions[normal_axis] = -1
	var along := dimensions.max_axis_index()
	_tangent = Vector3.ZERO
	_tangent[along] = 1.0
	_spread = minf(0.16, maxf(0, bounds.size[along] * 0.5 - 0.005))
	if (_surface.global_basis * _tangent).dot(actor.global_basis.x) < 0:
		_tangent = -_tangent
	_center[along] = clampf(_center[along], bounds.position[along] + _spread, bounds.end[along] - _spread)
	if not shape.shape is BoxShape3D:
		# Sample both actual surfaces on curved or irregular parts.
		var points := surface_pair(_center)
		if points.size() != 2:
			_forget()
			actor.placement.report_grab("Both hands need exposed contact.")
			return false
		_center = (points[0] + points[1]) * 0.5
		var separation := points[1] - points[0]
		_spread = separation.length() * 0.5
		_tangent = separation.normalized()
	if not reachable_pair(_center):
		_forget()
		actor.placement.report_grab("Move closer so both hands can reach.")
		return false
	_rest_offset = actor.global_basis.inverse() * (anchor() - shoulders())
	var system: FasteningSystem = actor.get_parent().fastening
	_member_count = system.connected_members(_member).size()
	_revision = system.topology_revision
	active = true
	airborne_release = false
	_overloaded = 0.0
	status = "Two-hand grip"
	actor.locomotion.cancel_input()
	actor.placement.report_grab(status)
	return true

func surface_bounds() -> AABB:
	if _surface.shape is BoxShape3D:
		var size: Vector3 = _surface.shape.size
		return AABB(-size * 0.5, size)
	return _surface.shape.get_debug_mesh().get_aabb()

func surface_pair(center: Vector3) -> Array[Vector3]:
	var result: Array[Vector3] = []
	var n := (_surface.global_basis * _normal).normalized()
	for side: float in [-1.0, 1.0]:
		var p := _surface.to_global(center + side * _spread * _tangent)
		var q := PhysicsRayQueryParameters3D.create(p + n * 0.09, p - n * 0.12, actor.collision_mask, [actor.get_rid()])
		var h := actor.get_world_3d().direct_space_state.intersect_ray(q)
		if h.is_empty() or shape_from(h) != _surface:
			return []
		result.append(_surface.to_local(h.position))
	return result

func reachable_pair(center: Vector3) -> bool:
	for side: float in [-1.0, 1.0]:
		var shoulder := shoulders() + actor.global_basis.x * side * 0.20
		var palm := _surface.to_global(center + _tangent * _spread * side)
		if shoulder.distance_to(palm) > MAX_REACH + 0.07:
			return false
		var q := PhysicsRayQueryParameters3D.create(shoulder, palm, actor.collision_mask, [actor.get_rid()])
		var h := actor.get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty() and h.position.distance_to(palm) > 0.075:
			return false
	return true

func _forget() -> void:
	active = false
	pending = false
	_member = null
	_solver = null
	_surface = null
	_shape_resource = null
	swing_input = 0.0
	force_n = Vector3.ZERO
	status = ""

func release(reason := "Grip released.") -> void:
	if active:
		airborne_release = not actor.is_on_floor()
		actor.placement.report_grab(reason)
	_forget()

func attachment_valid() -> bool:
	if not is_instance_valid(_surface) or not is_instance_valid(_member) or not is_instance_valid(_solver):
		return false
	if _surface.shape != _shape_resource or _surface.disabled or _surface.is_queued_for_deletion() or not _surface.is_inside_tree() or _member.is_queued_for_deletion() or _solver.is_queued_for_deletion():
		return false
	if _member is InteractableObject and _member.state != InteractableObject.State.WORLD:
		return false
	if _member is MechanicalComponent and is_instance_valid(_member.installed_mount):
		return false
	var system: FasteningSystem = actor.get_parent().fastening
	if _revision != system.topology_revision:
		_revision = system.topology_revision
		return system.physics_root(_member) == _solver and system.connected_members(_member).size() == _member_count
	return true

func traverse(axis: Vector2, delta: float) -> void:
	if axis.is_zero_approx():
		return
	if not _surface.shape is BoxShape3D:
		status = "Grip fixed on this surface"
		return
	var bounds := surface_bounds()
	var along := _tangent.abs().max_axis_index()
	var width := maxf(bounds.size[(along+1)%3], bounds.size[(along+2)%3])
	if bounds.size[along] < 1.7 * width:
		status = "No traversable member here"
		return
	var direction := (_surface.global_basis * _tangent).normalized()
	var input := -axis.y * signf(direction.y) if absf(direction.y) > 0.7 else direction.dot(actor.global_basis * Vector3(axis.x,0,axis.y))
	var next := _center
	next[along] = clampf(next[along] + input * _tangent[along] * TRAVEL_SPEED * delta, bounds.position[along] + _spread, bounds.end[along] - _spread)
	var change := _surface.global_basis * (next - _center)
	if change.is_zero_approx() or not reachable_pair(next) or actor.test_move(actor.global_transform, change):
		status = "Grip travel blocked"
		return
	_center = next
	status = "Repositioning grip"

func update_motion(delta: float, axis: Vector2, reposition: bool) -> void:
	if not attachment_valid() or actor.equipment.held_item() != null or actor.vehicle_seated or actor.placement.is_active():
		release("Grip interrupted.")
		return
	var point := anchor()
	var offset := point - shoulders()
	if offset.length() > 1.02:
		release("Grip lost · out of reach.")
		return
	var grounded := actor.is_on_floor() and actor.gravity > 0.01
	status = "Braced" if grounded else "Hanging" if actor.gravity > 0.01 else "Floating grip"
	if reposition:
		traverse(axis, delta)
		axis = Vector2.ZERO
		point = anchor()
		offset = point - shoulders()
	var payload := _solver as RigidBody3D
	var mass := actor.supporting_load_kg()
	var wish := actor.global_basis * Vector3(axis.x, 0, axis.y)
	var target_velocity: Vector3 = _solver.constant_linear_velocity if _solver is StaticBody3D else Vector3.ZERO
	var moving := payload != null and not payload.freeze
	if moving:
		target_velocity = ContactPush.point_velocity(payload, point)
	var support_velocity := actor.get_platform_velocity() if grounded else Vector3.ZERO
	var relative := target_velocity - (actor.velocity + support_velocity)
	var limit := actor.chassis.effective(AndroidChassis.Attribute.MANIPULATION_NEWTONS)
	var error := offset - actor.global_basis * _rest_offset
	swing_input = move_toward(swing_input,-axis.y if not grounded and actor.gravity>.01 else 0.0, delta*5.0)
	var pull := FREQUENCY * FREQUENCY * error + 2.0 * FREQUENCY * relative
	if not grounded:
		# The vertical arm compliance is continuous as the feet leave the
		# floor. The shoulder can swing laterally on a softer, damped spring.
		var balance := 25.0 * error.slide(Vector3.UP) + 4.5 * relative.slide(Vector3.UP)
		pull = balance + Vector3.UP * pull.y + wish * (9.6 if actor.gravity>.01 else 3.2)
	var reduced_mass := mass
	if moving and not pull.is_zero_approx():
		var contact_mass := ContactPush.effective_mass(payload, point, pull.normalized())
		reduced_mass = 1.0 / (1.0 / mass + 1.0 / maxf(0.01, contact_mass))
	var demand := pull * reduced_mass
	force_n = demand.limit_length(limit)
	_overloaded = _overloaded + delta if demand.length() > limit and offset.length() > MAX_REACH and relative.dot(offset) > 0 else 0.0
	if _overloaded > 0.24:
		release("Grip interrupted · overload.")
		return
	if moving:
		payload.apply_force(-force_n, point - payload.global_position)
	actor.velocity += force_n * delta / mass
	if grounded:
		var horizontal := actor.velocity.slide(Vector3.UP)
		var traction := ContactPush.TRACTION * actor.gravity * delta
		var foot_change := (wish * 1.05 - horizontal).limit_length(traction)
		actor.velocity += foot_change
	actor.velocity.y -= actor.gravity * delta
