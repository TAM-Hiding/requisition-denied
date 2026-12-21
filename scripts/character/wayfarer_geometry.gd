extends Node3D
## Procedural art for the ICF-01 only. Sockets live in its scenes.
@export var section: StringName
const HEAD_WIDTH_SCALE := 1.15
const THIGH_COVER_WIDTH_SCALE := 0.90

const ServicePrint := preload("res://scripts/character/chassis_service_print.gd")

var side := 1.0
static var palette: Dictionary

var _built := false

func _ready() -> void:
	build_geometry()

# The terminal builds the same shells off-tree, without activating bodies.
func build_geometry() -> void:
	if _built: return
	_built = true
	if palette.is_empty():
		var keys := {"ivory": &"ivory", "cream": &"cream", "graphite": &"graphite", "gunmetal": &"slate",
			"steel": &"machined", "visor": &"plastic", "cyan": &"sky_lens", "yellow": &"yellow", "cast": &"cast", "seal": &"rubber"}
		for key in keys:
			palette[key] = FacilityPalette.get_surface(keys[key])
	match section:
		&"core": core()
		&"head":
			head()
			# Scale only the exterior; leave the animated head mount alone.
			for visual: MeshInstance3D in get_children():
				visual.position.x *= HEAD_WIDTH_SCALE
				visual.scale.x *= HEAD_WIDTH_SCALE
		&"upper_arm": upper_arm()
		&"forearm", &"forearm_service": forearm(section == &"forearm_service")
		&"hand": hand()
		&"thigh": thigh()
		&"shin": shin()
		&"foot": foot()

func mesh(primitive: Mesh, at: Vector3, material: String, angles := Vector3.ZERO) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.mesh = primitive
	visual.material_override = palette[material]
	visual.position = at
	visual.rotation = angles
	add_child(visual)
	return visual

func block(size: Vector3, at: Vector3, material: String, angles := Vector3.ZERO) -> MeshInstance3D:
	var primitive := BoxMesh.new()
	var proportion := EquipmentGrip.HAND_SIZE if section == &"hand" else 1.0
	primitive.size = size * proportion
	return mesh(primitive, at * proportion, material, angles)

func plate(size: Vector3, bevel: float, at: Vector3, material: String, angles := Vector3.ZERO) -> MeshInstance3D:
	# Octagonal housing blank with rolled front and rear rims. Only the
	# dressed edges catch a narrow highlight. Silhouette and mounts stay put.
	var edge := minf(bevel * 0.32, size.z * 0.18)
	var rings: Array[PackedVector3Array] = []
	for i in 4:
		var inset := edge if i == 0 or i == 3 else 0.0
		var x := size.x * 0.5 - inset
		var y := size.y * 0.5 - inset
		var z: float = [-size.z * 0.5, -size.z * 0.5 + edge, size.z * 0.5 - edge, size.z * 0.5][i]
		var cut := minf(bevel - inset * 0.6, minf(x, y) * 0.7)
		rings.append(PackedVector3Array([
			Vector3(-x + cut, -y, z), Vector3(x - cut, -y, z), Vector3(x, -y + cut, z), Vector3(x, y - cut, z),
			Vector3(x - cut, y, z), Vector3(-x + cut, y, z), Vector3(-x, y - cut, z), Vector3(-x, -y + cut, z),
		]))
	return mesh(housing_surface(rings,material), at, material, angles)

func housing(profile: Array[Vector4], corner: float, material: String) -> MeshInstance3D:
	# Each section gives half-width, height, half-depth and fore/aft offset.
	var rings: Array[PackedVector3Array] = []
	for section_profile in profile:
		var x := section_profile.x
		var y := section_profile.y
		var z := section_profile.z
		var center := section_profile.w
		var cut := minf(corner, minf(x, z) * 0.65)
		rings.append(PackedVector3Array([
			Vector3(-x + cut, y, center + z), Vector3(x - cut, y, center + z),
			Vector3(x, y, center + z - cut), Vector3(x, y, center - z + cut),
			Vector3(x - cut, y, center - z), Vector3(-x + cut, y, center - z),
			Vector3(-x, y, center - z + cut), Vector3(-x, y, center + z - cut),
		]))
	return mesh(housing_surface(rings,material,true), Vector3.ZERO, material)

func dressed_perimeter(ring: PackedVector3Array) -> PackedVector3Array:
	# Only the main formed covers need the smaller corner radius. Flat plate
	# parts already have beveled rims and do not need this extra geometry.
	var rim := PackedVector3Array()
	for i in ring.size():
		var corner := ring[i]
		var left := corner.move_toward(ring[(i + ring.size() - 1) % ring.size()], .0018)
		var right := corner.move_toward(ring[(i + 1) % ring.size()], .0018)
		rim.append(left)
		rim.append((left + 2.0 * corner + right) * .25)
		rim.append(right)
	return rim

