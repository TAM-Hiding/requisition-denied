extends RefCounted
## Dynamic extension of PrecisionPlacement. Never owns a world transform.
const CONTACT_RANGE := .006
const MAX_SPIN := 1.65
var _bodies: Array[RigidBody3D] = []
var _arm := .0
var _grip := Vector3.ZERO

func begin(item: InteractableObject, partners: Array, point: Vector3) -> void:
	clear()
	_bodies.append(item)
	_bodies.append_array(partners)
	_grip = item.to_local(point)
	_arm = .08
	for owner in item.get_shape_owners():
		if item.is_shape_owner_disabled(owner): continue
		for index in item.shape_owner_get_shape_count(owner):
			var shape := item.shape_owner_get_shape(owner,index)
			_arm = maxf(_arm,shape.get_debug_mesh().get_aabb().size.length()*.5)
	_arm = minf(_arm,.45)

func clear() -> void:
	_bodies.clear()

# Live joint angles can change while dragging. Probe the current shapes,
# excluding the entire mechanism so adjacent links never count as ground.
func _grounded(c: PlacementClearance) -> bool:
	for part in c.shapes:
		if not is_instance_valid(part) or not part.is_inside_tree() or part.disabled: continue
		var params := c.query(Transform3D.IDENTITY,1,0.,part)
		params.transform = part.global_transform.translated(Vector3.DOWN * CONTACT_RANGE)
		var hit := c.space.get_rest_info(params)
		if not hit.is_empty() and hit.normal.y > .6:
			return true
	return false

func update(p: PrecisionPlacement, item: InteractableObject, delta: float) -> void:
	var mass := 0.
	var moment := Vector3.ZERO
	for body in _bodies:
		if not is_instance_valid(body):
			p.cancel()
			return
		var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
		var center := state.center_of_mass_local if state else body.center_of_mass
		mass += body.mass
		moment += body.to_global(center) * body.mass
	var lever := item.to_global(_grip) - moment / mass
	var capacity := p.available_capacity(Vector2(lever.x,lever.z).length())
	var force := p.actor.chassis.floor_force(p.carried_gear_kg())
	var goal := p.alignment.supported_goal(p,item,item.global_transform,p.target_position())
	item.move_goal = goal.origin
	item.move_force_newtons = 0.
	var turn := (goal.basis.orthonormalized()*item.global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	for packet in p._pending_turns:
		turn = packet * turn
	p._pending_turns.clear()
	turn = turn.normalized()
	if turn.w < 0.: turn = -turn
	if not _grounded(p._clearance):
		return
	# Reduce normal load under a deliberate pull or turn. Every island
	# retains weight even at the edge of support. No stored height target.
	var travel := (goal.origin - item.global_position).length()
	var effort := clampf(maxf(travel*20.,turn.get_angle()*100.),0.,1.)
	var relief := minf(force*.75 / mass,minf(.65,capacity / mass)*p.actor.gravity) * effort
	# The horizontal controller spends the resultant force left after
	# unloading the floor and reserving effort for a turning couple.
	var lift := mass * relief
	var couple := minf(force*.5,capacity*p.actor.gravity)
	item.move_force_newtons = sqrt(maxf(0.,force*force - lift*lift - couple*couple))
	var acceleration := Vector3.UP * relief
	if _bodies.size() > 1:
		# A light hinge cannot transmit an entire drag through its own
		# acceleration cap. Share the same acceleration across live islands,
		# retaining relative motion, joint limits and individual contacts.
		var error := (goal.origin-item.global_position).slide(Vector3.UP)
		var desired := (error*4.).limit_length(item.move_speed*item.move_speed_scale)
		var speed := item.linear_velocity.slide(Vector3.UP)
		var limit := minf(item.move_acceleration,item.move_force_newtons/mass)
		acceleration += ((desired-speed)/maxf(delta,.001)).limit_length(limit)
		item.move_force_newtons = 0.
	for body in _bodies:
		body.apply_central_force(acceleration * body.mass)
	# Turn the touched island. Jolt resolves contact pivots, reaction
	# torques and limits on connected joints. Drop blocked input each tick.
	var inverse := item.get_inverse_inertia_tensor()
	if absf(inverse.determinant()) < 1e-12: return
	# A sideways pull on a tall load can roll it over its leading edge.
	# Spend only the reserved couple to damp that roll during translation.
	# Let joints and intentional tips coast when the turn gesture ends.
	var target := Vector3.ZERO
	if turn.get_angle() >= .0001:
		target = turn.get_axis() * minf(MAX_SPIN, turn.get_angle() / maxf(.001,delta))
	elif _bodies.size() > 1 or p.rotating or (goal.origin-item.global_position).slide(Vector3.UP).length() < .01:
		return
	var impulse := inverse.inverse() * (target - item.angular_velocity)
	var budget := couple * _arm
	item.apply_torque_impulse(impulse.limit_length(budget * delta))
