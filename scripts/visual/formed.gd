extends MachineSkin
## Metre-scale pressings, turned sections and pipework. Side rows carry the
## design normals, including the flat lands beside each radius. UV seams run
## along the back of a turn, with a separate planar projection on the caps.

const PARTS := "res://data/materials/formed/"
static var build_from_source := false

## Load indexed geometry once. Resolve palette slots at runtime so lighting
## profiles can update the same materials on both fixed and moving parts.
static func mounted(parent: Node3D, title: String, key: String) -> bool:
	if build_from_source:
		return false
	if not _cache.has(key):
		var mesh := load(PARTS + key + ".res") as ArrayMesh
		if not mesh:
			return false
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, FacilityPalette.get_formed_surface(mesh.surface_get_name(i)))
		_cache[key] = mesh
	return MachineSkin.cached(parent, title, key)

func _surface(key: StringName) -> SurfaceTool:
	var tool := super._surface(key)
	tool.set_material(FacilityPalette.get_formed_surface(key))
	return tool

## Generate a continuous UV frame around each perimeter. Both sides of a
## smooth edge use the same tangent, so indexing can share those vertices.
## Duplicate the wrap point only for the UV seam.
func _band(points: PackedVector3Array, normals: PackedVector3Array, v: float,
		scale: float) -> Array:
	var row := []
	var u := 0.0
	for i in points.size()+1:
		var j := i % points.size()
		var p := points[j]
		var n := normals[j]
		var forward := points[(j+1)%points.size()] - p
		var back := p - points[j-1]
		var tangent := (forward.normalized()+back.normalized()).slide(n)
		if tangent.length_squared() < 1e-8:
			tangent = forward.slide(n) if forward.length_squared() > 0 else back.slide(n)
		if mirror_depth:
			p.z *= -1.0
			n.z *= -1.0
			tangent.z *= -1.0
		row.append([p,n,tangent.normalized(),Vector2(u,v)*scale])
		u += forward.length()
	return row

func _strip(key: StringName, a: PackedVector3Array, b: PackedVector3Array,
		na: PackedVector3Array, nb: PackedVector3Array, start: float) -> void:
	var tool := _surface(key)
	var scale := 1.0 / FacilityPalette.tile_metres(key)
	var lower := _band(a,na,start,scale)
	var upper := _band(b,nb,start+a[0].distance_to(b[0]),scale)
	for i in a.size():
		var j := (i+1) % a.size()
		var along := a[j] - a[i]
		if along.length_squared() < 1e-14:
			continue
		var facing := along.cross(b[i] - a[i]).dot(na[i])
		var reverse := (facing > 0.0) != mirror_depth
		var hand := -1.0 if reverse else 1.0
		var corners := [lower[i],lower[i+1],upper[i],upper[i+1]]
		for k: int in ([0,2,1,1,2,3] if reverse else [0,1,2,1,3,2]):
			var corner: Array = corners[k]
			tool.set_normal(corner[1])
			tool.set_tangent(Plane(corner[2],hand))
			tool.set_uv(corner[3])
			tool.add_vertex(corner[0])

func round_box(at: Vector3, size: Vector3, key: StringName, radius: float,
		pose := Basis.IDENTITY, steps := 3) -> void:
	shell(at, size, key, radius, radius, pose, steps)

func shell(at: Vector3, size: Vector3, key: StringName, radius: float, edge: float,
		pose := Basis.IDENTITY, steps := 5) -> void:
	var h := size * 0.5
	var r := clampf(radius, 0.00001, minf(h.x,h.y)*0.999)
	var e := clampf(edge, 0.0, minf(h.z,r)*0.98)
	var count := mini(steps, 3) if e > 0 else 0
	var last := PackedVector3Array()
	var normals := PackedVector3Array()
	var length := 0.0
	for side in [-1.0,1.0]:
		for m in count+1:
			var angle := (float(m) / maxi(count,1) - (1.0 if side < 0 else 0.0)) * PI/2.0
			if count == 0:
				angle = 0.0
			var row := PackedVector3Array()
			var ns := PackedVector3Array()
			for corner in 4:
				var center := Vector3((h.x-r) * (1 if corner in [0,3] else -1),
					(h.y-r) * (1 if corner < 2 else -1), side*(h.z-e))
				for i in steps+1:
					var theta := (corner+float(i)/steps)*PI/2.0
					var ray := Vector3(cos(theta),sin(theta),0.0)
					var n := ray*cos(angle) + Vector3.BACK*sin(angle)
					row.append(at + pose * (center + ray*(r-e) + n*e))
					ns.append(pose * n)
			if last.is_empty():
				_face(key, row, -pose.z)
			else:
				_strip(key,last,row,normals,ns,length)
				length += last[0].distance_to(row[0])
			last = row
			normals = ns
	_face(key,last,pose.z)

func _blend(first: Vector2, second: Vector2) -> Vector2:
	if first.dot(second) > 0.694:
		return (first+second).normalized()
	return first