func housing_surface(rings: Array[PackedVector3Array], material: String, formed := false) -> ArrayMesh:
	var dressed: Array[PackedVector3Array] = []
	for ring in rings:
		dressed.append(dressed_perimeter(ring) if formed else ring)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	var count := dressed[0].size()
	var tile := FacilityPalette.tile_metres(palette[material].resource_name)
	for i in range(1,count - 1):
		housing_triangle(surface,dressed[0][0],dressed[0][i],dressed[0][i+1],tile)
		housing_triangle(surface,dressed[-1][0],dressed[-1][i+1],dressed[-1][i],tile)
	for band in dressed.size() - 1:
		for i in count:
			var j := (i + 1) % count
			housing_triangle(surface,dressed[band][j],dressed[band][i],dressed[band+1][i],tile)
			housing_triangle(surface,dressed[band][j],dressed[band+1][i],dressed[band+1][j],tile)
	surface.generate_tangents()
	return surface.commit()

## Project each stamped face in its own local millimetres. This keeps both the
## finish scale and the normal-map tangent frame stable as the chassis moves.
func housing_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tile: float) -> void:
	var face := (c-a).cross(b-a)
	if face.length_squared() < 1.0e-20:
		return
	var normal := face.normalized()
	var axis := normal.abs().max_axis_index()
	for point: Vector3 in [a,b,c]:
		var uv := Vector2(point.x,-point.y)
		if axis == Vector3.AXIS_Y:
			uv = Vector2(point.x,point.z)
		elif axis == Vector3.AXIS_X:
			uv = Vector2(point.z,-point.y)
		surface.set_uv(uv/tile)
		surface.set_normal(normal)
		surface.add_vertex(point)

func cylinder(radius: float, height: float, at: Vector3, material: String, angles := Vector3.ZERO,
		top_scale := 1.0) -> MeshInstance3D:
	var primitive := CylinderMesh.new()
	primitive.bottom_radius = radius
	primitive.top_radius = radius * top_scale
	primitive.height = height
	primitive.radial_segments = 20
	primitive.rings = 0
	return mesh(primitive, at, material, angles)

func link(start: Vector3, end: Vector3, radius: float, material: String) -> void:
	var primitive := CylinderMesh.new()
	primitive.bottom_radius = radius
	primitive.top_radius = radius
	primitive.height = start.distance_to(end)
	primitive.radial_segments = 12
	primitive.rings = 0
	var visual := mesh(primitive, (start + end) * 0.5, material)
	var axis := Vector3.UP.cross(end - start)
	if axis.length_squared() > 0.000001:
		visual.basis = Basis(axis.normalized(), Vector3.UP.angle_to(end - start))

