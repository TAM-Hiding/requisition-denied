class_name ProbeChassis
extends Node3D

var optic := Node3D.new()
var pupil: MeshInstance3D
var fins: Array[Node3D] = []

func finish(color: Color, metal := 0.5, glow := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = 0.38
	material.emission_enabled = glow
	material.emission = color
	material.emission_energy_multiplier = 2.3
	return material

func part(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.position = at
	model.material_override = material
	parent.add_child(model)
	return model

func oval(parent: Node3D, at: Vector3, dimensions: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 24
	mesh.rings = 12
	var model := part(parent, mesh, at, mat)
	model.scale = dimensions
	return model

func link(parent: Node3D, a: Vector3, b: Vector3, r: float, tip: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = r
	mesh.top_radius = tip
	mesh.radial_segments = 12
	mesh.height = a.distance_to(b)
	var model := part(parent, mesh, (a + b) / 2, mat)
	model.quaternion = Quaternion(Vector3.UP, (b - a).normalized())
	return model

# Individual cast shell panels, separated by narrow channels showing the dark pressure vessel.
func shell_panel(start: float, end: float, mat: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 6:
		for col in 4:
			for corner: Vector2 in [Vector2.ZERO, Vector2.DOWN, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.RIGHT]:
				var angle := lerpf(start, end, (col + corner.x) / 4.0)
				var latitude := lerpf(-1.25, 1.25, (row + corner.y) / 6.0)
				var n := Vector3(sin(angle) * cos(latitude), sin(latitude), -cos(angle) * cos(latitude))
				surface.set_normal(n)
				surface.add_vertex(n * Vector3(0.181, 0.144, 0.168))
	var mesh := surface.commit()
	part(self, mesh, Vector3.ZERO, mat)

func _ready() -> void:
	var ivory := finish(Color("#d6c9a6"), 0.34)
	ivory.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pearl := finish(Color("#abb7b0"), 0.48)
	pearl.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dark := finish(Color("#26363b"))
	var steel := finish(Color("#829398"), 0.76)
	var brass := finish(Color("#b48d51"), 0.62)
	var light := finish(Color("#58f0ed"), 0.22, true)
	oval(self, Vector3.ZERO, Vector3(0.349, 0.276, 0.315), dark)
	for i in 8:
		shell_panel(i * TAU / 8 + 0.029, (i + 1) * TAU / 8 - 0.029, pearl if i in [2, 5] else ivory)
	optic.name = "OpticalGimbal"
	optic.position = Vector3(0, 0.012, -0.139)
	add_child(optic)
	link(optic, Vector3.ZERO, Vector3.FORWARD * 0.047, 0.089, 0.078, dark)
	link(optic, Vector3.FORWARD * 0.047, Vector3.FORWARD * 0.059, 0.077, 0.072, brass)
	link(optic, Vector3.FORWARD * 0.059, Vector3.FORWARD * 0.063, 0.063, 0.062, dark)
	var glass := finish(Color("#17619a"), 0.38, true)
	glass.emission_energy_multiplier = 0.45
	glass.roughness = 0.20
	var coating := finish(Color("#287e98"), 0.42)
	for stage in 3:
		var depth := 0.064 + stage * 0.002
		var radius := 0.059 - stage * 0.005
		link(optic, Vector3.FORWARD * depth, Vector3.FORWARD * (depth + 0.002), radius, radius, coating if stage != 1 else dark)
	oval(optic, Vector3.FORWARD * 0.069, Vector3(0.093, 0.093, 0.014), glass)
	pupil = oval(optic, Vector3.FORWARD * 0.076, Vector3(0.012, 0.012, 0.002), dark)
	for side: float in [-1, 1]:
		for y: float in [-1, 1]:
			var root := Vector3(side * 0.078, y * 0.063, 0.123)
			var end := Vector3(side * (0.164 if y > 0 else 0.138), y * 0.13, 0.33 if y > 0 else 0.267)
			link(self, root, root.lerp(end, 0.24), 0.016, 0.012, brass)
			link(self, root.lerp(end, 0.22), end, 0.005, 0.0025, steel)
			oval(self, end, Vector3.ONE * 0.012, light)
		var fin := Node3D.new()
		add_child(fin)
		fin.position = Vector3(side * 0.136, -0.044, 0.017)
		link(fin, Vector3.ZERO, Vector3(side * 0.046, -0.044, 0.038), 0.027, 0.016, dark)
		var vane := oval(fin, Vector3(side * 0.052, -0.060, 0.06), Vector3(0.032, 0.090, 0.153), ivory)
		vane.rotation.x = -0.49
		fins.append(fin)
	var mark := Label3D.new()
	mark.text = "ASDI   /   A"
	mark.pixel_size = 0.00045
	mark.font_size = 20
	mark.modulate = Color("#273b40")
	mark.outline_size = 0
	mark.position = Vector3(0.13, 0.055, -0.094)
	mark.rotation.y = 2.25
	add_child(mark)

func express(time: float, observing: bool, speed: float, delta: float, shake_time := -1.0) -> void:
	var scan := sin(time * 0.77)
	var yaw := scan * (0.27 if observing else 0.08)
	var shaking := shake_time >= 0.0 and shake_time < 0.9
	if shaking:
		yaw = sin(shake_time / 0.9 * TAU * 1.5) * sin(shake_time / 0.9 * PI) * 0.24
	optic.rotation.y = lerpf(optic.rotation.y, yaw, minf(1, delta * (12.0 if shaking else 3.0)))
	optic.rotation.x = lerpf(optic.rotation.x, -0.18 if observing else 0.0, minf(1, delta * 2))
	var aperture := 0.010 if observing else 0.014
	pupil.scale.x = lerpf(pupil.scale.x, aperture, minf(1, delta * 2))
	pupil.scale.y = pupil.scale.x
	for i in fins.size():
		fins[i].rotation.z = (-1 if i == 0 else 1) * (speed * 0.13 + scan * 0.035)
