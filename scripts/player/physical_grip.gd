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
# Only one palm moves per step. Distances are local to the acquired member.
const STRIDE := 0.16
var _stepping := false
var _moving_side := 0.0
var _advance := 0.0
var _fraction := 0.0
var _neutral_spread := 0.0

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
var _approach := Vector3.ZERO
var _overloaded := 0.0
var _member_count := 0
var _revision := -1

func _init(owner: OtisController) -> void:
	actor = owner

func surface_normal() -> Vector3:
	return (_surface.global_basis * _normal).normalized() if is_instance_valid(_surface) else Vector3.UP

func shoulders() -> Vector3:
	# Camera clearance can displace the eye independently of the shoulders.
	match actor.locomotion.posture:
		OtisLocomotion.Posture.STANDING: return actor.to_global(Vector3.UP * 1.465)
		OtisLocomotion.Posture.CROUCHING: return actor.to_global(Vector3.UP * .99)
	return actor.to_global(Vector3(0, actor.camera.position.y - 0.11, 0))

func anchor() -> Vector3:
	if _stepping and is_instance_valid(_surface):
		return _surface.to_global(_center + _tangent * _advance * .5 * smoothstep(0,1,_fraction))
	return _surface.to_global(_center) if is_instance_valid(_surface) else shoulders()

func hand_point(side: float) -> Vector3:
	if not is_instance_valid(_surface): return shoulders()
	var local := _center + _tangent * side * _spread
	if _stepping and side == _moving_side:
		local += _tangent * _advance * smoothstep(0,1,_fraction)
		local += _normal * .046 * sin(PI * _fraction)
	return _surface.to_global(local)

# Fixed structural stock can serve as a guard. Classify the struck
# member, never the extent of the whole compound or its supporting wall.
static func rail_member(solver: PhysicsBody3D, member: PhysicsBody3D, shape: CollisionShape3D) -> bool:
	if not is_instance_valid(member) or not is_instance_valid(shape): return false
	if member.is_in_group(&"open_guardrail"): return true
	if not solver is StaticBody3D or not member.has_meta(&"stock_recipe") or not shape.shape is BoxShape3D:
		return false
	var size: Vector3 = shape.shape.size
	var axis := size.max_axis_index()
	return size[axis] >= .4 and absf(shape.global_basis[axis].y) < .55 \
		and size[(axis+1)%3] <= .18 and size[(axis+2)%3] <= .18

func held_guard() -> PhysicsBody3D:
	if active and rail_member(_solver, _member, _surface):
		return _member
	return null

func on_conduit() -> bool:
	return actor.awakening != null and is_instance_valid(_member) and _member.get_meta(&"wake_conduit",false)

func shoulder_axis() -> Vector3:
	if on_conduit(): return Vector3.UP.cross(surface_normal()).normalized()
	if not actor.is_on_floor() and is_instance_valid(_surface) and _surface.shape is BoxShape3D:
		var along := (_surface.global_basis * _tangent).normalized()
		if absf(along.y) <= .7:
			return along.slide(Vector3.UP).normalized()
	return actor.global_basis.x

func rail_fingers() -> Vector3:
	if not is_instance_valid(_surface) or not _surface.shape is BoxShape3D:
		return Vector3.ZERO
	var direction := (_surface.global_basis * _tangent).normalized()
	if absf(direction.y) > .7: return Vector3.ZERO
	# Choose the upper edge on vertical faces. On a horizontal face, curl
	# away from the initial approach, even as the body swings past vertical.
	var across := direction.cross(surface_normal()).normalized()
	var aim := Vector3.UP if absf(across.y) > .5 else _surface.global_basis * _approach
	if across.dot(aim) < 0: across = -across
	var local := _surface.global_basis.inverse() * across
	var axis := local.abs().max_axis_index()
	var edge := surface_bounds().end[axis] - _center[axis] * signf(local[axis])
	return across * maxf(.001,edge)

func hand_planted(side: float) -> bool:
	return not _stepping or _moving_side != side

func press() -> void:
	pending = true
	_pressed_at = Time.get_ticks_usec()