func core() -> void:
	# The belt wraps the hip crossmember. The separate spine carries the
	# shoulder yoke, leaving a visible waist joint above the belt.
	housing([
		Vector4(0.086, -0.065, 0.045, 0.006), Vector4(0.132, -0.014, 0.075, 0.006),
		Vector4(0.133, 0.064, 0.083, 0.006), Vector4(0.109, 0.101, 0.074, 0.006),
	], 0.023, "cast")
	link(Vector3(-.125,0,0),Vector3(.125,0,0),.038,"steel")
	plate(Vector3(0.131, 0.057, 0.029), 0.014, Vector3(0, 0.026, -0.077), "cream")
	cylinder(0.064, 0.034, Vector3(0, 0.12, 0.018), "steel")
	cylinder(0.047, 0.136, Vector3(0, 0.191, 0.032), "seal")
	for i in 3:
		cylinder(0.055, 0.015, Vector3(0, 0.156 + i * 0.031, 0.029), "graphite")
	plate(Vector3(0.090, 0.33, 0.090), 0.02, Vector3(0, 0.37, 0.072), "graphite")
	plate(Vector3(0.369, 0.08, 0.119), 0.018, Vector3(0, 0.524, 0.013), "cast")
	for direction in [-1.0, 1.0]:
		link(Vector3(direction * 0.10, 0.327, 0.047), Vector3(direction * 0.046, 0.12, 0.081), 0.014, "steel")
		link(Vector3(direction * 0.117, 0.484, 0.088), Vector3(direction * 0.055, 0.247, 0.081), 0.011, "seal")
	# Cast backing and a tapered enameled cover form one equipment enclosure.
	housing([
		Vector4(0.088, 0.292, 0.057, 0.003), Vector4(0.117, 0.341, 0.089, -0.010),
		Vector4(0.160, 0.474, 0.093, -0.013), Vector4(0.156, 0.530, 0.077, -0.009),
		Vector4(0.101, 0.570, 0.055, -0.003),
	], 0.030, "graphite")
	housing([
		Vector4(0.086, 0.324, 0.027, -0.072), Vector4(0.116, 0.346, 0.047, -0.082),
		Vector4(0.145, 0.478, 0.063, -0.069), Vector4(0.141, 0.518, 0.053, -0.064),
		Vector4(0.099, 0.549, 0.036, -0.057),
	], 0.022, "ivory")
	plate(Vector3(0.101, 0.040, 0.014), 0.009, Vector3(-0.033, 0.384, -0.131), "seal", Vector3(0.10, 0, 0))
	for i in 3:
		block(Vector3(0.066, 0.004, 0.004), Vector3(-0.033, 0.375 + i * 0.009, -0.140), "cast")
	ServicePrint.applied(self, ServicePrint.Mark.FRAME_ID, Vector3(.052,.442,-.1318), Vector3(0,-.023,-1), .128)
	for x: float in [-.104,.104]:
		cylinder(.0065,.003,Vector3(x,.476,-.133),"steel",Vector3(PI/2,0,0))
		block(Vector3(.007,.0018,.001),Vector3(x,.476,-.135),"seal",Vector3(0,0,.40))
	plate(Vector3(0.153, 0.105, 0.032), 0.014, Vector3(0, 0.481, 0.106), "cream")
	for x in [-0.052, 0.052]:
		cylinder(0.007, 0.007, Vector3(x, 0.510, 0.122), "steel", Vector3(PI / 2, 0, 0))
	plate(Vector3(0.097, 0.028, 0.026), 0.007, Vector3(0, 0.446, 0.117), "seal")
	ServicePrint.applied(self, ServicePrint.Mark.ACCESS, Vector3(0,.480,.123), Vector3.BACK, .091)
	cylinder(0.051, 0.027, Vector3(0, 0.575, -0.019), "cast")
	cylinder(0.026, 0.127, Vector3(0, 0.634, -0.023), "graphite", Vector3(0.14, 0, 0))
	for direction in [-1.0, 1.0]:
		link(Vector3(direction * 0.052, 0.565, 0.006), Vector3(direction * 0.029, 0.697, -0.022), 0.009, "steel")
	cylinder(0.047, 0.023, Vector3(0, 0.693, -0.028), "cast")

func head() -> void:
	# A flat instrument pod has a tapered crown and a removable lower tray.
	# One optic sits in a forward-facing brow separate from the body seam.
	cylinder(0.044, 0.057, Vector3(0, 0.024, 0.018), "cast")
	cylinder(0.111, 0.035, Vector3(0, 0.069, 0.009), "cream", Vector3.ZERO, 1.13).scale.z = 0.93
	cylinder(0.127, 0.017, Vector3(0, 0.095, 0.009), "seal").scale.z = 0.93
	cylinder(0.128, 0.037, Vector3(0, 0.122, 0.009), "ivory", Vector3.ZERO, 0.98).scale.z = 0.93
	cylinder(0.125, 0.023, Vector3(0, 0.152, 0.009), "ivory", Vector3.ZERO, 0.76).scale.z = 0.93
	plate(Vector3(0.143, 0.045, 0.030), 0.011, Vector3(0, 0.104, -0.103), "graphite")
	cylinder(0.021, 0.009, Vector3(-0.034, 0.104, -0.121), "steel", Vector3(PI / 2, 0, 0))
	cylinder(0.0165, 0.008, Vector3(-0.034, 0.104, -0.125), "seal", Vector3(PI / 2, 0, 0))
	cylinder(0.013, 0.003, Vector3(-0.034, 0.104, -0.130), "cyan", Vector3(PI / 2, 0, 0)).name = "Optic"
	plate(Vector3(0.049, 0.018, 0.005), 0.004, Vector3(0.034, 0.103, -0.119), "seal")
	block(Vector3(0.022, 0.005, 0.003), Vector3(0.032, 0.103, -0.122), "yellow")
	plate(Vector3(0.093, 0.030, 0.016), 0.006, Vector3(0, 0.089, 0.118), "cast")
	for x in [-0.026, 0.0, 0.026]:
		block(Vector3(0.008, 0.014, 0.003), Vector3(x, 0.089, 0.127), "seal")

