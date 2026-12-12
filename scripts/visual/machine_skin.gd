class_name MachineSkin
extends RefCounted
## Static, flat-shaded castings and turned parts. One indexed surface per finish.
## Coordinates belong to the host machine. No collision or gameplay identities.

var _surfaces := {}
var mirror_depth := false
var metres_per_unit := Vector3.ONE
static var _cache := {}

func _surface(key: StringName) -> SurfaceTool:
	if not _surfaces.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(FacilityPalette.get_surface(key))
		_surfaces[key] = tool
	return _surfaces[key]

func _face(key: StringName, points: PackedVector3Array, outward: Vector3) -> void:
	var tool := _surface(key)
	var normal := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
	var reverse := normal.dot(outward) > 0
	if not reverse:
		normal = -normal
	if mirror_depth:
		reverse = not reverse
		normal.z = -normal.z
	# A local, face-aligned UV frame moves with a hinged panel or carried
	# case. Emit its tangent basis explicitly for the shared finish normal maps.
	var uv_x := Vector3.BACK if absf(normal.x) > 0.85 else Vector3.RIGHT
	uv_x = uv_x.slide(normal).normalized()
	var uv_y := normal.cross(uv_x)
	var tile_size := FacilityPalette.tile_metres(key)
	var tangent := Plane(uv_x, 1.0)
	for i in range(1, points.size() - 1):
		for j: int in [0, i + 1 if reverse else i, i if reverse else i + 1]:
			tool.set_normal(normal)
			var vertex := points[j]
			if mirror_depth:
				vertex.z = -vertex.z
			tool.set_tangent(tangent)
			var metres := vertex * metres_per_unit
			tool.set_uv(Vector2(metres.dot(uv_x), metres.dot(uv_y)) / tile_size)
			tool.add_vertex(vertex)

## A clipped casting with a small bright arris along both rims.
func casting(at: Vector3, size: Vector3, key: StringName, corner := 0.02, pose := Basis.IDENTITY) -> void:
	var half := size * 0.5
	var cut := minf(corner, 0.60 * minf(half.x, half.z))
	var edge := minf(cut * 0.32, half.y * 0.30)
	var outer := PackedVector2Array([Vector2(-half.x + cut, -half.z), Vector2(half.x - cut, -half.z),
		Vector2(half.x, -half.z + cut), Vector2(half.x, half.z - cut), Vector2(half.x - cut, half.z),
		Vector2(-half.x + cut, half.z), Vector2(-half.x, half.z - cut), Vector2(-half.x, -half.z + cut)])
	var rings := []
	for k in 4:
		var inset := edge if k == 0 or k == 3 else 0.0
		var y: float = [-half.y, -half.y + edge, half.y - edge, half.y][k]
		var ring := PackedVector3Array()
		for p in outer:
			ring.append(at + pose * Vector3(p.x * (1.0 - inset / half.x), y, p.y * (1.0 - inset / half.z)))
		rings.append(ring)
	_face(key, rings[0], -pose.y)
	_face(key, rings[3], pose.y)
	for k in 3:
		for i in outer.size():
			var j := (i + 1) % outer.size()
			var points := PackedVector3Array([rings[k][i], rings[k][j], rings[k+1][j], rings[k+1][i]])
			_face(key, points, (points[0] + points[2]) * 0.5 - at)

func tube(a: Vector3, b: Vector3, radius: float, key: StringName, segments := 16, inner := 0.0) -> void:
	var axis := (b - a).normalized()
	var right := axis.cross(Vector3.UP if absf(axis.y) < 0.95 else Vector3.RIGHT).normalized()
	var front := axis.cross(right)
	var rim_a := PackedVector3Array()
	var rim_b := PackedVector3Array()
	for i in segments:
		var theta := i * TAU / segments
		var radial := right * cos(theta) + front * sin(theta)
		rim_a.append(a + radial * radius)
		rim_b.append(b + radial * radius)
	if inner <= 0.0:
		_face(key, rim_a, -axis)
		_face(key, rim_b, axis)
	for i in segments:
		var j := (i + 1) % segments
		var radial := (rim_a[i] + rim_a[j]) * 0.5 - a
		_face(key, PackedVector3Array([rim_a[i], rim_b[i], rim_b[j], rim_a[j]]), radial)
		if inner > 0.0:
			var ai := a.lerp(rim_a[i], inner/radius)
			var aj := a.lerp(rim_a[j], inner/radius)
			var bi := b.lerp(rim_b[i], inner/radius)
			var bj := b.lerp(rim_b[j], inner/radius)
			_face(key, PackedVector3Array([ai, bi, bj, aj]), -radial)
			_face(key, PackedVector3Array([ai, aj, rim_a[j], rim_a[i]]), -axis)
			_face(key, PackedVector3Array([bi, bj, rim_b[j], rim_b[i]]), axis)

## Straight press brake folds, fins, and straps do not need beveled edges.
func block(at: Vector3, size: Vector3, key: StringName, pose := Basis.IDENTITY) -> void:
	var h := size * 0.5
	for axis in 3:
		var next := (axis+1) % 3
		var last := (axis+2) % 3
		for sign_value in [-1.0, 1.0]:
			var points := PackedVector3Array()
			for offset: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var v := Vector3.ZERO
				v[axis] = h[axis]*sign_value
				v[next] = h[next]*offset.x
				v[last] = h[last]*offset.y
				points.append(at+pose*v)
			_face(key, points, (points[0]+points[2])*0.5-at)

func fit(parent: Node3D, title: String, cache_key := "") -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	if not cache_key.is_empty() and _cache.has(cache_key):
		part.mesh = _cache[cache_key]
	else:
		var mesh := ArrayMesh.new()
		for key in _surfaces:
			var tool: SurfaceTool = _surfaces[key]
			tool.index()
			tool.commit(mesh)
		part.mesh = mesh
		if not cache_key.is_empty():
			_cache[cache_key] = mesh
	part.set_meta(&"palette_mesh", true)
	parent.add_child(part)
	return part

static func cached(parent: Node3D, title: String, cache_key: String) -> bool:
	if not _cache.has(cache_key):
		return false
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = _cache[cache_key]
	part.set_meta(&"palette_mesh", true)
	parent.add_child(part)
	return true
