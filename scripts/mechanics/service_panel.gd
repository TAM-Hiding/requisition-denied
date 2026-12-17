class_name ServicePanel
extends Node3D

const CENTERS := [Vector3(-0.32, 0.32, 0.046), Vector3(0.32, -0.32, 0.046)]
const CONFIGURATIONS := ["Ordinary service", "Seized fastener", "Bent corner", "Combined", "Workshop wear"]
var configuration := 3
var bend := 0
var initial_bend := 0
var random := RandomNumberGenerator.new()
var bolts: Array[ServiceFastener] = []
var heads: Array[MeshInstance3D] = []
var studs: Array[MeshInstance3D] = []
# The triangular corner folds around this diagonal on the cover's front skin.
const CREASE := Vector3(-0.35, 0.36, 0.04)
const CREASE_AXIS := Vector3(0.70710678, 0.70710678, 0)
const HALF_CREASE := 0.07
const ROLL_WIDTH := 0.031
const SHEET_THICKNESS := 0.006
const MIN_STRIKES := 4
const MAX_STRIKES := 7
var roll := MeshInstance3D.new()
var roll_shape := CollisionShape3D.new()
var flange := MeshInstance3D.new()
var flange_shape := CollisionShape3D.new()

func build(facility: Node3D) -> void:
	for center: Vector3 in CENTERS:
		var head := MeshInstance3D.new()
		var hex := CylinderMesh.new()
		hex.radial_segments = 6
		hex.top_radius = 0.045
		hex.bottom_radius = 0.045
		hex.height = 0.027
		head.mesh = hex
		head.material_override = facility.material(Color("#b6a57c"))
		head.position = center
		head.rotation.x = PI / 2
		add_child(head)
		heads.append(head)
		var stud := MeshInstance3D.new()
		stud.mesh = hex
		stud.material_override = facility.material(Color("#544a40"))
		var panel := get_parent() as MechanicalComponent
		panel.installed_mount.add_child(stud)
		stud.global_transform = head.global_transform
		stud.scale = Vector3(0.52, 0.45, 0.52)
		studs.append(stud)
		var washer := MeshInstance3D.new()
		var plate := CylinderMesh.new()
		plate.top_radius = 0.055
		plate.bottom_radius = 0.055
		plate.height = 0.002
		washer.mesh = plate
		washer.material_override = facility.material(Color("#373e3e"))
		washer.position = center - Vector3(0, 0, 0.005)
		washer.rotation.x = PI / 2
		add_child(washer)
	build_sheet(facility)
	configure(3, random.randi_range(MIN_STRIKES, MAX_STRIKES))

## The fastened cover and its moving corner meet along one edge. Both collision
## hulls use the same vertices as the corresponding thin sheet-metal surfaces.
func build_sheet(facility: Node3D) -> void:
	var part := get_parent() as MechanicalComponent
	var face := part.get_node("Model").get_child(0) as MeshInstance3D
	var main_outline := PackedVector2Array([
		Vector2(-0.42, -0.43), Vector2(-0.42, 0.29), Vector2(-0.28, 0.43),
		Vector2(0.42, 0.43), Vector2(0.42, -0.43)])
	var main_shape := part.get_node("CollisionShape3D") as CollisionShape3D
	make_sheet(main_outline, face, main_shape)
	face.position.z = CREASE.z
	main_shape.position.z = CREASE.z
	# Two folds give the returned lip clearance above the head. The strip
	# and triangular tip keep their actual lengths as the hammer opens them.
	var a := Vector2(-HALF_CREASE, -HALF_CREASE)
	var b := Vector2(-HALF_CREASE, HALF_CREASE)
	var c := Vector2(HALF_CREASE, HALF_CREASE)
	var d := a + Vector2(0, ROLL_WIDTH)
	var e := c - Vector2(ROLL_WIDTH, 0)
	var scuffed: Material = facility.material(Color("#828882"))
	for segment: MeshInstance3D in [roll, flange]:
		var is_tip := segment == flange
		var collider := flange_shape if is_tip else roll_shape
		segment.name = "FoldedCorner" if is_tip else "CornerRadius"
		collider.name = String(segment.name) + "Collision"
		add_child(segment)
		part.add_child(collider)
		var outline := PackedVector2Array([d, b, e] if is_tip else [a, d, e, c])
		make_sheet(outline, segment, collider)
		segment.set_surface_override_material(0, face.material_override)
		segment.set_surface_override_material(1, scuffed)

func make_sheet(outline: PackedVector2Array, visual: MeshInstance3D, collider: CollisionShape3D) -> void:
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	for vertex in outline:
		front.append(Vector3(vertex.x, vertex.y, 0))
		back.append(Vector3(vertex.x, vertex.y, -SHEET_THICKNESS))
	var mesh := ArrayMesh.new()
	for underside in [false, true]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(1, front.size() - 1):
			if underside:
				add_triangle(surface, back[0], back[i + 1], back[i])
			else:
				add_triangle(surface, front[0], front[i], front[i + 1])
		if not underside:
			for i in front.size():
				var next := (i + 1) % front.size()
				add_triangle(surface, front[next], front[i], back[i])
				add_triangle(surface, front[next], back[i], back[next])
		surface.commit(mesh)
	visual.mesh = mesh
	var hull := ConvexPolygonShape3D.new()
	hull.points = front + back
	collider.shape = hull

func add_triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for vertex: Vector3 in [a, b, c]:
		surface.set_normal(normal)
		surface.add_vertex(vertex)

