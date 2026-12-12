class_name IndustrialKit
extends RefCounted
## An industrial wall bay. Local +Z faces the room, Y is up, dimensions are metres.
## Each material and primitive gets a single instance batch with bounds local to the bay.
var mount := Node3D.new()
var batches: Dictionary = {}
var support: StaticBody3D
static var primitives: Dictionary = {}
static var sign_font: SystemFont

func _init(parent: Node3D, title: String, at: Vector3, yaw := 0.0) -> void:
	mount.name = title
	mount.position = at
	mount.rotation.y = yaw
	parent.add_child(mount)

func add_support() -> void:
	support = StaticBody3D.new()
	support.name = "ServiceStructure"
	support.collision_mask = 0
	support.set_meta(PhysicalContactSound.MATERIAL, &"steel")
	mount.add_child(support)

func collision_shape(shape: Shape3D, at: Vector3, rotation: Basis) -> void:
	var proxy := CollisionShape3D.new()
	proxy.shape = shape
	proxy.transform = Transform3D(rotation, at)
	support.add_child(proxy)

func solid_box(at: Vector3, size: Vector3, rotation := Basis.IDENTITY) -> void:
	if support != null:
		var shape := BoxShape3D.new()
		shape.size = size
		collision_shape(shape, at, rotation)

func part(shape: String, finish: String, pose: Transform3D) -> void:
	if not batches.has(shape):
		batches[shape] = {}
	if not batches[shape].has(finish):
		batches[shape][finish] = []
	batches[shape][finish].append(pose)

static func primitive(shape: String) -> Mesh:
	if primitives.has(shape):
		return primitives[shape]
	var mesh: Mesh
	match shape:
		"box", "louvre", "rung":
			mesh = BoxMesh.new()
		"blade":
			mesh = impeller_blade()
		"rim", "octagonal_rim":
			var rim := TorusMesh.new()
			rim.inner_radius = 0.77
			rim.outer_radius = 1.0
			rim.rings = 8 if shape == "octagonal_rim" else 20
			rim.ring_segments = 6
			mesh = rim
		_:
			var tube := CylinderMesh.new()
			tube.top_radius = 1
			tube.bottom_radius = 1
			tube.height = 1
			tube.rings = 0
			tube.radial_segments = {"hex": 6, "rivet": 6, "octagon": 8, "seal": 8, "conduit": 8, "pipe": 12}.get(shape, 16)
			# Conduits terminate in couplings or enclosures. Their internal end
			# faces would only overlap the next straight or elbow segment.
			tube.cap_top = shape != "conduit"
			tube.cap_bottom = shape != "conduit"
			mesh = tube
	primitives[shape] = mesh
	return mesh

