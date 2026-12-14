extends RefCounted
## Local material topology. The catalog builds prisms with two ordered rings
## in XZ. Ring edges and verticals are real edges, unlike mesh diagonals.
var bounds: AABB
var vertices := PackedVector3Array()
var planes: Array[Plane] = []
var edges: Array[Array] = []
var supports := 0
var round_radius := 0.0
var half_length := 0.0
var tube := false

func _init(node: CollisionShape3D) -> void:
	var body := node.get_parent()
	var box := node.shape as BoxShape3D
	var rod := node.shape as CylinderShape3D
	tube = String(body.get_meta(&"stock_recipe","")).begins_with("round_tube_")
	var deck: bool = body is VehicleModule and body.module_kind == &"deck"
	if rod:
		round_radius = rod.radius
		half_length = rod.height*.5
		var half := Vector3(round_radius,half_length,round_radius)
		bounds = AABB(-half,2*half)
		return
	if tube or deck:
		# Use one representative owner for the complete cross section.
		# Never expose a sector boundary, chord or tessellated rim.
		var outline := PackedVector2Array()
		for sibling in body.get_children():
			if not sibling is CollisionShape3D or sibling.has_meta(&"fastener_body") or not sibling.shape is ConvexPolygonShape3D:
				continue
			var local: Transform3D = node.transform.affine_inverse()*sibling.transform
			for v in sibling.shape.points:
				var p: Vector3 = local*v
				outline.append(Vector2(p.x,p.z))
				half_length = maxf(half_length,absf(p.y))
		var hull := Geometry2D.convex_hull(outline)
		hull.resize(hull.size()-1)
		if tube:
			for v in hull:
				vertices.append(Vector3(v.x,0,v.y))
				round_radius = maxf(round_radius,v.length())
			var half := Vector3(round_radius,half_length,round_radius)
			bounds = AABB(-half,2*half)
			return
		for y: float in [-box.size.y*.5,box.size.y*.5]:
			for v in hull: vertices.append(Vector3(v.x,y,v.y))
	elif box:
		var h := box.size*.5
		for y: float in [-h.y,h.y]:
			vertices.append_array(PackedVector3Array([Vector3(-h.x,y,-h.z),Vector3(h.x,y,-h.z),
				Vector3(h.x,y,h.z),Vector3(-h.x,y,h.z)]))
	else:
		vertices = node.shape.points
	var n := vertices.size() >> 1
	bounds = AABB(vertices[0],Vector3.ZERO)
	for v in vertices: bounds = bounds.expand(v)
	planes.append(Plane(Vector3.DOWN,vertices[0]))
	planes.append(Plane(Vector3.UP,vertices[n]))
	for i in n:
		var first := vertices[i]
		var side := first.direction_to(vertices[(i+1)%n]).cross(Vector3.UP)
		# Ordered catalog rings have positive signed area in XZ.
		planes.append(Plane(-side,first))
	supports = 2 if deck else planes.size()
	if deck: return
	for i in n:
		var next := (i+1)%n
		var face := planes[i+2].normal
		edges.append([vertices[i],vertices[next],face,Vector3.DOWN])
		edges.append([vertices[i+n],vertices[next+n],face,Vector3.UP])
		edges.append([vertices[i],vertices[i+n],face,planes[(i+n-1)%n+2].normal])

## A planar backing selects a single axial line on the outside of a bar
## or tube. For a tube take the supporting extreme of the physical wall.
func generator(normal: Vector3) -> Array:
	if absf(normal.y) > .035: return []
	var radial := -Vector3(normal.x,0,normal.z).normalized()
	var point := radial*round_radius
	if tube:
		var high := -INF
		for v in vertices: high = maxf(high,radial.dot(v))
		point = Vector3.ZERO
		var count := 0
		for v in vertices:
			if high-radial.dot(v) < .000001:
				point += v
				count += 1
		point /= count
	var flank := radial.cross(Vector3.UP)
	return [point-Vector3.UP*half_length,point+Vector3.UP*half_length,flank,-flank]
