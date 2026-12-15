class_name PlacementAlignment
extends RefCounted
## Optional local-frame corrections for the normal swept placement solver.
enum Mode { FREE, SQUARE, FACE }
const FACE_GAP := 0.0005
const TURN_GAP := 0.0025
const MAX_FACE_APPROACH := 0.55
const RELEASE_BAND_DEG := 2.0
var mode := Mode.FREE
var bypass := false
var feedback := ""
var target: PhysicsBody3D
var target_normal := Vector3.UP
var target_point := Vector3.ZERO
var target_heading := Vector3.RIGHT
# Deliberate tangential travel is sampled separately from the pose solver.
# Closing a geometric gap or tracking a moving deck is not a push command.
var face_input_travel := Vector3.ZERO
var _last_view := Transform3D.IDENTITY
var _last_face_point := Vector3.ZERO
var mate_point := Vector3.ZERO
var mate_normal := Vector3.DOWN
var mate_heading := Vector3.RIGHT
var twist := 0.0
var _wanted := Basis.IDENTITY
var _goal := Vector3.ZERO
var _capture_key := ""
var _square_body: PhysicsBody3D
var _square_normal := Vector3.ZERO
var _angle := StructuralAngleAlignment.new()
var _correct := false
var relief_used := 0.0

func reset() -> void:
	relief_used = 0.
	mode = Mode.FREE
	bypass = false
	target = null
	feedback = ""
	_square_body = null
	_square_normal = Vector3.ZERO
	_capture_key = ""
	_correct = false

func surface(p: PrecisionPlacement, item: InteractableObject) -> Dictionary:
	var eye := p.actor.camera
	var view := p.actor.get_viewport().get_camera_3d()
	if view == null: view = eye
	var excluded: Array[RID] = [p.actor.get_rid(),item.get_rid()]
	if p._clearance != null:
		for rid in p._clearance.exclusions:
			if not excluded.has(rid): excluded.append(rid)
	var query := PhysicsRayQueryParameters3D.create(view.global_position,view.global_position - view.global_basis.z * (p.maximum_distance + view.global_position.distance_to(eye.global_position)),17,excluded)
	var space := item.get_world_3d().direct_space_state
	var hit := space.intersect_ray(query)
	if hit.is_empty() or not hit.collider is PhysicsBody3D or hit.normal.length_squared() < 0.95: return {}
	if eye.global_position.distance_to(hit.position) > p.maximum_distance: return {}
	if view != eye:
		query.from = eye.global_position
		query.to = hit.position + eye.global_position.direction_to(hit.position) * 0.008
		var visible := space.intersect_ray(query)
		if visible.is_empty() or visible.rid != hit.rid or visible.position.distance_to(hit.position) > 0.018: return {}
	var body: PhysicsBody3D = hit.collider
	var collider := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
	hit.body = FasteningSystem.logical_body(body,hit.shape)
	hit.frame = collider.global_basis.orthonormalized() if collider != null else body.global_basis.orthonormalized()
	return hit

