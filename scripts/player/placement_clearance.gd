class_name PlacementClearance
extends RefCounted
## Queries use the original collider and its local offset.
const SWEEP_MARGIN := 0.008
const RELEASE_MARGIN := 0.001
const WORLD_CONTACT_EPSILON := 0.00002
const PICKUP_LIMIT := 0.025
const MAX_SLIDE_STEPS := 4
const MOTION_EPSILON := 0.00001
const CONTACT_PROBE := 0.018
const MAX_CONTACT_TURN := 0.025
const MIN_CONTACT_PROGRESS := 0.00005

var collider: CollisionShape3D
var shapes: Array[CollisionShape3D] = []
var item: InteractableObject
var space: PhysicsDirectSpaceState3D
var radius: float
var _contact_normal := Vector3.ZERO

var offsets := {}
var exclusions: Array[RID] = []

func configure(body: InteractableObject, partners: Array = []) -> bool:
	# Generated moving links have engine-assigned child names. The solver's
	# enabled shape owners determine what actually occupies space.
	collider = null
	shapes.clear()
	radius = 0.0
	offsets.clear()
	exclusions.clear()
	for source: RigidBody3D in [body]+partners:
		var before := shapes.size()
		exclusions.append(source.get_rid())
		for owner in source.get_shape_owners():
			if source.is_shape_owner_disabled(owner) or source.shape_owner_get_shape_count(owner) == 0:
				continue
			if source.shape_owner_get_shape_count(owner) != 1:
				return false
			var part := source.shape_owner_get_owner(owner) as CollisionShape3D
			if part == null or not (part.shape is BoxShape3D or part.shape is SphereShape3D
					or part.shape is CapsuleShape3D or part.shape is CylinderShape3D
					or part.shape is ConvexPolygonShape3D):
				return false
			if collider == null: collider = part
			shapes.append(part)
			offsets[part] = part.transform if source == body else body.global_transform.affine_inverse()*part.global_transform
			var bounds: AABB = offsets[part] * part.shape.get_debug_mesh().get_aabb()
			radius = maxf(radius, bounds.position.abs().max(bounds.end.abs()).length())
		if shapes.size() == before: return false
	item = body
	space = body.get_world_3d().direct_space_state
	return not shapes.is_empty()

func query(pose: Transform3D, mask: int, extra_margin: float = 0.0,
		part: CollisionShape3D = null) -> PhysicsShapeQueryParameters3D:
	if part == null:
		part = collider
	var parameters := PhysicsShapeQueryParameters3D.new()
	parameters.shape = part.shape
	parameters.transform = pose * offsets[part]
	parameters.collision_mask = mask
	parameters.exclude = exclusions.duplicate()
	parameters.margin = RELEASE_MARGIN + extra_margin
	return parameters

func clear(pose: Transform3D, mask: int = 3, extra_margin: float = 0.0) -> bool:
	for part in shapes:
		if not space.intersect_shape(query(pose, mask, extra_margin, part), 1).is_empty():
			return false
	return true

func rest_contact(pose: Transform3D, mask := 3) -> Dictionary:
	for part in shapes:
		var contact := space.get_rest_info(query(pose, mask, 0.0, part))
		if not contact.is_empty():
			return contact
	return {}

func sweep_fractions(pose: Transform3D, motion: Vector3, margin: float) -> Vector2:
	var fractions := Vector2.ONE
	for part in shapes:
		var parameters := query(pose, 3, margin - RELEASE_MARGIN, part)
		parameters.motion = motion
		var hit := space.cast_motion(parameters)
		fractions = fractions.min(Vector2(hit[0], hit[1]))
	return fractions

## Check the real occupied volume without the manipulation margin.
func physically_clear(pose: Transform3D) -> bool:
	return clear(pose, 2, -RELEASE_MARGIN) and world_clear(pose)

func release_clear(pose: Transform3D) -> bool:
	# Retain the personal-space margin around Otis; only world fixtures may touch.
	return clear(pose, 2) and world_clear(pose)

func world_clear(pose: Transform3D) -> bool:
	return clear(pose, 1, -RELEASE_MARGIN) or overlap_depth(pose) <= WORLD_CONTACT_EPSILON

