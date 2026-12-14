class_name WeldSeam
extends RefCounted
## Locate an exposed stock edge resting on a real supporting face. The aim
## radius helps acquire the joint but never increases the permitted root gap.
const AIM := 0.045
const GAP := 0.004
const OVERLAP := 0.002
const RECHECK := 0.0025
const Profile := preload("res://scripts/welding/weld_profile.gd")
# Five microns cover float conversion at Hall coordinates, including rotated
# 4 mm fits. Physical limits still apply before aim assistance.
const FIT_EPS := .000005

static func _profile(node: CollisionShape3D) -> Profile:
	if not node.has_meta(&"weld_profile"):
		node.set_meta(&"weld_profile",Profile.new(node))
	return node.get_meta(&"weld_profile")

static func _owners(body: PhysicsBody3D, at: Vector3, radius: float) -> Array[CollisionShape3D]:
	var result: Array[CollisionShape3D] = []
	if not is_instance_valid(body) or not body is InteractableObject or not body.is_inside_tree() \
			or body.is_queued_for_deletion() or body.has_meta(&"no_fasteners") or body is ObservationProbe \
			or (not body.has_meta(ScrapSupply.PROVENANCE) and not body.has_meta(&"oem_cartridge")):
		return result
	var pads: bool = body.has_meta(&"oem_cartridge") or body is VehicleModule and body.module_kind in [&"frame",&"adapter",&"battery_socket",&"cluster_socket"]
	var single := body is VehicleModule or String(body.get_meta(&"stock_recipe","")).begins_with("round_tube_")
	for id in body.get_shape_owners():
		var node := body.shape_owner_get_owner(id) as CollisionShape3D
		if node == null or node.has_meta(&"fastener_body") or (pads and not node.has_meta(&"oem_pad")):
			continue
		if not node.disabled and (node.shape is BoxShape3D or node.shape is ConvexPolygonShape3D or node.shape is CylinderShape3D):
			var bounds := _profile(node).bounds
			var p := node.to_local(at)
			if p.distance_to(p.clamp(bounds.position,bounds.end)) <= radius + GAP:
				result.append(node)
		# Other OEMs build their fixed mounting plate first. Tubes use a
		# single outer profile assembled from all twelve wall sectors.
		if single and not pads: break
	return result

## Clip a line against the support half spaces in the supporting face's
## plane. Restrict the unprojected edge separately to the root gap band.
static func _clip(profile: Profile, face: int, p: Vector3, d: Vector3, length: float) -> Vector2:
	var backing := profile.planes[face]
	var lo := 0.0
	var hi := length
	var gap := backing.distance_to(p)
	var slope := backing.normal.dot(d)
	var projected := backing.project(p)
	var along := d - backing.normal*slope
	for i in range(-1,profile.planes.size()):
		var distance := -gap - OVERLAP
		var rate := -slope
		if i == face:
			distance = gap - GAP
			rate = slope
		elif i >= 0:
			distance = profile.planes[i].distance_to(projected)
			rate = profile.planes[i].normal.dot(along)
		if absf(rate) < .000001:
			if distance > FIT_EPS: return Vector2.ZERO
		elif rate > 0:
			hi = minf(hi,-distance/rate)
		else:
			lo = maxf(lo,-distance/rate)
		if hi-lo < .00051: return Vector2.ZERO
	return Vector2(lo,hi)

## An apparent corner inside a continuous compound wall is not a stock edge.
static func _internal(edge: CollisionShape3D, point: Vector3, u: Vector3, v: Vector3) -> bool:
	var body := edge.get_parent()
	if body is VehicleModule or body.get_shape_owners().size() == 1: return false
	for other in _owners(body,edge.to_global(point),.001):
		if other == edge: continue
		var local := other.transform.affine_inverse()*edge.transform
		var bounds := _profile(other).bounds
		var across := (u-v)*.00015
		if bounds.has_point(local*(point+across)) or bounds.has_point(local*(point-across)):
			return true
	return false

static func _edges(edge: CollisionShape3D, support: CollisionShape3D, at: Vector3,
		radius: float, candidates: Array[Dictionary]) -> void:
	var source := _profile(edge)
	var target := _profile(support)
	var pose := support.global_transform.affine_inverse()*edge.global_transform
	var aim := support.to_local(at)
	for face in target.supports:
		var plane := target.planes[face]
		if absf(plane.distance_to(aim)) > radius+GAP: continue
		var local_normal := pose.basis.transposed()*plane.normal
		var lines := source.edges
		if source.round_radius > 0:
			var generator := source.generator(local_normal)
			if generator.is_empty(): continue
			lines = [generator]
		else:
			var penetrates := false
			for vertex in source.vertices:
				if plane.distance_to(pose*vertex) < -OVERLAP-FIT_EPS:
					penetrates = true
					break
			if penetrates: continue
		for axis in lines.size():
			var line := lines[axis]
			var p: Vector3 = pose*line[0]
			var finish: Vector3 = pose*line[1]
			var d := p.direction_to(finish)
			if absf(plane.normal.dot(d)) > .035: continue
			if minf(plane.distance_to(p),plane.distance_to(finish)) < -OVERLAP-FIT_EPS: continue
			if Geometry3D.get_closest_point_to_segment(aim,p,finish).distance_to(aim)>radius+GAP: continue
			var span := _clip(target,face,p,d,p.distance_to(finish))
			if span.y <= span.x: continue
			var first := p+d*span.x
			var last := p+d*span.y
			var start := first.lerp(plane.project(first),.5)
			var end := last.lerp(plane.project(last),.5)
			var near := Geometry3D.get_closest_point_to_segment(aim,start,end)
			if near.distance_to(aim)>radius: continue
			var round_line := source.round_radius > 0
			if not round_line and _internal(edge,pose.affine_inverse()*(p+d*clampf(d.dot(near-p),span.x,span.y)),line[2],line[3]):
				continue
			var backing := support.global_basis*plane.normal
			var flank: Vector3 = line[2] if line[2].dot(local_normal) > line[3].dot(local_normal) else line[3]
			for side in (2 if round_line else 1):
				var outward := pose.basis*flank
				var flush := false
				for limit in target.planes:
					if limit.distance_to(plane.project(near)+outward*.002) > .001:
						flush = true
						break
				var normal := edge.global_basis*flank
				if not flush: normal = (normal+backing).normalized()
				candidates.append({"ok":true,"a":edge.get_parent(),"b":support.get_parent(),
					"point":support.to_global(near),"normal":normal,"tangent":support.global_basis*start.direction_to(end),
					"edge":edge,"support":support,"face":face,"axis":axis,"backing":backing,
					"start":support.to_global(start),"end":support.to_global(end)})
				flank = -flank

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
	_collect(_owners(a, point, RECHECK), _owners(b, point, RECHECK), point, RECHECK, candidates)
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
		for first in _owners(a, origin, INF):
			for second in _owners(b, origin, INF):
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
		if edge not in _owners(part.a,point,RECHECK) or support not in _owners(part.b,point,RECHECK):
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
			var boxes := _owners(body, aim, AIM)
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