func mount_face(item: InteractableObject, normal: Vector3) -> Dictionary:
	var primary := item.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if primary == null: return {}
	var recipe := String(item.get_meta("stock_recipe",""))
	if recipe.begins_with("triangular_gusset_") and primary.shape is ConvexPolygonShape3D:
		# The AABB center sits on the hypotenuse. Use the centroid of the
		# actual triangular end face so the selected point has backing.
		var side := -1. if primary.global_basis.y.dot(normal) >= 0 else 1.
		var sum := Vector3.ZERO
		var count := 0
		for vertex in primary.shape.points:
			if vertex.y * side > 0:
				sum += vertex
				count += 1
		if count != 3: return {}
		return {"normal":primary.basis.y * side,"point":primary.transform * (sum / count),"heading":primary.basis.x}
	if recipe.begins_with("angle_iron_") or recipe.begins_with("square_tube_"):
		# Only broad exterior flange faces. Inside walls cannot support a
		# plate across the hollow core or the empty quadrant of the angle.
		var best := {}
		var score := -INF
		for part in item.get_children():
			if not part is CollisionShape3D or part.has_meta(&"fastener_body") or not part.shape is BoxShape3D: continue
			var size: Vector3 = part.shape.size
			var thin := size.min_axis_index()
			var axis: Vector3 = part.basis[thin]
			var outward := axis * signf(part.position.dot(axis))
			var alignment := -(item.global_basis * outward).dot(normal)
			if alignment > score:
				score = alignment
				best = {"normal":outward,"point":part.position + outward * size[thin]*.5,"heading":part.basis.x}
		return best
	if not primary.shape is BoxShape3D: return {}
	var box := primary.shape as BoxShape3D
	var axis := 1
	var side := -1.0
	if item is VehicleModule:
		if item.module_kind in [&"wheel",&"caster"]: side = 1.0
	else:
		if not ("plate" in recipe or "flat" in recipe or "rectangular_gusset" in recipe): return {}
		axis = box.size.min_axis_index()
		side = -1.0 if (item.global_basis * primary.basis[axis]).dot(normal) >= 0.0 else 1.0
	var outward := primary.basis[axis].normalized() * side
	return {"normal":outward,"point":primary.position + primary.basis[axis] * (side * box.size[axis] * 0.5),
		"heading":primary.basis[(axis+2)%3].normalized()}

func select_face(p: PrecisionPlacement, item: InteractableObject) -> String:
	if mode == Mode.FACE:
		reset()
		return "Face released."
	var hit := surface(p,item)
	if hit.is_empty(): return "Aim at a visible mounting surface within reach."
	var face := mount_face(item,hit.normal)
	if face.is_empty(): return "Choose a mounting flange, plate, gusset, angle, square tube or flat bar."
	var delta: Vector3 = item.to_global(face.point) - hit.position
	if delta.length() > MAX_FACE_APPROACH or (item.global_position-hit.position).dot(hit.normal) < -0.002:
		return "Bring the workpiece near the visible side of the target."
	target = hit.body
	target_normal = (target.global_basis.transposed()*Vector3(hit.normal)).normalized()
	target_point = target.to_local(hit.position)
	_last_face_point = target_point
	var view := p.actor.get_viewport().get_camera_3d()
	_last_view = view.global_transform if view != null else p.actor.camera.global_transform
	mate_point = face.point
	mate_normal = face.normal
	mate_heading = face.heading
	var turned := face_basis(item.global_basis.orthonormalized(), -Vector3(hit.normal))
	var heading := (turned * mate_heading).slide(hit.normal).normalized()
	target_heading = (target.global_basis.inverse() * heading).normalized()
	twist = 0.0
	mode = Mode.FACE
	feedback = "FACE SELECTED"
	return ""

func face_basis(current: Basis, desired: Vector3) -> Basis:
	var outward := (current * mate_normal).normalized()
	if outward.dot(desired) < -0.99999:
		return Basis((current * mate_heading).normalized(),PI) * current
	return Basis(Quaternion(outward,desired)) * current

static func nearest_axis(direction: Vector3, reference: Basis) -> Vector3:
	var nearest := reference.x
	for axis in [reference.y,reference.z]:
		if absf(direction.dot(axis)) > absf(direction.dot(nearest)): nearest = axis
	return nearest if nearest.dot(direction) >= 0.0 else -nearest

