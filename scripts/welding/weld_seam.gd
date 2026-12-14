class_name WeldSeam
extends RefCounted
## Locate an exposed stock edge resting on a real supporting face. The aim
## radius helps acquire the joint but never increases the permitted root gap.
const AIM := 0.045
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
		if body is VehicleModule and body.module_kind in [&"frame",&"adapter",&"battery_socket",&"cluster_socket"] and not node.has_meta(&"oem_pad"):
			continue
		var box := node.shape as BoxShape3D
		if box and not node.disabled:
			var p: Vector3 = node.to_local(at)
			var half := box.size * 0.5
			if p.distance_to(p.clamp(-half, half)) <= radius + GAP:
				result.append(node)
		# VehicleModule builds the fixed mounting plate first. Never accept
		# wheel rotors, fork arms, battery cans, eye rings or the seat itself.
		if body is VehicleModule and not node.has_meta(&"oem_pad"):
			break
	return result

## Intersect the physical edge with the support rectangle and the allowable
## normal gap. Coordinates here are metres along the original box edge.
static func _clip(p: Vector3, direction: Vector3, span: Vector3, face: int,
		side: float, extent: float) -> Vector2:
	var interval := Vector2(-extent, extent)
	for i in 3:
		var lo := -span[i]
		var hi := span[i]
		if i == face:
			lo = span[i] - OVERLAP if side > 0 else -span[i] - GAP
			hi = span[i] + GAP if side > 0 else -span[i] + OVERLAP
		if absf(direction[i]) < 0.000001:
			# A tiny allowance on in-plane coordinates for coincident edges.
			var epsilon := 0.0 if i == face else 0.00001
			if p[i] < lo - epsilon or p[i] > hi + epsilon:
				return Vector2.ZERO
			continue
		var t0 := (lo - p[i]) / direction[i]
		var t1 := (hi - p[i]) / direction[i]
		interval.x = maxf(interval.x, minf(t0, t1))
		interval.y = minf(interval.y, maxf(t0, t1))
	return interval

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
				var near := pose * local
				# The line must follow a supporting plane, not simply end
				# at the side of another article or pass through it.
				for face in 3:
					if absf(pose.basis[axis][face]) > 0.035:
						continue
					var side := signf(near[face])
					var p := near
					var start := Vector3.ZERO
					var finish := Vector3.ZERO
					if radius != RECHECK:
						var delta := pose.basis[axis]
						var base := near - delta * local[axis]
						var extent := _clip(base,delta,span,face,side,half[axis])
						if extent.y - extent.x < .00051:
							continue
						var first := base + delta * extent.x
						var last := base + delta * extent.y
						first[face] = (first[face] + side * span[face]) * .5
						last[face] = (last[face] + side * span[face]) * .5
						start = support.to_global(first)
						finish = support.to_global(last)
						p = base + delta * clampf(local[axis],extent.x,extent.y)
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
						"point":point, "normal":normal, "tangent":start.direction_to(finish),
						"edge":edge, "support":support, "face":face, "axis":axis, "backing":backing,
						"start":start, "end":finish})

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

## The tube catalog splits a continuous side into two flange tips and a
## web. Follow only touching collinear sections on the same supporting plane.
## Each section keeps its own collision owners and local material frames.
static func _span(seam: Dictionary) -> Dictionary:
	var a: PhysicsBody3D = seam.a
	var b: PhysicsBody3D = seam.b
	var origin: Vector3 = seam.start
	var direction: Vector3 = seam.tangent
	var lo := 0.0
	var hi := origin.distance_to(seam.end)
	var sections: Array[Dictionary] = [seam.duplicate()]
	if a.get_shape_owners().size() > 1 or b.get_shape_owners().size() > 1:
		var candidates: Array[Dictionary] = []
		for first in _boxes(a, origin, INF):
			for second in _boxes(b, origin, INF):
				if first != seam.edge or second != seam.support:
					_edges(first, second, origin, INF, candidates)
		var changed := true
		while changed:
			changed = false
			for part in candidates:
				if part.normal.dot(seam.normal) < .9999 or part.backing.dot(seam.backing) < .9999:
					continue
				var u: Vector3 = part.start - origin
				var v: Vector3 = part.end - origin
				if u.cross(direction).length() > .00002 or v.cross(direction).length() > .00002:
					continue
				var left := minf(u.dot(direction),v.dot(direction))
				var right := maxf(u.dot(direction),v.dot(direction))
				if left > hi + .00002 or right < lo - .00002 or (left >= lo and right <= hi):
					continue
				sections.append(part)
				lo = minf(lo,left)
				hi = maxf(hi,right)
				changed = true
	for part in sections:
		part.edge_start = part.edge.to_local(part.start)
		part.edge_end = part.edge.to_local(part.end)
		part.face_start = part.support.to_local(part.start)
		part.face_end = part.support.to_local(part.end)
	seam.start = origin + direction * lo
	seam.end = origin + direction * hi
	seam.sections = sections
	return seam

## Validate a retained point on the acquired edge, never a new candidate
## from the same two bodies. Rigid motion leaves both local segments intact.
static func valid_span(seam: Dictionary, point: Vector3) -> bool:
	if not point.is_finite() or not seam.has("sections"):
		return false
	for part: Dictionary in seam.sections:
		if not is_instance_valid(part.edge) or not is_instance_valid(part.support):
			continue
		var edge: CollisionShape3D = part.edge
		var support: CollisionShape3D = part.support
		var p := edge.to_local(point)
		var q := support.to_local(point)
		if p.distance_to(Geometry3D.get_closest_point_to_segment(p,part.edge_start,part.edge_end)) > .00005:
			continue
		if q.distance_to(Geometry3D.get_closest_point_to_segment(q,part.face_start,part.face_end)) > .00005:
			continue
		if edge not in _boxes(part.a,point,RECHECK) or support not in _boxes(part.b,point,RECHECK):
			continue
		var candidates: Array[Dictionary] = []
		_edges(edge,support,point,RECHECK,candidates)
		for candidate in candidates:
			if candidate.axis == part.axis and candidate.face == part.face and candidate.point.distance_to(point) <= .00005:
				return true
	return false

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
	return _span(best) if not best.is_empty() else {"ok":false, "error":"Seam obstructed · expose the joint"}