func configure(index: int, fixed_strikes := 0) -> void:
	configuration = index
	bolts.clear()
	for i in heads.size():
		var bolt := ServiceFastener.new()
		if index == 4:
			bolt.roll_condition(random, 0.35)
		elif i == 1 and index in [1, 3]:
			bolt.condition = ServiceFastener.Condition.SEIZED
		bolts.append(bolt)
	initial_bend = 0
	if index in [2, 3]:
		initial_bend = clampi(fixed_strikes, MIN_STRIKES, MAX_STRIKES) if fixed_strikes > 0 else (4 if index == 2 else 6)
	elif index == 4 and random.randf() < 0.5:
		initial_bend = random.randi_range(MIN_STRIKES, MAX_STRIKES)
	bend = initial_bend
	update_geometry()

func update_geometry() -> void:
	for i in heads.size():
		heads[i].visible = bolts[i].retains()
		studs[i].visible = bolts[i].condition == ServiceFastener.Condition.BROKEN
		heads[i].basis = Basis(Vector3.BACK, bolts[i].effort * 0.6) * Basis(Vector3.RIGHT, PI / 2)
	var angle := 0.0
	if initial_bend > 0:
		# The final return past the head releases the hardware. Earlier blows
		# progressively open the bend while the lip still covers the bolt.
		var starting_angle := lerpf(140, 160, inverse_lerp(MIN_STRIKES, MAX_STRIKES, initial_bend))
		angle = lerpf(102, starting_angle, float(bend - 1) / (initial_bend - 1)) if bend > 0 else 4.0
	var orientation := Basis(CREASE_AXIS, deg_to_rad(angle))
	if not flange.basis.is_equal_approx(orientation) or roll.position != CREASE:
		roll.transform = Transform3D(Basis(CREASE_AXIS, deg_to_rad(angle * 0.5)), CREASE)
		var join_point := Vector3(-ROLL_WIDTH * 0.5, ROLL_WIDTH * 0.5, 0)
		flange.transform = Transform3D(orientation, roll.transform * join_point - orientation * join_point)
		roll_shape.transform = roll.transform
		flange_shape.transform = flange.transform

func on_fold(point: Vector3) -> bool:
	# A small allowance at the crease accounts for the width of the hammer face.
	const TOLERANCE := 0.014
	for segment: MeshInstance3D in [roll, flange]:
		var local := segment.to_local(point)
		var across := local.y - local.x
		var low := ROLL_WIDTH if segment == flange else 0.0
		var high := HALF_CREASE * 2.0 if segment == flange else ROLL_WIDTH
		if absf(local.z) <= SHEET_THICKNESS + TOLERANCE and local.x >= -HALF_CREASE - TOLERANCE \
				and local.y <= HALF_CREASE + TOLERANCE and across >= low - TOLERANCE and across <= high + TOLERANCE:
			return true
	return false

func strike_corner(point: Vector3) -> bool:
	if bend <= 0 or not on_fold(point):
		return false
	bend -= 1
	update_geometry()
	return true

func hardware_at(point: Vector3) -> int:
	if bend > 0 and on_fold(point):
		return 0
	var local := to_local(point)
	if local.z < 0.031:
		return -1
	for i in bolts.size():
		if Vector2(local.x - CENTERS[i].x, local.y - CENTERS[i].y).length() <= 0.095:
			return i
	return -1

func retention_issue() -> String:
	for bolt in bolts:
		if bolt.retains():
			return "Remove the retaining bolts from the panel corners."
	return ""

func hint(i: int) -> String:
	if i < 0:
		return ""
	if i == 0 and bend > 0:
		return "Bent flange covers bolt · Strike corner with hammer"
	match bolts[i].condition:
		ServiceFastener.Condition.SEIZED: return "Seized bolt · Hold left mouse with wrench · Move mouse sideways or use arrows"
		ServiceFastener.Condition.BROKEN: return "Sheared bolt · Exposed stud"
		ServiceFastener.Condition.REMOVED: return "Empty bolt hole"
	return "Retaining bolt · Left-click to remove"

func take_bolt(i: int) -> String:
	if i == 0 and bend > 0 or bolts[i].condition not in [ServiceFastener.Condition.LOOSE, ServiceFastener.Condition.INTACT]:
		return hint(i)
	bolts[i].condition = ServiceFastener.Condition.REMOVED
	update_geometry()
	return "Bolt removed"

## Otis and powered jaws share engagement time, resistance, audio,
## geometry updates and the same irreversible failure transition.
func wrench_step(bolt: ServiceFastener, held: InteractableObject, point: Vector3, delta: float, correction: float) -> String:
	var travel := floori(bolt.effort * 12.0)
	var strain := floori(bolt.stress * 5.0)
	bolt.turn(delta,correction)
	if bolt.condition == ServiceFastener.Condition.SEIZED:
		if floori(bolt.effort * 12.0) > travel:
			FacilitySound.play(held,&"wrench_tick",0.64,point)
		elif floori(bolt.stress * 5.0) > strain:
			FacilitySound.play(held,&"wrench_creak",0.8,point)
	update_geometry()
	if bolt.condition == ServiceFastener.Condition.SEIZED: return ""
	var broken := bolt.condition == ServiceFastener.Condition.BROKEN
	FacilitySound.play(held,&"wrench_snap" if broken else &"wrench_release",1.0,point)
	return "Head snapped · Stud remains" if broken else "Bolt loosened"