func overlap_depth(pose: Transform3D) -> float:
	return penetration(pose).x

## Peak depth and sum of manifold depths. A corner can improve along one
## face while another face remains tangent to the requested direction.
func penetration(pose: Transform3D) -> Vector2:
	var depths := Vector2.ZERO
	for part in shapes:
		var params := query(pose, 1, -RELEASE_MARGIN, part)
		var contacts := space.collide_shape(params, 32)
		if contacts.is_empty() and not _face_contacts_only(params):
			return Vector2(INF, INF)
		if contacts.size() >= 64:
			return Vector2(INF, INF)
		for i in range(0, contacts.size(), 2):
			var depth := contacts[i].distance_to(contacts[i + 1])
			depths.x = maxf(depths.x, depth)
			depths.y += depth
	return depths

func blocked_reason(pose: Transform3D) -> String:
	if not clear(pose, 2):
		return "Placement blocked by Otis. Step clear of the workpiece."
	for part in shapes:
		var hits := space.intersect_shape(query(pose, 1, -RELEASE_MARGIN, part), 1)
		if not hits.is_empty():
			var body := FasteningSystem.logical_body(hits[0].collider, hits[0].shape)
			var label := String(body.name).capitalize()
			if body is InteractableObject and body.definition != null:
				label = body.definition.display_name
			return "Placement blocked by %s. Move away from the intersecting surface." % label
	return "Placement blocked."

func depart_resting_pose(pose: Transform3D, displacement: Vector3) -> Transform3D:
	if not physically_clear(pose):
		return pose
	var contact := rest_contact(pose)
	if not contact.is_empty():
		var normal: Vector3 = contact.normal
		displacement -= normal * minf(0.0, displacement.dot(normal))
	if displacement.length_squared() <= MOTION_EPSILON * MOTION_EPSILON:
		return pose
	var safe_fraction := sweep_fractions(pose, displacement, 0.0).x
	var candidate := pose.translated(displacement * safe_fraction)
	return candidate if physically_clear(candidate) else pose

## Recover only local resting contacts. Both sweeps include the player and world.
func pickup_pose(pose: Transform3D, debug_failure := false, preferred := Vector3.ZERO) -> Transform3D:
	if clear(pose):
		return pose
	var motion := PhysicsTestMotionParameters3D.new()
	motion.exclude_bodies = exclusions
	motion.from = pose
	motion.margin = 0.003
	motion.max_collisions = 8
	motion.recovery_as_collision = true
	var result := PhysicsTestMotionResult3D.new()
	PhysicsServer3D.body_test_motion(item.get_rid(), motion, result)
	var recovery := result.get_travel()
	var recovered := pose
	recovered.origin += recovery
	if recovery.length() <= PICKUP_LIMIT and clear(recovered):
		return recovered

	var normals: Array[Vector3] = []
	var combined := Vector3.ZERO
	for index in result.get_collision_count():
		var normal := result.get_collision_normal(index)
		if not normals.any(func(existing: Vector3) -> bool: return existing.dot(normal) > 0.999):
			normals.append(normal)
			combined += normal
	var initial := query(pose, 3)
	var resting := rest_contact(pose)
	if not resting.is_empty() and not normals.any(func(normal: Vector3) -> bool: return normal.dot(resting.normal) > 0.999):
		normals.append(resting.normal)
		combined += resting.normal
	var directions := normals.duplicate()
	directions.push_front(combined.normalized())
	directions.append(Vector3.UP)
	directions.append(clip_motion(preferred.normalized(), normals).normalized())
	directions.append((combined.normalized() + preferred.normalized()).normalized())
	var starts_clear := physically_clear(pose)
	var attempts: Array[Dictionary] = []
	motion.recovery_as_collision = false
	# The backend recovers before sweeping. Short outward alternatives can
	# clear a second resting contact that the recovery result alone missed.
	for direction: Vector3 in directions:
		if direction.is_zero_approx() or normals.any(func(normal: Vector3) -> bool: return direction.dot(normal) < -0.001):
			continue
		for length in [0.006, 0.012, 0.018]:
			motion.motion = direction * length
			# A valid resting pose can touch the manipulation margin. Test an
			# extraction with actual geometry before asking for preview clearance.
			if starts_clear:
				var end := pose.translated(motion.motion)
				var safe := sweep_fractions(pose, motion.motion, 0.0)
				if safe[0] >= 1.0 and clear(end):
					return end
				if debug_failure:
					var sample := pose.translated(motion.motion * safe[1])
					var hits := space.intersect_shape(query(sample, 3), 1)
					attempts.append({"direction": direction, "destination": end.origin,
						"result": "exact sweep" if safe[0] < 1.0 else "preview margin",
						"blocker": _pickup_blocker(hits[0].collider) if not hits.is_empty() else "none"})
			var blocked := PhysicsServer3D.body_test_motion(item.get_rid(), motion, result)
			var candidate := pose
			candidate.origin += result.get_travel()
			if not blocked and result.get_travel().length() <= PICKUP_LIMIT and clear(candidate):
				return candidate
			if debug_failure:
				var body: Object = null
				if result.get_collision_count() > 0:
					body = result.get_collider()
				else:
					for part in shapes:
						var hits := space.intersect_shape(query(candidate, 3, 0.0, part), 1)
						if not hits.is_empty():
							body = hits[0].collider
							break
				attempts.append({"direction": direction, "destination": candidate.origin,
					"result": "path" if blocked else "destination" if is_instance_valid(body) else "recovery limit",
					"blocker": _pickup_blocker(body)})
	if debug_failure:
		var contacts := space.intersect_shape(initial, 8)
		var initial_state := "clearance margin" if starts_clear else "overlap"
		var blockers: Array[String] = []
		for contact in contacts:
			blockers.append(_pickup_blocker(contact.collider))
		print("PICKUP ", "WAITING FOR DEPARTURE " if starts_clear else "BLOCKED ",
			item.definition.object_id, " ", collider.shape.get_class(),
			" pose=", pose, " initial=", initial_state, " blockers=", blockers,
			" recovery_destination=", recovered.origin, " recovery=", recovery, " attempts=", attempts)
	return pose