func advance(now := -1) -> void:
	if pending and preload("res://scripts/actions/body_actions.gd").hold_ready(_pressed_at,now):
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
	if body is CraneHook and shape.shape is CapsuleShape3D:
		# Only the crook has room for both hands. The shank is too narrow.
		return body.to_local(hit.position).y < -.38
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
	if actor.awakening and actor.awakening.arms_out: return false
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
	_spread = minf(.092 if on_conduit() else .16, maxf(0, bounds.size[along] * 0.5 - 0.005))
	if (_surface.global_basis * _tangent).dot(actor.global_basis.x) < 0:
		_tangent = -_tangent
	_center[along] = clampf(_center[along], bounds.position[along] + _spread, bounds.end[along] - _spread)
	if on_conduit():
		# Keep both palms on the struck face within the actual rigid links.
		if absf(_normal.y) > .1:
			_forget()
			return false
		_center.y = clampf(_center.y,shape.to_local(shoulders()).y-.15,shape.to_local(shoulders()).y+.16)
	if _member is CraneHook and shape.shape is CapsuleShape3D:
		# A single rigid casting spans several capsule segments. Sample
		# both sides of its bowl in the swivel frame.
		_center = shape.to_local(hit.position)
		_tangent = shape.global_basis.inverse() * _member.global_basis.x
		if _member.global_basis.x.dot(actor.global_basis.x) < 0:
			_tangent = -_tangent
		_spread = .056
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
	_neutral_spread = _spread
	_approach = _surface.global_basis.inverse() * (anchor() - shoulders())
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
		if h.is_empty():
			return []
		if shape_from(h) != _surface and not (_member is CraneHook and h.collider == _member and suitable(h,shape_from(h))):
			return []
		result.append(_surface.to_local(h.position))
	return result

func reachable_pair(center: Vector3, spread := _spread) -> bool:
	for side: float in [-1.0, 1.0]:
		var shoulder := shoulders() + shoulder_axis() * side * 0.20
		var palm := _surface.to_global(center + _tangent * spread * side)
		if shoulder.distance_to(palm) > MAX_REACH + 0.07:
			return false
		var q := PhysicsRayQueryParameters3D.create(shoulder, palm, actor.collision_mask, [actor.get_rid()])
		var h := actor.get_world_3d().direct_space_state.intersect_ray(q)
		if not h.is_empty() and h.position.distance_to(palm) > 0.075:
			return false
	return true

func _forget() -> void:
	active = false
	_stepping = false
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
	if _stepping:
		var origin := _center + _tangent * _spread * _moving_side
		if not clear_step(origin, origin + _tangent * _advance):
			_stepping = false
			status = "Grip travel blocked"
			return
		_fraction = minf(1, _fraction + delta * 2.0 * TRAVEL_SPEED / STRIDE)
		if _fraction >= 1.0:
			_center += _tangent * _advance * .5
			_spread += _moving_side * _advance * .5
			_stepping = false
		status = "Repositioning grip"
		return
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
	if absf(input) < .05: return
	if absf(direction.y) > .7:
		# Uprights retain the short, continuous climbing motion. A full new
		# hand span above the upper hand can exceed reach before the feet lift.
		var next := _center
		var rate := 1.30 if on_conduit() and direction.y*input<0. and actor.gravity>.01 else TRAVEL_SPEED
		next[along] = clampf(next[along] + input * _tangent[along] * rate * delta,
			bounds.position[along] + _spread, bounds.end[along] - _spread)
		var movement := _surface.global_basis * (next - _center)
		if movement.is_zero_approx() or not reachable_pair(next) or actor.test_move(actor.global_transform, movement):
			status = "Grip travel blocked"
			return
		_center = next
		status = "Repositioning grip"
		return
	# Lead with the forward hand, then bring the other hand up. Reverse
	# mid-stride by closing the gap in the opposite direction.
	var sign_along := signf(input)
	_moving_side = sign_along if _spread <= _neutral_spread + .001 else -sign_along
	var start := _center + _tangent * _spread * _moving_side
	var span := STRIDE if _moving_side == sign_along else 2 * (_spread - _neutral_spread)
	var goal := start + _tangent * sign_along * span
	goal[along] = clampf(goal[along], bounds.position[along] + .005, bounds.end[along] - .005)
	_advance = (goal - start).dot(_tangent)
	var change := (goal - start) * .5
	var next_spread := _spread + _moving_side * _advance * .5
	if absf(_advance) < .005 or not reachable_pair(_center + change, next_spread) \
			or actor.test_move(actor.global_transform, _surface.global_basis * change) or not clear_step(start, goal):
		status = "Grip travel blocked"
		return
	_stepping = true
	_fraction = 0.0
	status = "Repositioning grip"