func upper_arm() -> void:
	cylinder(0.056, 0.100, Vector3.ZERO, "cast", Vector3(0, 0, PI / 2))
	cylinder(0.039, 0.013, Vector3(side * 0.052, 0, 0), "steel", Vector3(0, 0, PI / 2))
	cylinder(0.014, 0.014, Vector3(side * 0.057, 0, 0), "seal", Vector3(0, 0, PI / 2))
	# A removable bearing locknut captures the shoulder shaft.
	var locknut := cylinder(.010,.006,Vector3(side*.065,0,0),"steel",Vector3(0,0,PI/2))
	(locknut.mesh as CylinderMesh).radial_segments = 6
	# The split rail exposes a drive link in side view.
	for z in [-0.025, 0.026]:
		plate(Vector3(0.047, 0.205, 0.021), 0.008, Vector3(0, -0.137, z), "graphite")
	plate(Vector3(0.057, 0.072, 0.089), 0.014, Vector3(0, -0.044, 0), "cast")
	plate(Vector3(0.057, 0.067, 0.076), 0.012, Vector3(0, -0.239, 0), "cast")
	plate(Vector3(0.030, 0.093, 0.101), 0.016, Vector3(side * 0.038, -0.067, -0.006), "ivory",
		Vector3(0, 0, side * 0.19))
	link(Vector3(side * 0.023, -0.081, 0), Vector3(side * 0.029, -0.227, 0.004), 0.010, "steel")

func forearm(service: bool) -> void:
	cylinder(0.041, 0.078, Vector3.ZERO, "cast", Vector3(0, 0, PI / 2))
	cylinder(0.026, 0.012, Vector3(side * 0.041, 0, 0), "steel", Vector3(0, 0, PI / 2))
	if service:
		block(Vector3(0.071, 0.26, 0.067), Vector3(0, -0.158, 0), "graphite")
		cylinder(0.056, 0.17, Vector3(0, -0.133, 0), "gunmetal", Vector3.ZERO, 0.84)
		for i in 3:
			block(Vector3(0.108, 0.019, 0.073), Vector3(0, -0.07 - i * 0.058, -0.023), "yellow")
	else:
		housing([
			Vector4(0.023, -0.285, 0.026, 0.0), Vector4(0.032, -0.225, 0.033, 0.003),
			Vector4(0.040, -0.104, 0.041, 0.003), Vector4(0.028, -0.048, 0.026, 0.0),
		], 0.014, "graphite")
		housing([
			Vector4(0.020, -0.245, 0.012, -0.024), Vector4(0.032, -0.211, 0.023, -0.032),
			Vector4(0.037, -0.117, 0.025, -0.034), Vector4(0.026, -0.083, 0.016, -0.023),
		], 0.012, "ivory" if side < 0 else "cream")
		link(Vector3(side * 0.024, -0.079, 0.035), Vector3(side * 0.019, -0.263, 0.027), 0.008, "steel")
	cylinder(0.025, 0.018, Vector3(0, -0.285, 0), "cast")

func hand() -> void:
	for id in ["PrimaryGrip", "ToolAlignment"]:
		(get_node(id) as Marker3D).position *= EquipmentGrip.HAND_SIZE
	cylinder(0.026 * EquipmentGrip.HAND_SIZE, 0.044 * EquipmentGrip.HAND_SIZE, Vector3.ZERO, "steel")
	block(Vector3(0.068, 0.067, 0.046), Vector3(0, -0.052, 0), "graphite")
	# Local -Z faces the grip sockets. The back plate sits opposite the palm.
	block(Vector3(0.065, 0.048, 0.016), Vector3(0, -0.048, 0.025), "gunmetal").name = "BackPlate"
	# In the forward-facing grip pose, the thumb is on the outside
	# edge of each palm, as in an open hand presented palm-forward.
	var thumb_side := side
	var finger_names := ["Index", "Middle", "Ring", "Little"]
	var finger_lengths := [0.039, 0.042, 0.038, 0.031]
	for i in 4:
		var x := thumb_side * (0.024 - i * 0.016)
		var length: float = finger_lengths[i]
		var end_y := -0.078 - length
		block(Vector3(0.013, length, 0.017), Vector3(x, -0.078 - length * 0.5, -0.009),
			"steel", Vector3(0.24, 0, 0)).name = finger_names[i] + "Finger"
		var middle := block(Vector3(0.013, 0.026, 0.014), Vector3(x, end_y, -0.012), "gunmetal")
		middle.name = finger_names[i] + "Middle"
		middle.hide()
		block(Vector3(0.013, 0.019, 0.020), Vector3(x, end_y, -0.022), "graphite").name = finger_names[i] + "Tip"
	# The thumb has a mirrored base and curls back across its own palm.
	block(Vector3(0.019, 0.028, 0.022), Vector3(thumb_side * 0.039, -0.064, -0.018),
		"steel", Vector3(0.35, 0, thumb_side * 0.40)).name = "ThumbBase"
	block(Vector3(0.017, 0.020, 0.019), Vector3(thumb_side * 0.040, -0.083, -0.030),
		"graphite", Vector3(0.42, 0, -thumb_side * 0.56)).name = "ThumbTip"