static func _pickup_blocker(body: Object) -> String:
	if not is_instance_valid(body):
		return "none"
	var id := str(body.get_instance_id())
	if body is InteractableObject and body.definition != null:
		id = String(body.definition.object_id)
	elif body is Node:
		id = String(body.name)
	return "%s (%s #%d)" % [id, body.get_class(), body.get_instance_id()]

func slide(pose: Transform3D, displacement: Vector3, mask: int = 3) -> Transform3D:
	_contact_normal = Vector3.ZERO
	if not clear(pose, mask):
		if physically_clear(pose):
			return depart_resting_pose(pose, displacement)
		# A live support can move into the held preview between queries.
		# Relieve the actual overlap before applying further operator travel.
		var relief := moving_contact_relief(pose)
		if relief != pose:
			return relief
		return withdraw_overlap(pose, displacement)
	var parameters := PhysicsTestMotionParameters3D.new()
	parameters.margin = SWEEP_MARGIN
	parameters.max_collisions = MAX_SLIDE_STEPS
	var remaining := displacement
	var normals: Array[Vector3] = []
	var rid := item.get_rid()
	# Query the real collider with its preview layer still disabled. The mask is
	# restored synchronously before physics can step or anything can be released.
	var previous_mask := PhysicsServer3D.body_get_collision_mask(rid)
	PhysicsServer3D.body_set_collision_mask(rid, mask)
	for step in MAX_SLIDE_STEPS:
		if remaining.length_squared() <= MOTION_EPSILON * MOTION_EPSILON:
			break
		# body_test_motion covers only the touched solver. Sweep all held
		# partners too, including on tangential steps past thin barriers.
		var limit := 1.0
		var partner_normal := Vector3.ZERO
		if exclusions.size() > 1:
			for part in shapes:
				if part.get_parent() == item: continue
				var sweep := query(pose, mask, 0.0, part)
				sweep.motion = remaining
				var fractions := space.cast_motion(sweep)
				if fractions[0] >= limit: continue
				limit = fractions[0]
				sweep.motion = Vector3.ZERO
				sweep.transform = sweep.transform.translated(remaining * fractions[1])
				partner_normal = space.get_rest_info(sweep).get("normal", Vector3.ZERO)
		parameters.from = pose
		parameters.motion = remaining
		var result := PhysicsTestMotionResult3D.new()
		var hit := PhysicsServer3D.body_test_motion(rid, parameters, result)
		var safe := result.get_collision_safe_fraction() if hit else 1.0
		var fraction := maxf(0.0, safe - 0.001 / remaining.length()) if hit else 1.0
		# Keep the original displacement for clipping. A link hitting
		# first must still allow motion along the face it touched.
		var partner_first := limit < safe
		if partner_first:
			fraction = maxf(0.0, limit - 0.0002 / remaining.length())
			hit = true
			if remaining.dot(partner_normal) < -MOTION_EPSILON:
				normals.append(partner_normal)
		var candidate := pose
		candidate.origin += remaining * fraction
		if not clear(candidate, mask):
			# The sweep and overlap query can disagree near contact. Keep a
			# verified pose and still resolve the tangential remainder.
			var contact := rest_contact(candidate, mask)
			if not contact.is_empty():
				normals.append(contact.normal)
			fraction = clear_fraction(pose, remaining, fraction, mask)
			candidate.origin = pose.origin + remaining * fraction
			hit = true
		pose = candidate
		if not hit:
			break
		for index in (0 if partner_first else result.get_collision_count()):
			var normal := result.get_collision_normal(index)
			if remaining.dot(normal) < -MOTION_EPSILON:
				normals.append(normal)
		var clipped := clip_motion(remaining * (1.0 - fraction), normals)
		if fraction <= MOTION_EPSILON and clipped.is_equal_approx(remaining):
			break
		remaining = clipped
	PhysicsServer3D.body_set_collision_mask(rid, previous_mask)
	for normal in normals:
		if displacement.dot(normal) < displacement.dot(_contact_normal):
			_contact_normal = normal
	return pose