func turn(a: Vector3, b: Vector3, profile: Array, key: StringName,
		segments := 32, closed := false) -> void:
	var axis := a.direction_to(b)
	var x := axis.cross(Vector3.UP if absf(axis.y)<0.92 else Vector3.RIGHT).normalized()
	var y := axis.cross(x)
	var radial := PackedVector3Array()
	for i in segments:
		var angle := TAU*i/segments
		radial.append(x*cos(angle)+y*sin(angle))
	var rows := []
	var slopes := PackedVector2Array()
	var count := profile.size()
	for i in count:
		var p: Vector2 = profile[i]
		var row := PackedVector3Array()
		for d in radial:
			row.append(a + axis*p.x + d*p.y)
		rows.append(row)
		slopes.append(p.direction_to(profile[(i+1)%count]))
	var length := 0.0
	for i in (count if closed else count-1):
		var j := (i+1)%count
		var first := _blend(slopes[i],slopes[i-1]) if closed or i>0 else slopes[i]
		var second := _blend(slopes[i],slopes[j]) if closed or j<count-1 else slopes[i]
		var na := PackedVector3Array()
		var nb := PackedVector3Array()
		for d in radial:
			na.append(d*first.x-axis*first.y)
			nb.append(d*second.x-axis*second.y)
		_strip(key,rows[i],rows[j],na,nb,length)
		length += profile[i].distance_to(profile[j])
	if not closed:
		if profile.front().y > 0:
			_face(key,rows.front(),-axis)
		if profile.back().y > 0:
			_face(key,rows.back(),axis)

func rod(a: Vector3, b: Vector3, radius: float, key: StringName, bevel := 0.0, segments := 24) -> void:
	var length := a.distance_to(b)
	var e := minf(bevel, minf(radius*0.9, length*0.45))
	if e <= 0:
		turn(a,b,[Vector2(0,radius),Vector2(length,radius)],key,segments)
		return
	turn(a,b,[Vector2(0,radius-e),Vector2(e*0.293,radius-e*0.293),Vector2(e,radius),
		Vector2(length-e,radius),Vector2(length-e*0.293,radius-e*0.293),Vector2(length,radius-e)],key,segments)

func ring(at: Vector3, normal: Vector3, radius: float, wire_radius: float, key: StringName,
		segments := 48, sides := 10) -> void:
	var profile := []
	for i in sides:
		var angle := i*TAU/sides
		profile.append(Vector2(wire_radius*sin(angle),radius+wire_radius*cos(angle)))
	turn(at,at+normal,profile,key,segments,true)

func sweep(points: Array, radius: float, key: StringName, segments := 12, closed := false) -> void:
	var x := Vector3.ZERO
	var last := PackedVector3Array()
	var normals := PackedVector3Array()
	var length := 0.0
	var count := points.size()
	var first_row := PackedVector3Array()
	var first_normals := PackedVector3Array()
	for i in count:
		var point: Vector3 = points[i]
		var prev: Vector3 = points[i-1] if closed or i>0 else point
		var next: Vector3 = points[(i+1)%count] if closed or i<count-1 else point
		var axis := (prev.direction_to(point)+point.direction_to(next)).normalized()
		if x.slide(axis).length_squared() < 0.00001:
			x = axis.cross(Vector3.UP if absf(axis.y)<0.92 else Vector3.RIGHT)
		x = x.slide(axis).normalized()
		var y := axis.cross(x)
		var row := PackedVector3Array()
		var ns := PackedVector3Array()
		for j in segments:
			var angle := TAU*j/segments
			var n := x*cos(angle)+y*sin(angle)
			row.append(point+n*radius)
			ns.append(n)
		if i == 0:
			first_row = row
			first_normals = ns
			if not closed:
				_face(key,row,-axis)
		else:
			_strip(key,last,row,normals,ns,length)
			length += prev.distance_to(point)
		if i == count-1 and not closed:
			_face(key,row,axis)
		last = row
		normals = ns
	if closed:
		_strip(key,last,first_row,normals,first_normals,length)

func panel(outline: Array, depth: float, at: Vector3, key: StringName, pose := Basis.IDENTITY) -> void:
	var indices := Geometry2D.triangulate_polygon(PackedVector2Array(outline))
	assert(not indices.is_empty(), "Pressing outline must be a simple polygon")
	for side in [-1.0,1.0]:
		for t in range(0,indices.size(),3):
			var face := PackedVector3Array()
			for j in 3:
				var p: Vector2 = outline[indices[t+j]]
				face.append(at+pose*Vector3(p.x,p.y,depth*side*0.5))
			_face(key,face,pose.z*side)
	var direction := -1.0 if Geometry2D.is_polygon_clockwise(PackedVector2Array(outline)) else 1.0
	for i in outline.size():
		var p: Vector2 = outline[i-1]
		var q: Vector2 = outline[i]
		var a := at+pose*Vector3(p.x,p.y,0)
		var b := at+pose*Vector3(q.x,q.y,0)
		var d := pose.z*depth*0.5
		_face(key,PackedVector3Array([a-d,b-d,b+d,a+d]),(b-a).cross(d)*direction)
