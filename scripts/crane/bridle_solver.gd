class_name BridleSolver
extends RefCounted
## Solve both tensile rows against the same two bodies and the same hoist line.
## No extra line, mass or transfer of body transforms is introduced.

static func solve(rig: CraneRigging, hook: PhysicsDirectBodyState3D, load_state: PhysicsDirectBodyState3D,
		delta: float, support: Vector3, support_speed: float) -> void:
	var start := hook.transform * rig._hook_local
	var hook_arm := start - hook.transform * hook.center_of_mass_local
	var hook_velocity := hook.linear_velocity + hook.angular_velocity.cross(hook_arm)
	var points: Array[Vector3] = [load_state.transform * rig._load_local, load_state.transform * rig.second_local]
	if not start.is_finite() or not points[0].is_finite() or not points[1].is_finite():
		rig.detach()
		return
	var dirs: Array[Vector3] = []
	var hook_torque: Array[Vector3] = []
	var load_torque: Array[Vector3] = []
	var excess := Vector2.ZERO
	var diagonal := Vector2.ZERO
	var cosine := Vector2.ZERO
	var limits := Vector2(rig.first_limit_n, rig.second_limit_n) * delta
	var inv_mass := hook.inverse_mass + load_state.inverse_mass
	for i in 2:
		var offset: Vector3 = points[i] - start
		var distance := offset.length()
		var axis := offset.normalized()
		var arm: Vector3 = points[i] - load_state.transform * load_state.center_of_mass_local
		var length := rig.length_m if i == 0 else rig.second_length_m
		var error := distance - length
		var allowed := -minf(rig.max_correction_mps, error * 0.42 / delta) if error > 0.0 else -error / delta
		dirs.append(axis)
		hook_torque.append(_torque(rig._hook, hook_arm, axis))
		load_torque.append(_torque(rig.load_body, arm, axis))
		excess[i] = (load_state.linear_velocity + load_state.angular_velocity.cross(arm) - hook_velocity).dot(axis) - allowed
		diagonal[i] = inv_mass + hook_torque[i].dot(hook.inverse_inertia_tensor * hook_torque[i]) \
			+ load_torque[i].dot(load_state.inverse_inertia_tensor * load_torque[i])
		cosine[i] = axis.dot(support)
		rig._update_visual(start, points[i], i, length)
		if i == 0:
			rig.slack_m = maxf(0.0, -error)
		else:
			rig.second_slack_m = maxf(0.0, -error)
	# The off-diagonal entry measures how one leg changes separation at the other.
	var off := inv_mass * dirs[0].dot(dirs[1]) + hook_torque[0].dot(hook.inverse_inertia_tensor * hook_torque[1]) \
		+ load_torque[0].dot(load_state.inverse_inertia_tensor * load_torque[1])
	var impulses := _pair(diagonal, off, excess, limits)
	var reaction := support_speed - hook.linear_velocity.dot(support)
	if support.length_squared() > 0.5 and reaction > hook.inverse_mass * impulses.dot(cosine):
		diagonal -= hook.inverse_mass * cosine * cosine
		off -= hook.inverse_mass * cosine.x * cosine.y
		impulses = _pair(diagonal, off, excess - reaction * cosine, limits)
	var budget := (rig.load_mass_kg + rig._hook.mass) * rig.max_acceleration_mps2 * delta
	if impulses.x + impulses.y > budget:
		impulses *= budget / (impulses.x + impulses.y)
	if not impulses.is_finite():
		rig.detach()
		return
	for i in 2:
		if impulses[i] <= 0.0:
			continue
		var impulse := dirs[i] * impulses[i]
		rig.hook_impulse += impulse
		load_state.apply_impulse(-impulse, points[i] - load_state.transform.origin)
	if not rig.hook_impulse.is_zero_approx():
		hook.apply_impulse(rig.hook_impulse, start - hook.transform.origin)
	rig.first_tension_n = impulses.x / delta
	rig.second_tension_n = impulses.y / delta
	rig.tension_newtons = rig.hook_impulse.length() / delta

static func _torque(body: RigidBody3D, arm: Vector3, axis: Vector3) -> Vector3:
	if body.lock_rotation:
		return Vector3.ZERO
	var t := arm.cross(axis)
	return Vector3(0 if body.axis_lock_angular_x else t.x, 0 if body.axis_lock_angular_y else t.y, 0 if body.axis_lock_angular_z else t.z)

## Exact unconstrained solution, then the best feasible edge of the impulse box.
static func _pair(diag: Vector2, off: float, rhs: Vector2, cap: Vector2) -> Vector2:
	diag.x = maxf(diag.x, 0.00000001)
	diag.y = maxf(diag.y, 0.00000001)
	var det := diag.x * diag.y - off * off
	if det > 0.0000001 * diag.x * diag.y:
		var raw := Vector2(diag.y * rhs.x - off * rhs.y, diag.x * rhs.y - off * rhs.x) / det
		if raw.x >= 0 and raw.y >= 0 and raw.x <= cap.x and raw.y <= cap.y:
			return raw
	var best := Vector2.ZERO
	var best_cost := 0.0
	for axis in 2:
		var other := 1 - axis
		for fixed: float in [0.0, cap[axis]]:
			var v := Vector2.ZERO
			v[axis] = fixed
			v[other] = clampf((rhs[other] - off * fixed) / diag[other], 0.0, cap[other])
			var cost := 0.5 * (diag * v).dot(v) + off * v.x * v.y - rhs.dot(v)
			if cost < best_cost:
				best_cost = cost
				best = v
	return best