func _interior(pose: Transform3D, part: CollisionShape3D) -> Vector3:
	var center := Vector3.ZERO
	if part.shape is ConvexPolygonShape3D:
		var hull := part.shape as ConvexPolygonShape3D
		for vertex in hull.points:
			center += vertex
		center /= maxf(1, hull.points.size())
	return pose * offsets[part] * center

func moving_contact_relief(pose: Transform3D) -> Transform3D:
	var correction := Vector3.ZERO
	var moving := false
	for part in shapes:
		var params := query(pose, 1, -RELEASE_MARGIN, part)
		var contacts := space.collide_shape(params, 32)
		if contacts.is_empty(): continue
		if contacts.size() >= 64: return pose
		var hit := space.get_rest_info(params)
		if not hit.is_empty():
			var body := instance_from_id(hit.collider_id) as RigidBody3D
			if body and not body.freeze and not body.sleeping and ContactPush.point_velocity(body, hit.point).length() > 0.001:
				moving = true
		var interior := _interior(pose, part)
		for i in range(0, contacts.size(), 2):
			var separation := contacts[i+1]-contacts[i]
			if separation.dot(interior - contacts[i]) <= 0.: continue
			var depth := separation.length()
			if depth <= MOTION_EPSILON: continue
			var normal := separation/depth
			correction += normal * maxf(0., depth + .0003 - correction.dot(normal))
	if not moving or correction.is_zero_approx() or correction.length() > PICKUP_LIMIT:
		return pose
	var end := pose.translated(correction)
	# Recheck the final direction against every original contact.
	# A cast alone ignores shapes already overlapping at its start.
	if not release_clear(end):
		return pose
	return withdraw_overlap(pose, correction)

