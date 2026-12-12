class_name ProbeChassis
extends Node3D

const ServicePrint := preload("res://scripts/character/chassis_service_print.gd")
const LENS_COATING := preload("res://data/materials/chassis/coated_optic.svg")
const SHELL_RADII := Vector3(.181,.144,.168)

var optic := Node3D.new()
var lens: MeshInstance3D
var fins: Array[Node3D] = []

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

static func shell_point(angle: float, latitude: float) -> Vector3:
	return Vector3(sin(angle) * cos(latitude),sin(latitude),-cos(angle) * cos(latitude))

# Small rolled returns catch light around the opening and leave the dark
# vessel visible through the original service channels.
func shell_panel(start: float, end: float, mat: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const COLUMNS := [0.0,.025,.25,.5,.75,.975,1.0]
	const ROWS := [-1.25,-1.23,-.86,-.43,0.0,.43,.86,1.23,1.25]
	for row in ROWS.size()-1:
		for col in COLUMNS.size()-1:
			for corner: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.ONE, Vector2i.ZERO, Vector2i.ONE, Vector2i.DOWN]:
				var x := col + corner.x
				var y := row + corner.y
				var angle := lerpf(start, end, COLUMNS[x])
				var latitude: float = ROWS[y]
				var n := shell_point(angle, latitude)
				var normal := (n / SHELL_RADII).normalized()
				var point := n * SHELL_RADII
				if x == 0 or x == COLUMNS.size()-1:
					point -= normal * .0013
					normal += Vector3(cos(angle),0,sin(angle)) * (-.42 if x == 0 else .42)
				if y == 0 or y == ROWS.size()-1:
					point -= normal * .001
					normal += Vector3.UP * (-.25 if y == 0 else .25)
				surface.set_normal(normal.normalized())
				surface.set_uv(Vector2(angle/TAU, .5-latitude/PI))
				surface.add_vertex(point)
	surface.generate_tangents()
	part(self,surface.commit(),Vector3.ZERO,mat)

