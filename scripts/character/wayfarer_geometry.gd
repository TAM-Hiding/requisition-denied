extends Node3D
## Procedural art for the ICF-01 only. Sockets live in its scenes.
@export var section: StringName
var side := 1.0
static var palette: Dictionary

func _ready() -> void:
	if palette.is_empty():
		var keys := {"ivory": &"ivory", "cream": &"cream", "replacement": &"olive", "graphite": &"graphite", "gunmetal": &"slate",
			"steel": &"machined", "visor": &"plastic", "cyan": &"sky_lens", "amber": &"warm_lamp", "yellow": &"yellow"}
		for key in keys:
			palette[key] = FacilityPalette.get_surface(keys[key])
	match section:
		&"core": core()
		&"head": head()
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
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for i in range(1, 7):
		for v in [rings[0][0], rings[0][i], rings[0][i + 1], rings[3][0], rings[3][i + 1], rings[3][i]]:
			surface.add_vertex(v)
	for band in 3:
		for i in 8:
			var j := (i + 1) % 8
			for v in [rings[band][j], rings[band][i], rings[band + 1][i], rings[band][j], rings[band + 1][i], rings[band + 1][j]]:
				surface.add_vertex(v)
	surface.generate_normals()
	return mesh(surface.commit(), at, material, angles)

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
	plate(Vector3(0.217, 0.126, 0.174), 0.026, Vector3(0, 0.055, 0), "graphite")
	plate(Vector3(0.147, 0.071, 0.027), 0.013, Vector3(0, 0.061, -0.091), "cream")
	cylinder(0.059, 0.112, Vector3(0, 0.17, 0.027), "steel")
	block(Vector3(0.078, 0.385, 0.103), Vector3(0, 0.365, 0.058), "graphite")
	for i in 3:
		block(Vector3(0.104, 0.021, 0.122), Vector3(0, 0.198 + i * 0.035, 0.054), "gunmetal")
	plate(Vector3(0.367, 0.075, 0.147), 0.022, Vector3(0, 0.525, 0), "gunmetal")
	plate(Vector3(0.268, 0.229, 0.161), 0.035, Vector3(0, 0.425, -0.014), "graphite")
	# The upper enameled cover is removable. The smaller lower cover exposes
	# only the service connector and leaves the waist and hip drives open.
	plate(Vector3(0.289, 0.124, 0.063), 0.028, Vector3(0, 0.475, -0.103), "ivory",
		Vector3(0.14, 0, 0))
	plate(Vector3(0.191, 0.076, 0.041), 0.014, Vector3(0, 0.366, -0.094), "cream")
	plate(Vector3(0.082, 0.039, 0.012), 0.007, Vector3(0.021, 0.366, -0.116), "visor")
	block(Vector3(0.027, 0.009, 0.003), Vector3(-0.078, 0.477, -0.137), "yellow")
	for direction in [-1.0, 1.0]:
		cylinder(0.008, 0.005, Vector3(direction * 0.11, 0.447, -0.135), "steel", Vector3(PI / 2, 0, 0))
		link(Vector3(direction * 0.143, 0.481, 0.065), Vector3(direction * 0.06, 0.17, 0.086), 0.013, "graphite")
		link(Vector3(direction * 0.086, 0.344, -0.044), Vector3(direction * 0.047, 0.178, -0.038), 0.009, "steel")
		link(Vector3(direction * 0.059, 0.556, 0.008), Vector3(direction * 0.027, 0.701, -0.025), 0.010, "steel")
	cylinder(0.035, 0.171, Vector3(0, 0.641, -0.025), "steel", Vector3(0.18, 0, 0))
	cylinder(0.053, 0.036, Vector3(0, 0.572, -0.014), "graphite")
	cylinder(0.041, 0.028, Vector3(0, 0.694, -0.033), "gunmetal")
	plate(Vector3(0.144, 0.161, 0.039), 0.015, Vector3(0, 0.417, 0.137), "gunmetal")
	for i in 3:
		block(Vector3(0.085, 0.007, 0.003), Vector3(0, 0.447 + i * 0.015, 0.157), "graphite")

func head() -> void:
	# Layered instrument housing. The dark seam reads around the whole head,
	# while a single forward lens identifies the viewing direction.
	cylinder(0.048, 0.074, Vector3(0, 0.033, 0), "graphite")
	cylinder(0.106, 0.037, Vector3(0, 0.072, 0.003), "cream", Vector3.ZERO, 1.12).scale.z = 0.83
	cylinder(0.12, 0.032, Vector3(0, 0.107, 0.003), "visor").scale.z = 0.83
	cylinder(0.12, 0.045, Vector3(0, 0.145, 0.003), "ivory", Vector3.ZERO, 0.84).scale.z = 0.83
	plate(Vector3(0.119, 0.043, 0.032), 0.011, Vector3(0, 0.105, -0.092), "graphite")
	cylinder(0.019, 0.009, Vector3(0.018, 0.106, -0.11), "steel", Vector3(PI / 2, 0, 0))
	var optic := block(Vector3(0.026, 0.014, 0.006), Vector3(0.018, 0.106, -0.117), "cyan")
	optic.name = "Optic"
	block(Vector3(0.024, 0.006, 0.003), Vector3(-0.032, 0.107, -0.109), "yellow")
	plate(Vector3(0.093, 0.034, 0.025), 0.008, Vector3(0, 0.105, 0.088), "gunmetal")
	for direction in [-1.0, 1.0]:
		cylinder(0.010, 0.010, Vector3(direction * 0.101, 0.085, 0.027), "steel", Vector3(0, 0, PI / 2))