## A moving support may enter a held item between ticks. Only withdraw along
## the operator's requested direction, away from every existing intersection.
func withdraw_overlap(pose: Transform3D, displacement: Vector3) -> Transform3D:
	var direction := displacement.normalized()
	var travel := minf(displacement.length(), PICKUP_LIMIT)
	var before := penetration(pose)
	if before.x > PICKUP_LIMIT:
		return pose
	for part in shapes:
		var contacts := space.collide_shape(query(pose, 3, -RELEASE_MARGIN, part), 32)
		if contacts.size() >= 64:
			return pose
		# A tilted face can produce speculative manifold corners just
		# outside the floor. Their reversed separation points out of the
		# moving convex shape. Only penetrating corners constrain escape.
		var interior := _interior(pose, part)
		for i in range(0, contacts.size(), 2):
			var separation := contacts[i + 1] - contacts[i]
			if separation.dot(interior - contacts[i]) <= 0.0:
				continue
			var depth := separation.length()
			if depth <= MOTION_EPSILON:
				continue
			var projection := direction.dot(separation / depth)
			if projection < -MOTION_EPSILON:
				return pose
	var motion := direction * travel
	var end := pose.translated(motion)
	if sweep_fractions(pose, motion, 0.0).x < 1.0 or not clear(end, 2):
		return pose
	if release_clear(end):
		return end
	# A small operator step may improve penetration without clearing it in
	# one go. Keep every new shape owner out, including on the same compound.
	var after := penetration(end)
	if after.x > before.x + MOTION_EPSILON or after.y >= before.y - MOTION_EPSILON:
		return pose
	for part in shapes:
		var existing := {}
		for hit: Dictionary in space.intersect_shape(query(pose, 1, -RELEASE_MARGIN, part), 32):
			existing[[hit.rid, hit.shape]] = true
		for hit: Dictionary in space.intersect_shape(query(end, 1, -RELEASE_MARGIN, part), 32):
			if not existing.has([hit.rid, hit.shape]):
				return pose
	return end

func clear_fraction(pose: Transform3D, motion: Vector3, upper: float, mask: int) -> float:
	var lower := 0.0
	for step in 8:
		var fraction := (lower + upper) * 0.5
		var candidate := pose
		candidate.origin += motion * fraction
		if clear(candidate, mask):
			lower = fraction
		else:
			upper = fraction
	return lower

static func clip_motion(motion: Vector3, normals: Array[Vector3]) -> Vector3:
	var clipped := motion
	for index in normals.size():
		var normal := normals[index]
		var into := clipped.dot(normal)
		if into >= -MOTION_EPSILON:
			continue
		clipped -= normal * into
		for previous in index:
			if clipped.dot(normals[previous]) < -MOTION_EPSILON:
				var crease := normal.cross(normals[previous]).normalized()
				clipped = crease * motion.dot(crease)
				break
	# A third plane can close the crease entirely.
	for normal in normals:
		if clipped.dot(normal) < -MOTION_EPSILON:
			return Vector3.ZERO
	return clipped

func accommodate_contact(pose: Transform3D, displacement: Vector3) -> Transform3D:
	var pressure := -displacement.dot(_contact_normal)
	if pressure < 0.0002 or not clear(pose):
		return pose
	# Confirm that the contact still exists after tangential travel.
	var parameters := PhysicsTestMotionParameters3D.new()
	parameters.from = pose
	parameters.motion = -_contact_normal * CONTACT_PROBE
	parameters.margin = SWEEP_MARGIN
	parameters.max_collisions = 4
	parameters.recovery_as_collision = true
	var result := PhysicsTestMotionResult3D.new()
	var rid := item.get_rid()
	var previous_mask := PhysicsServer3D.body_get_collision_mask(rid)
	PhysicsServer3D.body_set_collision_mask(rid, 3)
	var hit := PhysicsServer3D.body_test_motion(rid, parameters, result)
	PhysicsServer3D.body_set_collision_mask(rid, previous_mask)
	if not hit:
		return pose

	var normal := result.get_collision_normal()
	pressure = -displacement.dot(normal)
	if pressure < 0.0002:
		return pose
	var pivot := Vector3.ZERO
	var contacts := 0
	for index in result.get_collision_count():
		if result.get_collision_normal(index).dot(normal) > 0.99:
			pivot += result.get_collision_point(index)
			contacts += 1
	if contacts == 0:
		return pose
	pivot /= contacts

	var reference := pose * collider.position
	var moment := (pivot - reference).cross(normal) * pressure
	var extent := scaled_radius(pose)
	var angle := minf(MAX_CONTACT_TURN, moment.length() / maxf(extent * extent, 0.0001))
	if angle < 0.0001:
		return pose

	for attempt in 5:
		var turn := Basis(moment.normalized(), angle)
		var candidate := Transform3D(turn * pose.basis, pivot + turn * (pose.origin - pivot))
		# Provide temporary room for the conservative swept envelope. Both
		# the outward step and the return toward contact use shape sweeps.
		var shift := candidate.origin - pose.origin
		var lift := (extent * angle + shift.length()) * 0.5 + maxf(0, -shift.dot(normal)) + 0.001
		var lifted := sweep_translation(pose, normal * lift)
		if lifted.origin.distance_to(pose.origin + normal * lift) < 0.00001:
			candidate.origin += normal * lift
			if rotation_clear(lifted, candidate, angle):
				var approach := minf(pressure, shift.length() + 0.002)
				var inward := -normal * (lift + approach)
				# Measure both orientations using the same sweep. The displayed
				# pose comes from body motion, which uses a different backoff.
				var baseline := sweep_translation(lifted, inward)
				var settled := sweep_translation(candidate, inward)
				var gain := (baseline.origin - settled.origin).dot(normal)
				var advance := (pose.origin - settled.origin).dot(normal)
				if (gain > MIN_CONTACT_PROGRESS and advance >= -RELEASE_MARGIN
						and advance <= pressure + MOTION_EPSILON):
					return settled
		angle *= 0.5
	return pose