func square_orientation(current: Basis, reference: Basis, normal: Vector3, degrees: float, local: bool) -> Dictionary:
	var x := nearest_axis(current.x,reference)
	var y := nearest_axis(current.y,reference)
	var nearest := Basis.IDENTITY
	var best := INF
	# Within the narrow capture band each held axis has exactly one nearest
	# signed reference axis. Ambiguous diagonals cannot be a square capture.
	if absf(x.dot(y)) < 0.01:
		nearest = Basis(x,y,x.cross(y))
		best = current.get_rotation_quaternion().angle_to(nearest.get_rotation_quaternion())
	var label := "SQUARE" if local else "LEVEL"
	var key := "local_square" if local else "world_square"
	var full_limit := degrees + (RELEASE_BAND_DEG if _capture_key == key else 0.0)
	if rad_to_deg(best) <= full_limit:
		return {"basis":nearest,"label":label,"key":key,"angle":best}
	# A single flat face can be parallel at any deliberate twist angle.
	var best_axis := current.x
	for i in 3:
		if absf(current[i].dot(normal)) > absf(best_axis.dot(normal)): best_axis = current[i]
	if best_axis.dot(normal) < 0: best_axis = -best_axis
	var tilt := best_axis.angle_to(normal)
	label = "PARALLEL" if local else "LEVEL"
	key = "local_plane" if local else "world_plane"
	if rad_to_deg(tilt) <= degrees + (RELEASE_BAND_DEG if _capture_key == key else 0.0):
		return {"basis":Basis(Quaternion(best_axis,normal))*current,"label":label,"key":key,"angle":tilt}
	return {}

func motion_goal(p: PrecisionPlacement,item: InteractableObject,pose: Transform3D,free_goal: Vector3) -> Vector3:
	_correct = false
	face_input_travel = Vector3.ZERO
	if mode == Mode.FREE or bypass or p.actor.tool_aiming or not p.mechanical_settings.values.alignment.enabled:
		feedback = "FREE" if bypass and mode != Mode.FREE else ""
		return free_goal
	var hit := surface(p,item)
	var current := pose.basis.orthonormalized()
	if mode == Mode.SQUARE:
		var local := not hit.is_empty() and pose.origin.distance_to(hit.position) < p._clearance.radius + 0.24
		var reference: Basis = hit.frame if local else Basis.IDENTITY
		var normal: Vector3 = hit.normal if local else Vector3.UP
		var body: PhysicsBody3D = hit.body if local else null
		if body != _square_body or normal.dot(_square_normal) < 0.98:
			_capture_key = ""
		_square_body = body
		_square_normal = normal
		var band := float(p.mechanical_settings.values.alignment.capture_degrees)
		var choice := _angle.candidate(current,hit,band,_capture_key) if local and _angle.recognize(item) else square_orientation(current,reference,normal,band,local)
		if choice.is_empty():
			_capture_key = ""
			feedback = "SQUARING · FREE"
		else:
			_capture_key = choice.key
			feedback = "%s  %.1f°" % [choice.label,rad_to_deg(choice.angle)]
			_wanted = choice.basis
			_correct = not p.rotating and p._pending_turns.is_empty()
		return free_goal
	if not is_instance_valid(target) or hit.is_empty() or hit.body != target:
		reset()
		p.report_grab("Face released · target out of sight or reach.")
		return free_goal
	var normal := (target.global_basis.inverse().transposed()*target_normal).normalized()
	var surface_point: Vector3 = hit.position
	if normal.dot(hit.normal) < 0.98 or absf((surface_point-target.to_global(target_point)).dot(normal)) > 0.012 or (pose.origin-surface_point).dot(normal) < -0.002:
		reset()
		p.report_grab("Face released · target face changed.")
		return free_goal
	var view := p.actor.get_viewport().get_camera_3d()
	var point_local := target.to_local(surface_point)
	if view != null:
		if not view.global_transform.is_equal_approx(_last_view):
			face_input_travel = (target.global_basis * (point_local - _last_face_point)).slide(normal)
		_last_view = view.global_transform
	_last_face_point = point_local
	var turned := face_basis(current,-normal)
	var wanted_heading := (target.global_basis * target_heading).slide(normal).normalized().rotated(normal,twist)
	var heading := (turned * mate_heading).slide(normal).normalized()
	_wanted = Basis(normal,heading.signed_angle_to(wanted_heading,normal)) * turned
	_correct = true
	var error := current.get_rotation_quaternion().angle_to(_wanted.get_rotation_quaternion())
	var clearance := TURN_GAP if p.rotating else FACE_GAP
	_goal = surface_point + normal * clearance - (_wanted * Basis.from_scale(pose.basis.get_scale())) * mate_point
	var gap := (pose * mate_point - surface_point).dot(normal)
	feedback = ("FACE ALIGNED" if error < deg_to_rad(0.5) and absf(gap-FACE_GAP)<0.003 and pose.origin.distance_to(_goal)<0.012 else "MATING FACE") + "  %.1f°  %.1f mm" % [rad_to_deg(error),gap*1000]
	# Turn where the part is already clear, then approach the chosen face.
	if p.rotating and gap < clearance and error >= deg_to_rad(1.0):
		return pose.origin + normal * (clearance-gap)
	return _goal if error < deg_to_rad(1.0) else pose.origin