## Swept fan paddle, with a pitched working face and a folded trailing edge.
static func impeller_blade() -> ArrayMesh:
	var outline := PackedVector3Array([
		Vector3(-0.09,0.19,0.045), Vector3(0.15,0.22,-0.06), Vector3(0.45,0.68,-0.09),
		Vector3(0.39,0.87,-0.075), Vector3(0.18,0.95,-0.015), Vector3(-0.13,0.73,0.095)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(0.17,0.57,0.014)
	var thickness := Vector3.BACK * 0.022
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var triangles := PackedVector3Array([center,b,a, center-thickness,a-thickness,b-thickness,
			a,b,b-thickness, a,b-thickness,a-thickness])
		for first in range(0, triangles.size(), 3):
			var direction := triangles[first+1]-triangles[first]
			var normal := (triangles[first+2]-triangles[first]).cross(direction).normalized()
			var along := Vector3.RIGHT.slide(normal).normalized() if absf(normal.x)<.9 else Vector3.UP.slide(normal).normalized()
			var across := normal.cross(along)
			for j in 3:
				var vertex := triangles[first+j]
				surface.set_uv(Vector2(vertex.dot(along),vertex.dot(across))/FacilityPalette.tile_metres("cream"))
				surface.set_normal(normal)
				surface.add_vertex(vertex)
	surface.generate_tangents()
	return surface.commit()

func finish() -> void:
	for shape: String in batches:
		for material_key: String in batches[shape]:
			var poses: Array = batches[shape][material_key]
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = primitive(shape)
			batch.instance_count = poses.size()
			for i in poses.size():
				batch.set_instance_transform(i, poses[i])
			var instance := MultiMeshInstance3D.new()
			instance.name = shape.capitalize() + "_" + material_key
			instance.multimesh = batch
			# Permanent service structures retain the same physical grain on
			# short fittings and on nonuniformly scaled twenty-metre pipe runs.
			instance.material_override = FacilityPalette.get_metric_surface(material_key) if support != null else FacilityPalette.get_surface(material_key)
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var detail_range: float = {"rivet": 11.0, "seal": 11.0, "conduit": 17.0, "louvre": 19.0, "rung": 18.0}.get(shape, 0.0)
			if detail_range > 0 and (shape != "rung" or support == null):
				instance.visibility_range_end = detail_range
				instance.visibility_range_end_margin = 1.0
			mount.add_child(instance)
	batches.clear()

func box(at: Vector3, size: Vector3, material_key: String, rotation := Basis.IDENTITY, shape := "box") -> void:
	part(shape, material_key, Transform3D(rotation * Basis.from_scale(size), at))

func pipe(a: Vector3, b: Vector3, radius: float, material_key: String, shape := "tube") -> void:
	var delta := b - a
	if delta.length_squared() < 0.000001:
		return
	var axis := Basis(Quaternion(Vector3.UP, delta.normalized()))
	if shape == "tube":
		shape = "conduit" if radius < 0.05 else ("pipe" if radius < 0.20 else "tube")
	var center := (a + b) / 2.0
	part(shape, material_key, Transform3D(axis * Basis.from_scale(Vector3(radius, delta.length(), radius)), center))
	if support != null and shape in ["pipe", "tube"]:
		var cylinder := CylinderShape3D.new()
		cylinder.radius = radius
		cylinder.height = delta.length()
		collision_shape(cylinder, center, axis)

func strut(a: Vector3, b: Vector3, breadth: float, depth: float, material_key: String) -> void:
	var travel := b - a
	var rotation := Basis(Quaternion(Vector3.UP, travel.normalized()))
	var size := Vector3(breadth, travel.length(), depth)
	box((a + b) / 2, size, material_key, rotation)
	solid_box((a + b) / 2, size, rotation)

## Continuous centerline, trimming each corner back to a swept elbow.
func route(points: Array[Vector3], radius: float, bend: float, material_key: String) -> void:
	var previous := points[0]
	for i in range(1, points.size() - 1):
		var corner := points[i]
		var incoming := previous.direction_to(corner)
		var outgoing := corner.direction_to(points[i + 1])
		var trim := minf(bend, minf(previous.distance_to(corner), corner.distance_to(points[i+1])) * 0.45)
		var start := corner - incoming * trim
		var end := corner + outgoing * trim
		pipe(previous, start, radius, material_key)
		previous = start
		for step in range(1, 6):
			var t := step / 5.0
			var next := start.lerp(corner, t).lerp(corner.lerp(end, t), t)
			var tangent := previous.direction_to(next)
			pipe(previous - tangent * radius * 0.10, next + tangent * radius * 0.10, radius, material_key)
			previous = next
	pipe(previous, points[-1], radius, material_key)

## Ring/flange normals follow the pipe centerline. Bolts sit on its outward face.
func flange(at: Vector3, normal: Vector3, radius: float, studs := false) -> void:
	var axis := normal.normalized()
	pipe(at - axis * 0.026, at + axis * 0.026, radius, "machined")
	pipe(at + axis * 0.026, at + axis * 0.035, radius * 0.92, "rubber", "seal")
	if studs:
		var frame := Basis(Quaternion(Vector3.UP, axis))
		for i in 6:
			var angle := TAU * i / 6
			var stud := at + frame * Vector3(cos(angle) * radius * 0.76, 0.032, sin(angle) * radius * 0.76)
			pipe(stud, stud + axis * 0.029, radius * 0.105, "graphite", "rivet")

func bracket(at: Vector3, reach: float) -> void:
	box(at + Vector3.BACK * 0.025, Vector3(0.135, 0.39, 0.05), "graphite")
	box(at + Vector3(0, 0.13, reach * 0.5), Vector3(0.09, 0.06, reach), "slate")
	solid_box(at + Vector3(0, 0.13, reach * 0.5), Vector3(0.09, 0.06, reach))
	strut(at + Vector3(0, -0.12, 0.035), at + Vector3(0, 0.10, reach * 0.82), 0.053, 0.045, "slate")

func conduit_tray(x0: float, x1: float, y: float, z: float) -> void:
	var middle := (x0 + x1) * 0.5
	for edge: float in [-0.20, 0.20]:
		box(Vector3(middle, y, z + edge), Vector3(x1 - x0, 0.115, 0.033), "slate")
		solid_box(Vector3(middle, y, z + edge), Vector3(x1 - x0, 0.115, 0.033))
	var spans := maxi(1, ceili((x1 - x0) / 0.46))
	for i in spans + 1:
		var x := lerpf(x0, x1, i / float(spans))
		box(Vector3(x, y - 0.043, z), Vector3(0.035, 0.032, 0.40), "machined", Basis.IDENTITY, "rung")
		solid_box(Vector3(x, y - 0.043, z), Vector3(0.035, 0.032, 0.40))
		if i % 5 == 0:
			bracket(Vector3(x, y - 0.22, 0.0), z + 0.225)
	for i in 3:
		pipe(Vector3(x0, y + 0.012, z - 0.09 + i * 0.085), Vector3(x1, y + 0.012, z - 0.09 + i * 0.085), 0.032, "rubber")

func wheel(at: Vector3, radius: float) -> void:
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	part("rim", "red", Transform3D(face * Basis.from_scale(Vector3.ONE * radius), at))
	for i in 3:
		var angle := TAU * i / 3.0
		pipe(at, at + Vector3(cos(angle), sin(angle), 0) * radius * 0.88, radius * 0.065, "red")
	pipe(at - Vector3.BACK * 0.025, at + Vector3.BACK * 0.030, radius * 0.20, "machined", "hex")

func valve(at: Vector3, bore: float) -> void:
	pipe(at - Vector3.RIGHT * bore * 1.5, at + Vector3.RIGHT * bore * 1.5, bore * 1.4, "cast")
	for signum: float in [-1, 1]:
		flange(at + Vector3.RIGHT * bore * 1.6 * signum, Vector3.RIGHT * signum, bore * 1.65)
	pipe(at, at + Vector3.BACK * bore * 1.8, bore * 0.62, "cast")
	pipe(at + Vector3.BACK * bore * 1.75, at + Vector3.BACK * bore * 2.6, bore * 0.27, "machined")
	wheel(at + Vector3.BACK * bore * 2.65, bore * 1.65)

func fasten_plate(at: Vector3, width: float, height: float) -> void:
	for side: float in [-1,1]:
		for level: float in [-1,1]:
			var stud := at + Vector3(side * width * 0.5, level * height * 0.5, 0)
			pipe(stud, stud + Vector3.BACK * 0.012, minf(0.018, height * 0.15), "machined", "rivet")

func panel_box(at: Vector3, size: Vector2, finish_key: String, machine := &"") -> void:
	box(at + Vector3.BACK * 0.092, Vector3(size.x, size.y, 0.184), "graphite")
	solid_box(at + Vector3.BACK * 0.1075, Vector3(size.x, size.y, 0.215))
	box(at + Vector3.BACK * 0.196, Vector3(size.x - 0.032, size.y - 0.035, 0.038), finish_key)
	for y in [-0.31, 0.31]:
		pipe(at + Vector3(-size.x * 0.48, y * size.y - 0.045, 0.20), at + Vector3(-size.x * 0.48, y * size.y + 0.045, 0.20), 0.017, "machined")
	if machine != &"":
		var control := PlantSwitch.new()
		control.name = "Disconnect"
		mount.add_child(control)
		control.position = at + Vector3(0.06, -0.04, 0.225)
		control.build(machine)
	else:
		box(at + Vector3(size.x * 0.33, -0.048, 0.236), Vector3(0.028,0.115,0.043), "graphite")
		for i in 3:
			box(at + Vector3(-size.x * 0.20 + i * 0.055, size.y * 0.30, 0.22), Vector3(0.035,0.03,0.014), "plastic")

	# Sheet-metal service doors have recessed instrument apertures, a folded
	# sill and captive lid screws, all inside the existing support envelope.
	var trim := MachineSkin.new()
	trim.block(Vector3(0,-size.y*0.456,0.216),Vector3(size.x*0.86,0.010,0.008),&"slate")
	for side: float in [-1,1]:
		for level: float in [-1,1]:
			var screw := Vector3(size.x*0.423*side,size.y*0.438*level,0.215)
			trim.tube(screw,screw+Vector3.BACK*0.007,0.010,&"machined",8)
	if machine == &"":
		# Unlit moving-iron ammeter window. The disconnects use their real
		# status lights and levers in this same face area instead.
		var face := Vector3(-size.x*0.13,size.y*0.093,0.218)
		trim.casting(face,Vector3(size.x*0.44,size.y*0.177,0.020),&"graphite",0.008)
		trim.block(face+Vector3.BACK*0.012,Vector3(size.x*0.36,size.y*0.127,0.005),&"ivory")
		var pivot := face + Vector3(0,-size.y*0.040,0.016)
		for i in 9:
			var theta := -0.89 + i*0.2225
			var ray := Vector3(sin(theta),cos(theta),0)
			trim.tube(pivot+ray*size.y*0.079,pivot+ray*size.y*0.092,0.002,&"cast",6)
		trim.tube(pivot,pivot+Vector3(-size.y*0.043,size.y*0.064,0),0.003,&"graphite",6)
	else:
		for row in 3:
			trim.block(Vector3(-size.x*0.29,size.y*0.01-row*0.025,0.218),Vector3(size.x*0.18,0.009,0.007),&"graphite")
	trim.fit(mount,"EnclosurePressings").position = at

func grille(at: Vector3, size: Vector2, finish_key := "slate") -> void:
	box(at, Vector3(size.x, size.y, 0.10), finish_key)
	solid_box(at + Vector3.BACK * 0.065, Vector3(size.x, size.y, 0.23))
	box(at + Vector3.BACK * 0.060, Vector3(size.x - 0.12,size.y - 0.12,0.04), "graphite")
	var count := maxi(3, int(size.y / 0.13))
	for i in count:
		var y := (float(i) + 0.5) / count - 0.5
		box(at + Vector3(0, y * (size.y - 0.14), 0.105), Vector3(size.x - 0.15,0.065,0.09), finish_key, Basis(Vector3.RIGHT, -0.40), "louvre")
	fasten_plate(at + Vector3.BACK * 0.053, size.x - 0.07, size.y - 0.065)

func pump(at: Vector3) -> void:
	# Foot-mounted TEFC motor, exposed coupling guard and volute casing.
	for x in [-0.73, 0.45]:
		bracket(Vector3(at.x + x, at.y - 0.48, 0), at.z + 0.24)
	box(at + Vector3(0,-0.29,0), Vector3(1.82,0.07,0.53), "slate")
	solid_box(at + Vector3(0,-0.29,0), Vector3(1.82,0.07,0.53))
	for x in [-0.72,-0.25,0.48]:
		box(at + Vector3(x,-0.21,0), Vector3(0.11,0.14,0.41), "cast")
	var motor := IndustrialKit.new(mount, "PumpMotor", at)
	if support != null:
		motor.add_support()
	motor.pipe(Vector3(-0.91,0,0), Vector3(-0.16,0,0), 0.22, "teal")
	for i in 12:
		var angle := i * TAU / 12.0
		var ridge := Vector3(0,cos(angle),sin(angle)) * 0.219
		motor.pipe(Vector3(-0.80,0,0) + ridge, Vector3(-0.24,0,0) + ridge, 0.020,"teal")
	motor.flange(Vector3(-0.87,0,0), Vector3.LEFT, 0.227)
	motor.box(Vector3(-0.56,0.245,0), Vector3(0.24,0.12,0.20), "graphite")
	# TEFC end bell, terminal box lid, lifting lug, fan intake and gland.
	# All these pressings follow the original moving motor node.
	var detail := MachineSkin.new()
	detail.casting(Vector3(-0.56,0.314,0),Vector3(0.256,0.026,0.220),&"teal",0.022)
	detail.tube(Vector3(-0.43,0.255,0.008),Vector3(-0.377,0.255,0.008),0.038,&"machined",6)
	detail.tube(Vector3(-0.72,0.226,-0.012),Vector3(-0.72,0.226,0.012),0.050,&"cast",20,0.027)
	detail.tube(Vector3(-0.924,0,0),Vector3(-0.895,0,0),0.201,&"graphite",32)
	for i in 3:
		var radius := 0.062 + i * 0.054
		detail.tube(Vector3(-0.928,0,0),Vector3(-0.924,0,0),radius,&"slate",32,radius-0.009)
	for i in 6:
		var ray := Vector3(0,cos(i*TAU/6),sin(i*TAU/6))
		detail.tube(Vector3(-0.931,0,0)+ray*0.037,Vector3(-0.931,0,0)+ray*0.185,0.006,&"slate",6)
	detail.fit(motor.mount,"MotorEndBell")
	motor.finish()
	pipe(at + Vector3(-0.16,0,0), at + Vector3(0.29,0,0), 0.11, "yellow")
	pipe(at + Vector3(0.26,0,0), at + Vector3(0.60,0,0), 0.26, "cast")
	flange(at + Vector3(0.61,0,0), Vector3.RIGHT, 0.20, true)

	# The split volute has its own joint and fasteners. Guard bands visually
	# distinguish the coupling cover from the shaft and outlet pressure casing.
	var casing := MachineSkin.new()
	for x: float in [-0.12,0.22]:
		casing.tube(Vector3(x,0,0),Vector3(x+0.022,0,0),0.118,&"graphite",24)
	casing.tube(Vector3(0.501,0,0),Vector3(0.524,0,0),0.276,&"slate",32)
	for i in 8:
		var ray := Vector3(0,cos(TAU*i/8),sin(TAU*i/8))
		var stud := Vector3(0.524,0,0)+ray*0.256
		casing.tube(stud,stud+Vector3.RIGHT*0.018,0.018,&"machined",6)
	# Pressure gauge bracket, bezel, paper dial and broad single pointer.
	casing.tube(Vector3(0.463,0.185,0.144),Vector3(0.463,0.32,0.144),0.015,&"machined",10)
	var gauge := Vector3(0.463,0.368,0.144)
	casing.tube(gauge,gauge+Vector3.BACK*0.035,0.074,&"graphite",28)
	casing.tube(gauge+Vector3.BACK*0.036,gauge+Vector3.BACK*0.040,0.064,&"ivory",28)
	for i in 9:
		var t := -2.31 + i * 0.578
		var direction := Vector3(sin(t),cos(t),0)
		var tick := gauge+direction*0.051+Vector3.BACK*0.041
		casing.tube(tick,tick+direction*0.008,0.002,&"cast",6)
	casing.tube(gauge+Vector3.BACK*0.043,gauge+Vector3(0.027,0.028,0.043),0.003,&"red",6)
	casing.fit(mount,"VoluteJointAndGauge").position = at

static func blade_pose(index: int, radius: float) -> Transform3D:
	var basis := Basis(Vector3.BACK, TAU * index / 7.0 + 0.16) * Basis.from_scale(Vector3.ONE * radius)
	return Transform3D(basis, Vector3.ZERO)

func extractor(at: Vector3, radius: float) -> void:
	var front := Vector3.BACK
	var axis := Basis(Vector3.RIGHT, PI * 0.5)
	# A dark intake throat sits behind individually pitched rotor blades.
	pipe(at - front * 0.08, at + front * 0.07, radius * 1.13, "graphite", "octagon")
	pipe(at + front * 0.07, at + front * 0.115, radius * 1.05, "rubber")
	var ring_scale := Basis.from_scale(Vector3(radius * 1.16, radius * 0.45, radius * 1.16))
	part("octagonal_rim","slate", Transform3D(axis * ring_scale,at + front * 0.15))
	var inner_scale := Basis.from_scale(Vector3(radius * 1.02,radius * 0.30,radius * 1.02))
	part("rim","cast",Transform3D(axis * inner_scale,at + front * 0.16))
	var rotor := IndustrialKit.new(mount, "ExtractorRotor", at + front * 0.28)
	rotor.mount.set_meta(&"rotor_radius", radius)
	for i in 7:
		rotor.part("blade", "cream", blade_pose(i, radius))
	rotor.finish()
	for i in 8:
		var angle := TAU * (i + 0.5) / 8.0
		var radial := Vector3(cos(angle),sin(angle),0)
		var bolt := at + radial * radius * 1.005 + front * 0.24
		pipe(bolt,bolt + front * 0.038,radius * 0.029,"graphite","hex")
		if i % 2 == 0:
			strut(at + radial * radius * 0.16 + front * 0.41, at + radial * radius * 0.86 + front * 0.39,radius * 0.036,0.067,"slate")
	pipe(at + front * 0.20,at + front * 0.46,radius * 0.22,"teal")
	pipe(at + front * 0.46,at + front * 0.50,radius * 0.105,"cast","hex")

func lettering(caption: String, at: Vector3, width: float, height: float, ink: Color, tilt := 0.0) -> Label3D:
	if sign_font == null:
		sign_font = SystemFont.new()
		sign_font.font_names = PackedStringArray(["Barlow Condensed", "Liberation Sans Narrow", "DejaVu Sans"])
		sign_font.font_weight = 700
	var label := Label3D.new()
	label.font = sign_font
	label.font_size = 64
	var advance := sign_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 64)
	label.pixel_size = minf(width / maxf(1, advance.x), height / 64.0)
	label.text = caption
	label.shaded = true
	label.double_sided = false
	label.outline_size = 0
	label.modulate = ink
	label.position = at
	label.rotation.x = tilt
	mount.add_child(label)
	return label

func enamel(at: Vector3, size: Vector2, title: String, code := "") -> void:
	box(at, Vector3(size.x, size.y, 0.048), "ivory")
	var face := at + Vector3.BACK * 0.024
	var ink := Color("#263635")
	if code.is_empty():
		lettering(title, face + Vector3.BACK * 0.0012, size.x * 0.86, size.y * 0.54, ink)
	else:
		var tab := size.x * 0.21
		var center := face + Vector3(-(size.x - tab) * 0.5 + 0.001, 0, 0)
		box(center + Vector3.BACK * 0.0006, Vector3(tab - 0.002, size.y - 0.002, 0.0012), "teal")
		lettering(code, center + Vector3.BACK * 0.0024, tab * 0.79, size.y * 0.77, Color("#f0e8cd"))
		lettering(title, face + Vector3(tab * 0.5, 0, 0.0012), (size.x - tab) * 0.89, size.y * 0.46, ink)
	fasten_plate(face, size.x - 0.075, size.y - 0.06)