func thigh() -> void:
	cylinder(0.061, 0.110, Vector3.ZERO, "cast", Vector3(0, 0, PI / 2))
	cylinder(0.037, 0.014, Vector3(side * 0.055, 0, 0), "steel", Vector3(0, 0, PI / 2))
	plate(Vector3(0.092, 0.344, 0.080), 0.012, Vector3(0, -0.208, 0.006), "graphite")
	# The cover wraps the torque housing and narrows into the exposed knee.
	# Its rear edge stays ahead of the low outboard holster.
	var cover := housing([
		Vector4(0.039, -0.308, 0.044, -0.024), Vector4(0.062, -0.274, 0.065, -0.030),
		Vector4(0.073, -0.112, 0.086, -0.037), Vector4(0.064, -0.063, 0.072, -0.029),
		Vector4(0.045, -0.040, 0.051, -0.018),
	], 0.021, "ivory")
	cover.scale.x = THIGH_COVER_WIDTH_SCALE
	plate(Vector3(0.047, 0.070, 0.014), 0.012, Vector3(0, -0.145, -0.124), "cream", Vector3(0.07, 0, 0))
	ServicePrint.applied(self, ServicePrint.Mark.AXLE, Vector3(0,-.145,-.1315), Vector3(0,.07,-1), .044)
	plate(Vector3(0.079, 0.083, 0.037), 0.014, Vector3(0, -0.323, 0.014), "cast")
	# The shroud hides the upper drive in front while leaving the rod
	# and its mounting eye visible from behind.
	link(Vector3(0, -0.092, 0.049), Vector3(0, -0.230, 0.062), 0.025, "cast")
	link(Vector3(0, -0.223, 0.062), Vector3(0, -0.371, 0.069), 0.012, "steel")
	cylinder(0.024, 0.063, Vector3(0, -0.371, 0.054), "gunmetal", Vector3(0, 0, PI / 2))

func shin() -> void:
	cylinder(0.049, 0.109, Vector3.ZERO, "cast", Vector3(0, 0, PI / 2))
	cylinder(0.031, 0.014, Vector3(side * 0.056, 0, 0), "steel", Vector3(0, 0, PI / 2))
	cylinder(.021,.004,Vector3(side*.063,0,0),"seal",Vector3(0,0,PI/2))
	var end_cap := cylinder(.016,.006,Vector3(side*.065,0,0),"gunmetal",Vector3(0,0,PI/2))
	(end_cap.mesh as CylinderMesh).radial_segments = 6
	plate(Vector3(0.084, 0.077, 0.047), 0.016, Vector3(0, -0.019, -0.037), "cream")
	housing([
		Vector4(0.025, -0.378, 0.033, 0.006), Vector4(0.031, -0.297, 0.043, 0.007),
		Vector4(0.044, -0.099, 0.048, 0.013), Vector4(0.031, -0.055, 0.031, 0.012),
	], 0.015, "graphite")
	plate(Vector3(0.034, 0.190, 0.020), 0.009, Vector3(-side * 0.012, -0.215, -0.029), "cream",
		Vector3(0.07, 0, side * 0.045))
	link(Vector3(side * 0.025, -0.075, 0.067), Vector3(side * 0.019, -0.376, 0.043), 0.010, "steel")
	plate(Vector3(0.065, 0.039, 0.064), 0.009, Vector3(0, -0.361, 0.007), "cast")

func foot() -> void:
	cylinder(0.040, 0.087, Vector3.ZERO, "cast", Vector3(0, 0, PI / 2))
	plate(Vector3(0.134, 0.029, 0.254), 0.012, Vector3(0, -0.075, -0.058), "seal")
	housing([
		Vector4(0.061, -0.064, 0.118, -0.058), Vector4(0.056, -0.033, 0.111, -0.061),
		Vector4(0.044, -0.004, 0.077, -0.033),
	], 0.019, "graphite")
	plate(Vector3(0.091, 0.024, 0.103), 0.008, Vector3(0, -0.026, -0.117), "cream", Vector3(0.12, 0, 0))