func apply(p: PrecisionPlacement,pose: Transform3D,response: float,delta: float) -> Transform3D:
	if not _correct: return pose
	var current := pose.basis.orthonormalized().get_rotation_quaternion()
	var desired := _wanted.get_rotation_quaternion()
	var error := current.angle_to(desired)
	if error > 0.0001:
		var step := minf(error,minf(0.034,delta*2.4*response*float(p.mechanical_settings.values.alignment.strength)))
		var rotated := pose
		var safe := false
		# Close-fitting compound wheels include cylinders. A shorter swept arc
		# can pass the real clearance even when the full-step envelope cannot.
		for attempt in 5:
			rotated.basis = Basis(current.slerp(desired,step/error)) * Basis.from_scale(pose.basis.get_scale())
			if p._clearance.rotation_clear(pose,rotated,step,true):
				safe = true
				break
			step *= 0.5
		if not safe and mode == Mode.FACE:
			var lifted := _relieved_turn(p,pose,rotated,step*2.)
			if lifted != pose:
				return lifted
		if not safe:
			feedback = "ALIGNMENT BLOCKED"
			return pose
		pose = rotated
	if mode == Mode.FACE and error < 0.012:
		var final_motion := _goal - pose.origin
		if final_motion.length() < 0.025 and final_motion.length() > 0.00005:
			final_motion *= 1.0 - exp(-p.follow_speed * response * delta)
			var portion := p._clearance.sweep_fractions(pose,final_motion,0.00015).x
			var next := pose
			next.origin += final_motion * portion
			if p._clearance.release_clear(next): pose = next
	return pose

# A live drag only gets a target. The physics controller applies bounded
# forces and torques, never the swept preview's pose writes.
func supported_goal(p: PrecisionPlacement, item: InteractableObject, pose: Transform3D, free_goal: Vector3) -> Transform3D:
	var goal := pose
	goal.origin = motion_goal(p,item,pose,free_goal)
	if _correct:
		goal.basis = _wanted * Basis.from_scale(pose.basis.get_scale())
	return goal

func manual_turn(p: PrecisionPlacement, pose: Transform3D, turn: Quaternion) -> Transform3D:
	var candidate := pose
	var orientation := Basis(turn) * pose.basis.orthonormalized()
	candidate.basis = orientation.orthonormalized() * Basis.from_scale(pose.basis.get_scale())
	var step := turn.get_angle()
	if p._clearance.rotation_clear(pose,candidate,step,true):
		return candidate
	return _relieved_turn(p,pose,candidate,step)

# Retreat only from real contact, with the original orientation first.
# Both the retreat and the subsequent arc must independently fit.
func _relieved_turn(p: PrecisionPlacement, pose: Transform3D, candidate: Transform3D, step: float) -> Transform3D:
	var c := p._clearance
	var available := .018 - relief_used
	if not p.is_grabbing() or available < .0001 or not c.release_clear(pose):
		return pose
	var hit := c.rest_contact(candidate,1)
	if hit.is_empty(): hit = c.rest_contact(pose,1)
	if hit.is_empty(): return pose
	var shift: Vector3 = hit.normal * minf(available, c.scaled_radius(pose)*step + .0015)
	var start := pose.translated(shift)
	if c.sweep_fractions(pose,shift,0.).x < 1. or not c.release_clear(start):
		return pose
	var end := candidate.translated(shift)
	if not c.rotation_clear(start,end,step,true): return pose
	relief_used += shift.length()
	return end