func clear_step(start: Vector3, goal: Vector3) -> bool:
	var a := _surface.to_global(start + _normal * .05)
	var b := _surface.to_global(goal + _normal * .05)
	var space := actor.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(a,b,actor.collision_mask,[actor.get_rid()])
	query.hit_from_inside = true
	if not space.intersect_ray(query).is_empty(): return false
	query.from = b
	query.to = _surface.to_global(goal - _normal * .01)
	return shape_from(space.intersect_ray(query)) == _surface

func update_motion(delta: float, axis: Vector2, reposition: bool) -> void:
	if not attachment_valid() or actor.equipment.held_item() != null or actor.vehicle_seated or actor.placement.is_active():
		release("Grip interrupted.")
		return
	var point := anchor()
	var offset := point - shoulders()
	var hanging := not actor.is_on_floor() and actor.gravity > .01
	if offset.length() > (MAX_REACH + .07 if hanging else 1.02):
		release("Grip lost · out of reach.")
		return
	var grounded := actor.is_on_floor() and actor.gravity > 0.01
	status = "Braced" if grounded else "Hanging" if actor.gravity > 0.01 else "Floating grip"
	if reposition or _stepping:
		traverse(axis if reposition else Vector2.ZERO, delta)
		axis = Vector2.ZERO
		point = anchor()
		offset = point - shoulders()
	# The midpoint guides the body, but while one hand is clear of the
	# surface only the planted hand can exert torque on moving stock.
	if _stepping: point = hand_point(-_moving_side)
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
	if on_conduit():
		# A compliant pair of loaded wrists. The actuator supplies the entire
		# braking impulse, so a sufficiently late catch still slips away.
		var normal := surface_normal()
		var rest := -normal*.38 + Vector3.UP * _rest_offset.y
		var lateral := (offset-rest).slide(Vector3.UP)
		pull = 48.*lateral + 6.5*relative.slide(Vector3.UP) + wish.slide(normal)*2.7
		pull.y = 155.*(offset.y-rest.y) + 23.*relative.y
		if hanging and absf(offset.y)>.41:
			release("Conduit slip · load beyond wrist travel.")
			return
	elif hanging:
		pull = _swing_pull(offset, relative, wish)
	elif not grounded:
		# The vertical arm compliance is continuous as the feet leave the
		# floor. The shoulder can swing laterally on a softer, damped spring.
		var balance := 25.0 * error.slide(Vector3.UP) + 4.5 * relative.slide(Vector3.UP)
		pull = balance + Vector3.UP * pull.y + wish * 3.2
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

# Force along the arms carries gravity and supplies centripetal acceleration.
# Tangential effort adds energy when timed with the arc. The ordinary grip
# actuator bounds their sum and applies the opposite force at the handhold.
func _swing_pull(offset: Vector3, relative: Vector3, wish: Vector3) -> Vector3:
	var radius := maxf(offset.length(), 0.05)
	var radial := offset / radius
	var tangent := relative.slide(radial)
	var tension := actor.gravity * radial.y + tangent.length_squared() / radius
	tension += 400.0 * (radius - .50) + 40.0 * relative.dot(radial)
	var drive := wish.slide(radial)
	if drive.dot(tangent) < 0.0:
		drive *= 1.0 - smoothstep(1.35, 2.10, tangent.length())
	return radial * maxf(tension, 0.0) + drive * 10.0 + tangent * 1.55

# A slide against the hanging block itself can cancel part of the arm pull.
# Return that lost normal momentum once, or bracing against the hook could
# drive the cable sideways even with no swing input.
func react_contact(before_slide: Vector3, delta: float) -> void:
	if not active or not _solver is CraneHook or actor.is_on_floor():
		return
	var lost := before_slide - actor.velocity
	var budget := actor.chassis.effective(AndroidChassis.Attribute.MANIPULATION_NEWTONS) * delta
	for index in actor.get_slide_collision_count():
		var slide := actor.get_slide_collision(index)
		for i in slide.get_collision_count():
			if slide.get_collider(i) != _solver: continue
			var normal := slide.get_normal(i)
			var approach := minf(lost.dot(normal), 0.0)
			if approach >= 0.0: continue
			var hook := _solver as CraneHook
			var impulse := normal * maxf(approach * actor.supporting_load_kg(), -budget)
			hook.apply_impulse(impulse, slide.get_position(i) - hook.global_position)
			return
