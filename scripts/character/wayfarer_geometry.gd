extends Node3D
## Procedural art for the ICF-01 only. Sockets live in its scenes.
@export var section: StringName
var side := 1.0
static var palette: Dictionary

func _ready() -> void:
	if palette.is_empty():
		var keys := {"ivory": &"ivory", "replacement": &"olive", "graphite": &"graphite", "gunmetal": &"slate",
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
	# Octagonal armor blank with rolled front and rear rims. Only the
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
		top_scale := 1.0) -> void:
	var primitive := CylinderMesh.new()
	primitive.bottom_radius = radius
	primitive.top_radius = radius * top_scale
	primitive.height = height
	primitive.radial_segments = 20
	primitive.rings = 0
	mesh(primitive, at, material, angles)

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
	block(Vector3(0.22, 0.13, 0.17), Vector3(0, 0.055, 0), "graphite")
	block(Vector3(0.14, 0.085, 0.035), Vector3(0, 0.065, -0.096), "ivory")
	cylinder(0.06, 0.13, Vector3(0, 0.19, 0.035), "steel")
	block(Vector3(0.075, 0.43, 0.10), Vector3(0, 0.375, 0.063), "graphite")
	for i in 7:
		block(Vector3(0.103, 0.025, 0.12), Vector3(0, 0.205 + i * 0.052, 0.079), "gunmetal")
	block(Vector3(0.38, 0.075, 0.145), Vector3(0, 0.53, 0), "gunmetal")
	block(Vector3(0.23, 0.27, 0.142), Vector3(0, 0.407, -0.022), "graphite")
	plate(Vector3(0.18, 0.155, 0.055), 0.022, Vector3(-0.035, 0.446, -0.106), "ivory",
		Vector3(0.08, 0, -0.07))
	plate(Vector3(0.082, 0.12, 0.044), 0.009, Vector3(0.099, 0.402, -0.094), "replacement")
	block(Vector3(0.024, 0.009, 0.003), Vector3(-0.077, 0.405, -0.137), "amber")
	for direction in [-1.0, 1.0]:
		for i in 3:
			block(Vector3(0.125, 0.027, 0.05), Vector3(direction * 0.103, 0.296 + i * 0.041, -0.033),
				"gunmetal", Vector3(0, direction * 0.25, direction * 0.19))
		link(Vector3(direction * 0.135, 0.49, 0.058), Vector3(direction * 0.086, 0.22, 0.095), 0.014, "graphite")
	cylinder(0.035, 0.18, Vector3(0, 0.645, -0.025), "steel", Vector3(0.18, 0, 0))
	cylinder(0.057, 0.043, Vector3(0, 0.584, -0.014), "graphite")
	cylinder(0.045, 0.034, Vector3(0, 0.696, -0.033), "gunmetal")
	for direction in [-1.0, 1.0]:
		link(Vector3(direction * 0.073, 0.559, 0.015), Vector3(direction * 0.026, 0.702, -0.023), 0.011, "steel")
	block(Vector3(0.10, 0.13, 0.031), Vector3(0, 0.38, 0.146), "gunmetal")

func head() -> void:
	block(Vector3(0.17, 0.156, 0.17), Vector3(0, 0.099, -0.018), "graphite")
	plate(Vector3(0.186, 0.079, 0.168), 0.023, Vector3(0, 0.15, -0.025), "ivory", Vector3(-0.12, 0, 0))
	block(Vector3(0.177, 0.052, 0.038), Vector3(0, 0.097, -0.103), "visor")
	block(Vector3(0.137, 0.043, 0.051), Vector3(0, 0.054, -0.087), "gunmetal", Vector3(0.20, 0, 0))
	var optic := block(Vector3(0.053, 0.014, 0.009), Vector3(0, 0.098, -0.125), "cyan")
	optic.name = "Optic"
	for direction in [-1.0, 1.0]:
		plate(Vector3(0.025, 0.071, 0.109), 0.006, Vector3(direction * 0.087, 0.087, 0), "ivory")
		cylinder(0.024, 0.022, Vector3(direction * 0.104, 0.09, 0.018), "steel", Vector3(0, 0, PI / 2))

func upper_arm() -> void:
	cylinder(0.063, 0.105, Vector3.ZERO, "gunmetal", Vector3(0, 0, PI / 2))
	cylinder(0.048, 0.013, Vector3(side * 0.055, 0, 0), "steel", Vector3(0, 0, PI / 2))
	cylinder(0.022, 0.016, Vector3(side * 0.060, 0, 0), "graphite", Vector3(0, 0, PI / 2))
	block(Vector3(0.067, 0.238, 0.075), Vector3(0, -0.139, 0), "graphite")
	plate(Vector3(0.047, 0.12 if side < 0 else 0.086, 0.116), 0.009, Vector3(side * 0.054, -0.047, 0),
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
	cylinder(0.055, 0.1, Vector3.ZERO, "steel", Vector3(0, 0, PI / 2))
	block(Vector3(0.096, 0.348, 0.093), Vector3(0, -0.207, 0), "graphite")
	plate(Vector3(0.093, 0.212, 0.05), 0.015, Vector3(0, -0.146, -0.06), "ivory", Vector3(0.11, 0, 0))
	link(Vector3(-side * 0.045, -0.07, 0.038), Vector3(-side * 0.046, -0.373, 0.047), 0.019, "steel")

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