func upper_arm() -> void:
	cylinder(0.063, 0.105, Vector3.ZERO, "gunmetal", Vector3(0, 0, PI / 2))
	cylinder(0.048, 0.013, Vector3(side * 0.055, 0, 0), "steel", Vector3(0, 0, PI / 2))
	cylinder(0.022, 0.016, Vector3(side * 0.060, 0, 0), "graphite", Vector3(0, 0, PI / 2))
	block(Vector3(0.067, 0.238, 0.075), Vector3(0, -0.139, 0), "graphite")
	plate(Vector3(0.032, 0.111, 0.103), 0.009, Vector3(side * 0.053, -0.065, 0),
		"ivory" if side < 0 else "replacement", Vector3(0, 0, side * 0.16))
	link(Vector3(0, -0.05, 0.05), Vector3(0, -0.232, 0.042), 0.014, "steel")

func forearm(service: bool) -> void:
	cylinder(0.043, 0.088, Vector3.ZERO, "steel", Vector3(0, 0, PI / 2))
	block(Vector3(0.071, 0.26, 0.067), Vector3(0, -0.158, 0), "graphite")
	if service:
		cylinder(0.056, 0.17, Vector3(0, -0.133, 0), "gunmetal", Vector3.ZERO, 0.84)
		for i in 3:
			block(Vector3(0.108, 0.019, 0.073), Vector3(0, -0.07 - i * 0.058, -0.023), "yellow")
	else:
		plate(Vector3(0.084, 0.177, 0.044), 0.012, Vector3(0, -0.135, -0.046),
			"replacement" if side > 0 else "ivory", Vector3(0.09, 0, side * 0.055))
		block(Vector3(0.042, 0.017, 0.004), Vector3(0, -0.182, -0.071), "yellow")
	link(Vector3(side * 0.039, -0.054, 0.041), Vector3(side * 0.033, -0.265, 0.032), 0.013, "steel")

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
	cylinder(0.060, 0.104, Vector3.ZERO, "gunmetal", Vector3(0, 0, PI / 2))
	cylinder(0.035, 0.012, Vector3(side * 0.056, 0, 0), "steel", Vector3(0, 0, PI / 2))
	block(Vector3(0.091, 0.348, 0.089), Vector3(0, -0.207, 0), "graphite")
	# Forward shell clears the rear/outboard holster and stops above the knee.
	plate(Vector3(0.117, 0.225, 0.068), 0.025, Vector3(0, -0.159, -0.049), "ivory",
		Vector3(0.13, 0, 0))
	plate(Vector3(0.032, 0.141, 0.091), 0.013, Vector3(side * 0.047, -0.135, 0.011), "cream")
	block(Vector3(0.032, 0.008, 0.003), Vector3(0, -0.114, -0.090), "yellow")
	link(Vector3(-side * 0.042, -0.06, 0.037), Vector3(-side * 0.042, -0.229, 0.048), 0.019, "gunmetal")
	link(Vector3(-side * 0.042, -0.221, 0.047), Vector3(-side * 0.043, -0.377, 0.057), 0.012, "steel")

func shin() -> void:
	cylinder(0.052, 0.12, Vector3.ZERO, "steel", Vector3(0, 0, PI / 2))
	block(Vector3(0.092, 0.091, 0.04), Vector3(0, -0.024, -0.055), "gunmetal")
	block(Vector3(0.085, 0.321, 0.087), Vector3(0, -0.215, 0.013), "graphite")
	plate(Vector3(0.09, 0.216, 0.052), 0.014, Vector3(0, -0.202, -0.052), "ivory", Vector3(0.05, 0, 0))
	link(Vector3(side * 0.046, -0.092, 0.053), Vector3(side * 0.034, -0.368, 0.031), 0.017, "steel")

func foot() -> void:
	cylinder(0.041, 0.092, Vector3.ZERO, "gunmetal", Vector3(0, 0, PI / 2))
	block(Vector3(0.134, 0.036, 0.257), Vector3(0, -0.072, -0.058), "graphite")
	block(Vector3(0.124, 0.052, 0.17), Vector3(0, -0.038, -0.099), "gunmetal")
	plate(Vector3(0.105, 0.038, 0.095), 0.008, Vector3(0, -0.025, -0.124), "ivory", Vector3(0.13, 0, 0))
	for i in 2:
		block(Vector3(0.018, 0.005, 0.043), Vector3(-0.029 + i * 0.055, -0.005, -0.144), "yellow")