func sweep_translation(pose: Transform3D, motion: Vector3) -> Transform3D:
	if motion.is_zero_approx():
		return pose
	var fraction := sweep_fractions(pose, motion, RELEASE_MARGIN).x
	if fraction < 1.0:
		fraction = maxf(0, fraction - 0.0002 / motion.length())
	var candidate := pose
	candidate.origin += motion * fraction
	if not clear(candidate):
		candidate.origin = pose.origin + motion * clear_fraction(pose, motion, fraction, 3)
	return candidate

func scaled_radius(pose: Transform3D) -> float:
	var scale := pose.basis.get_scale().abs()
	return radius * maxf(scale.x, maxf(scale.y, scale.z))

func rotation_clear(from: Transform3D, to: Transform3D, radians: float, manual_turn := false) -> bool:
	# Cover the arc and any concurrent motion of its reference point.
	var arc_margin := (scaled_radius(from) * absf(radians) + from.origin.distance_to(to.origin)) * 0.5
	var mid := from.interpolate_with(to, 0.5)
	if clear(mid, 3, arc_margin) and clear(to):
		return true
	if not manual_turn or not from.origin.is_equal_approx(to.origin) or radians > 0.04 or not release_clear(to):
		return false
	# A uniform margin extends underneath a flush flange even for a turn
	# parallel to it. Bound each box's arc along its own three axes instead.
	var spin := (to.basis.orthonormalized() * from.basis.orthonormalized().inverse()).get_rotation_quaternion()
	var axis := spin.get_axis().normalized()
	for part in shapes:
		var box := part.shape as BoxShape3D
		if box == null:
			return false
		var params := query(mid, 1, -RELEASE_MARGIN, part)
		var basis := params.transform.basis
		var extra := Vector3.ZERO
		for i in 3:
			var side := basis[i]
			extra[i] = arc_margin * axis.cross(side.normalized()).length() / side.length()
		var hull := BoxShape3D.new()
		hull.size = box.size + 2.0 * extra
		params.shape = hull
		if not _face_contacts_only(params, axis):
			return false
		params.collision_mask = 2
		params.margin = RELEASE_MARGIN
		if not space.intersect_shape(params, 1).is_empty():
			return false
	return true

## Check rotation in small increments so a clear arc can approach a socket.
func turn_path_clear(from: Transform3D, to: Transform3D) -> bool:
	var radians := from.basis.get_rotation_quaternion().angle_to(to.basis.get_rotation_quaternion())
	if radians < MOTION_EPSILON:
		return clear(to)
	var steps := maxi(1, ceili(radians / 0.035))
	var previous := from
	for index in range(1, steps + 1):
		var next := from.interpolate_with(to, float(index) / steps)
		if not rotation_clear(previous, next, radians / steps):
			return false
		previous = next
	return true

func translation_path_clear(from: Transform3D, to: Transform3D) -> bool:
	return clear(from) and sweep_translation(from, to.origin - from.origin).origin.is_equal_approx(to.origin)

