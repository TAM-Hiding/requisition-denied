class_name WeldSeam
extends RefCounted
## Locate an exposed stock edge resting on a real supporting face. The aim
## radius helps acquire the joint but never increases the permitted root gap.
const AIM := 0.024
const GAP := 0.004
const OVERLAP := 0.002
const RECHECK := 0.0025

static func _boxes(body: PhysicsBody3D, at: Vector3, radius: float) -> Array[CollisionShape3D]:
	var result: Array[CollisionShape3D] = []
	if not is_instance_valid(body) or not body is InteractableObject or not body.is_inside_tree() \
			or body.is_queued_for_deletion() or body.has_meta(&"no_fasteners") or body is ObservationProbe \
			or not body.has_meta(ScrapSupply.PROVENANCE):
		return result
	# Iterate only collision owners. A long seam may have thousands of
	# visual children and every span must revalidate on a checkpoint.
	for id in body.get_shape_owners():
		var node := body.shape_owner_get_owner(id) as CollisionShape3D
		# Compound copies on the solver root belong to other articles.
		if node == null or node.has_meta(&"fastener_body"):
			continue
		var box := node.shape as BoxShape3D
		if box and not node.disabled:
			var p: Vector3 = node.to_local(at)
			var half := box.size * 0.5
			if p.distance_to(p.clamp(-half, half)) <= radius + GAP:
				result.append(node)
		# VehicleModule builds the fixed mounting plate first. Never accept
		# wheel rotors, fork arms, battery cans, eye rings or the seat itself.
		if body is VehicleModule:
			break
	return result

static func _edges(edge: CollisionShape3D, support: CollisionShape3D, at: Vector3,
		radius: float, candidates: Array[Dictionary]) -> void:
	var half: Vector3 = edge.shape.size * 0.5
	var span: Vector3 = support.shape.size * 0.5
	var target := edge.to_local(at)
	var pose := support.global_transform.affine_inverse() * edge.global_transform
	# Preserve threshold fits across local/world conversion on later checks.
	var epsilon := 0.00005 if radius == RECHECK else 0.0
	for axis in 3:
		var j := (axis + 1) % 3
		var k := (axis + 2) % 3
		for u: float in [-1, 1]:
			for v: float in [-1, 1]:
				var local := target.clamp(-half, half)
				local[j] = u * half[j]
				local[k] = v * half[k]
				if target.distance_to(local) > radius + GAP:
					continue
				var p := pose * local
				# The line must follow a supporting plane, not simply end
				# at the side of another article or pass through it.
				for face in 3:
					if absf(pose.basis[axis][face]) > 0.035:
						continue
					var side := signf(p[face])
					var gap := absf(p[face]) - span[face]
					if gap > GAP + epsilon or gap < -OVERLAP - epsilon:
						continue
					var protrusion := pose.origin[face] * side - span[face] - pose.basis.transposed()[face].abs().dot(half)
					if protrusion < -OVERLAP - epsilon:
						continue
					var contact := p
					contact[face] = side * span[face]
					if contact.distance_to(contact.clamp(-span, span)) > 0.0005 + epsilon:
						continue
					var point := support.to_global((contact + p) * 0.5)
					if point.distance_to(at) > radius:
						continue
					var backing := support.global_basis[face] * side
					var flank := edge.global_basis[j] * u
					if flank.dot(backing) < -0.707:
						flank = edge.global_basis[k] * v
					# At a flush butt joint the backing face ends here too.
					var outward := support.global_basis.inverse() * flank
					var flush := (contact + outward * 0.002).abs() - span
					var normal := flank if flush[flush.max_axis_index()] > 0.001 else (flank + backing).normalized()
					candidates.append({"ok":true, "a":edge.get_parent(), "b":support.get_parent(),
						"point":point, "normal":normal, "tangent":edge.global_basis[axis]})

static func _collect(a: Array[CollisionShape3D], b: Array[CollisionShape3D], at: Vector3,
		radius: float, candidates: Array[Dictionary]) -> void:
	for first in a:
		for second in b:
			_edges(first, second, at, radius, candidates)
			_edges(second, first, at, radius, candidates)

static func valid_pair(a: PhysicsBody3D, b: PhysicsBody3D, point: Vector3) -> bool:
	if a == b or not point.is_finite():
		return false
	var candidates: Array[Dictionary] = []
	_collect(_boxes(a, point, RECHECK), _boxes(b, point, RECHECK), point, RECHECK, candidates)
	return not candidates.is_empty()

static func find(world: Node, origin: Vector3, aim: Vector3, exclude: Array[RID] = []) -> Dictionary:
	if not origin.is_finite() or not aim.is_finite() or origin.is_equal_approx(aim):
		return {"ok":false, "error":"Aim at a fitted joint"}
	var system: FasteningSystem = world.fastening
	var space := system.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = AIM + GAP
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, aim)
	query.collision_mask = 1
	query.exclude = exclude
	var nearby := {}
	for hit in space.intersect_shape(query, 48):
		var body := FasteningSystem.logical_body(hit.collider, hit.shape)
		if body != null and not nearby.has(body) and system.compatible(body):
			var boxes := _boxes(body, aim, AIM)
			if not boxes.is_empty():
				nearby[body] = boxes
	var candidates: Array[Dictionary] = []
	var parts := nearby.keys()
	for i in parts.size():
		for j in range(i + 1, parts.size()):
			_collect(nearby[parts[i]], nearby[parts[j]], aim, AIM, candidates)
	if candidates.is_empty():
		return {"ok":false, "error":"Aim at touching steel edges or a mounting flange · 4 mm maximum gap"}
	var best := {}
	var distance := INF
	for seam in candidates:
		var point: Vector3 = seam.point
		var miss := aim.distance_squared_to(point)
		if miss >= distance or seam.normal.dot(origin - point) <= 0.0:
			continue
		# Confirm visibility again after snapping. Use actual shapes, including
		# the rest of the same assembly, so even a cover on this frame blocks it.
		var hit := system.cast(origin, point, exclude, true, 1 | PrecisionPlacement.WORKPIECE_LAYER)
		if not hit.is_empty():
			var blocker := FasteningSystem.logical_body(hit.collider, hit.shape)
			if blocker not in [seam.a, seam.b] or hit.position.distance_to(point) > GAP:
				continue
		best = seam
		distance = miss
	return best if not best.is_empty() else {"ok":false, "error":"Seam obstructed · expose the joint"}