func panel_identity() -> void:
	# The dry transfer follows the same ellipsoid as the individual cheek
	# panels. Both ends sit within the front-right panel's gasket.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 3:
		for col in 6:
			for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var uv := Vector2((col+corner.x)/6.0,(row+corner.y)/3.0)
				var n := shell_point(lerpf(1.35,.89,uv.x),lerpf(.49,.215,uv.y))
				var normal := (n / SHELL_RADII).normalized()
				surface.set_normal(normal)
				surface.set_uv(uv)
				surface.add_vertex(n*SHELL_RADII + normal*.00055)
	var marking := part(self,surface.commit(),Vector3.ZERO,ServicePrint.ink(ServicePrint.Mark.AURORA))
	marking.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func protective_coating() -> void:
	# Project the annular coating directly onto the convex front face. Real
	# directional highlights still move over it as the gimbal turns.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 32
	const RINGS := 8
	for ring in RINGS:
		for i in SIDES:
			for corner: Vector2i in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.ZERO,Vector2i.ONE,Vector2i.DOWN]:
				var t := (ring + corner.y) * PI/(2.0*RINGS)
				var angle := TAU*(i+corner.x)/SIDES
				var circle := Vector2(cos(angle),sin(angle))*sin(t)
				var n := Vector3(circle.x,circle.y,-cos(t))
				var radii := Vector3(.0605,.0605,.0125)
				surface.set_normal((n/radii).normalized())
				surface.set_uv(Vector2(.5-.5*circle.x,.5-.5*circle.y))
				surface.add_vertex(n*radii + Vector3.FORWARD*.0625)
	var coating := StandardMaterial3D.new()
	coating.albedo_texture = LENS_COATING
	coating.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	coating.roughness = .19
	coating.metallic_specular = .56
	coating.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pane := part(optic,surface.commit(),Vector3.ZERO,coating)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _ready() -> void:
	var ivory := FacilityPalette.get_surface(&"cream")
	var pearl := FacilityPalette.get_surface(&"ivory")
	var dark := FacilityPalette.get_surface(&"graphite")
	var steel := FacilityPalette.get_surface(&"aluminum")
	var socket := FacilityPalette.get_surface(&"cast")
	var light := FacilityPalette.get_surface(&"cool_lamp")
	var gasket := FacilityPalette.get_surface(&"rubber")
	oval(self, Vector3.ZERO, Vector3(0.349, 0.276, 0.315), dark)
	for i in 8:
		shell_panel(i * TAU / 8 + 0.029, (i + 1) * TAU / 8 - 0.029, pearl if i in [2, 5] else ivory)
	optic.name = "OpticalGimbal"
	optic.position = Vector3(0, 0.012, -0.139)
	add_child(optic)
	link(optic, Vector3.ZERO, Vector3.FORWARD * 0.047, 0.089, 0.078, socket)
	link(optic, Vector3.FORWARD * 0.047, Vector3.FORWARD * 0.059, 0.077, 0.072, steel)
	link(optic, Vector3.FORWARD * 0.059, Vector3.FORWARD * 0.063, 0.066, 0.066, gasket)
	var retainer := TorusMesh.new()
	retainer.inner_radius = 0.061
	retainer.outer_radius = 0.070
	retainer.rings = 32
	retainer.ring_segments = 8
	var bezel := part(optic, retainer, Vector3.FORWARD * 0.064, steel)
	bezel.rotation.x = PI / 2
	for i in 4:
		var angle := PI * (0.25 + i * 0.5)
		var seat := Vector3(cos(angle), sin(angle), 0) * 0.074 + Vector3.FORWARD * 0.05
		link(optic, seat, seat + Vector3.FORWARD * 0.007, 0.0036, 0.0036, dark)
	# A broad convex window sits inside the retaining ring. Glancing light
	# follows its curved surface while the complete instrument pans and tilts.
	protective_coating()
	lens = oval(optic, Vector3.FORWARD * 0.062, Vector3(0.121, 0.121, 0.025), FacilityPalette.get_surface(&"sky_lens"))
	lens.name = "CoatedOpticalWindow"
	for side: float in [-1, 1]:
		for y: float in [-1, 1]:
			var root := Vector3(side * 0.078, y * 0.063, 0.123)
			var end := Vector3(side * (0.164 if y > 0 else 0.138), y * 0.13, 0.33 if y > 0 else 0.267)
			link(self, root, root.lerp(end, 0.24), 0.016, 0.012, socket)
			link(self, root.lerp(end, 0.21), root.lerp(end, 0.31), 0.011, 0.009, steel)
			link(self, root.lerp(end, 0.22), end, 0.005, 0.0025, steel)
			oval(self, end, Vector3.ONE * 0.012, light)
		var fin := Node3D.new()
		add_child(fin)
		fin.position = Vector3(side * 0.136, -0.044, 0.017)
		link(fin, Vector3.ZERO, Vector3(side * 0.046, -0.044, 0.038), 0.027, 0.016, dark)
		var vane := oval(fin, Vector3(side * 0.052, -0.060, 0.06), Vector3(0.032, 0.090, 0.153), ivory)
		vane.rotation.x = -0.49
		fins.append(fin)
	panel_identity()

func express(time: float, observing: bool, speed: float, delta: float, shake_time := -1.0, speaking := false) -> void:
	var scan := sin(time * 0.77)
	var yaw := scan * (0.27 if observing else 0.08)
	if speaking:
		yaw *= 0.55 # The optic steadies while speaking. Contact reaction still takes precedence.
	var shaking := shake_time >= 0.0 and shake_time < 0.9
	if shaking:
		yaw = sin(shake_time / 0.9 * TAU * 1.5) * sin(shake_time / 0.9 * PI) * 0.24
	optic.rotation.y = lerpf(optic.rotation.y, yaw, minf(1, delta * (12.0 if shaking else 3.0)))
	optic.rotation.x = lerpf(optic.rotation.x, -0.18 if observing else 0.0, minf(1, delta * 2))
	for i in fins.size():
		fins[i].rotation.z = (-1 if i == 0 else 1) * (speed * 0.13 + scan * 0.035)