## The preview carries no solver mass. Check a short look-ahead shell so a
## falling assembly can dislodge an overloaded grip before physical contact.
func incoming_overload(pose: Transform3D, spare_newtons: float) -> bool:
	for part in shapes:
		var q := query(pose, 1, 0.035, part)
		for i in 4:
			var hit := space.get_rest_info(q)
			if hit.is_empty():
				break
			var excluded := q.exclude
			excluded.append(hit.rid)
			q.exclude = excluded
			var body := instance_from_id(hit.collider_id) as RigidBody3D
			if body == null or body.freeze or body.sleeping:
				continue
			var speed := ContactPush.point_velocity(body, hit.point).dot(hit.normal)
			if speed > 0.14 and ContactPush.effective_mass(body, hit.point, hit.normal) * speed > spare_newtons * 0.045:
				return true
	return false

## One contact gets one bounded budget per physics step, irrespective of
## compound shape count. Apply at the surface so real leverage is preserved.
func push_contact(pose: Transform3D, blocked: Vector3, lift_n: float, floor_n: float, delta: float) -> Dictionary:
	for part in shapes:
		var hit := space.get_rest_info(query(pose, 1, SWEEP_MARGIN + 0.003, part))
		if hit.is_empty():
			continue
		var body := instance_from_id(hit.collider_id) as RigidBody3D
		if body == null or body.freeze or body is AuroraProbe:
			continue
		var direction: Vector3 = -hit.normal
		var into := blocked.dot(direction)
		if into <= MOTION_EPSILON:
			continue
		var speed := ContactPush.point_velocity(body, hit.point).dot(direction)
		# Fine positioning spends a fraction of the deliberate floor-push
		# budget and does not accelerate surrounding stock to walking speed.
		var desired := minf(0.18, into / maxf(delta,0.001))
		var budget := lerpf(floor_n * 0.2, lift_n, absf(direction.y))
		# The vertical component may never exceed the available lift budget.
		if absf(direction.y) > 0.001:
			budget = minf(budget, lift_n / absf(direction.y))
		var amount := minf(budget * delta, ContactPush.effective_mass(body,hit.point,direction) * maxf(0,desired-speed))
		if amount > 0:
			body.apply_impulse(direction * amount, hit.point - body.global_position)
		return {"impulse":amount, "body":String(body.name)}
	return {}

## Jolt 4.8 can report a flush intersection with no contact pair. Only
## accept if one box face proves separation within the normal contact limit.
func _face_contacts_only(params: PhysicsShapeQueryParameters3D, spin := Vector3.ZERO) -> bool:
	var hits := space.intersect_shape(params, 32)
	if hits.size() >= 32:
		return false
	for hit in hits:
		if not _face_contact(params, hit, spin):
			return false
	return true

func _face_contact(params: PhysicsShapeQueryParameters3D, hit: Dictionary, spin: Vector3) -> bool:
	var body := hit.collider as PhysicsBody3D
	var box := params.shape as BoxShape3D
	if body == null or box == null:
		return false
	var owner := body.shape_find_owner(hit.shape)
	if body.shape_owner_get_shape_count(owner) != 1:
		return false
	var other := body.shape_owner_get_shape(owner, 0) as BoxShape3D
	if other == null or PhysicsServer3D.body_get_shape(hit.rid, hit.shape) != other.get_rid():
		return false
	var a := params.transform
	# Use the same server pose as the query, even during a physics tick.
	var pose: Transform3D = PhysicsServer3D.body_get_state(hit.rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
	var b := pose * PhysicsServer3D.body_get_shape_transform(hit.rid, hit.shape)
	var delta := b.origin - a.origin
	for axis: Vector3 in [a.basis.x, a.basis.y, a.basis.z, b.basis.x, b.basis.y, b.basis.z]:
		var n := axis.normalized()
		# For a manual turn the supporting plane must stay tangent through
		# the whole arc. A normal parallel to the spin axis is invariant.
		if n.is_zero_approx() or not spin.cross(n).is_zero_approx():
			continue
		var span_a := (a.basis.transposed() * n).abs().dot(box.size) * 0.5
		var span_b := (b.basis.transposed() * n).abs().dot(other.size) * 0.5
		if absf(n.dot(delta)) >= span_a + span_b - WORLD_CONTACT_EPSILON:
			return true
	return false
