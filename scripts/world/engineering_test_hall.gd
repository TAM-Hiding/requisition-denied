extends Node3D
## Hall-local coordinates: floor datum y=0, personnel entry z=0, rear at +Z.
const WALL_THICKNESS := 0.24
const CHAMBER_HALF_WIDTH := 6.2
const CHAMBER_WALL_HEIGHT := 4.0
const STAIR_WIDTH := 1.8
const GUARD_HEIGHT := 1.10
const STAIR_STEPS := 20
const BAYS := 4
const STORAGE_DOOR_A := Vector3(-9.0, 0.0, 2.75)
const STORAGE_DOOR_B := Vector3(7.0, 0.0, 24.25)
const STORAGE_DOOR_WIDTH := 1.06
const STORAGE_DOOR_HEIGHT := 2.18
const STORAGE_CELL_SIZE := Vector3(4.0, 2.80, 5.0)

@export var width := 18.288
@export var depth := 24.384
@export var ceiling_height := 11.35
@export var deck_height := 3.35
@export var deck_depth := 5.384
@export var stair_run := 6.4
## Offsets from the right wall keep the stair and rail slot aligned on resize.
@export var stair_center_inset := 1.994

var storage_bounds: Array[AABB] = []

var concrete := FacilityPalette.architecture("concrete", true)
var wall := FacilityPalette.architecture("concrete_light", true)
var dado := FacilityPalette.architecture("teal")
var roof := FacilityPalette.architecture("slate")
var steel := FacilityPalette.architecture("graphite")
var flange := FacilityPalette.architecture("cast")
var primer := FacilityPalette.architecture("olive")
var rail := FacilityPalette.get_surface("machined")
var amber := FacilityPalette.get_surface("yellow")
var fixture := FacilityPalette.get_surface("cool_lamp")
var shadow_line := FacilityPalette.architecture("slate")

@onready var half_width := width * 0.5
@onready var deck_front := depth - deck_depth
@onready var stair_x := half_width - stair_center_inset
@onready var stair_start := deck_front - stair_run

func _ready() -> void:
	build_shell()
	build_steelwork()
	build_mezzanine()
	build_lighting()
	build_markings()
	build_storage_cells()
	HallRenderBatches.install(self)
	HallEnvelope.install(self)
	var lab := preload("res://scripts/world/motion_lab.gd").new()
	lab.name = "MotionLab"
	add_child(lab)

func build_shell() -> void:
	# A thin, hall-sized box can return the underside for a loaded sole.
	# Give Jolt room for its convex margin below the unchanged y=0 datum.
	# Keep one finite shape without tile edges or a second support plane.
	const SLAB_DEPTH := 0.90
	var slab := box($Shell, "SlabCollider", Vector3(width, SLAB_DEPTH, depth), Vector3(0, -0.15, depth / 2), null, true)
	# The body origin is a v1 save anchor (0,-150,12192). Offset only
	# the child shape so existing local fastener coordinates still resolve.
	var slab_shape := slab.get_child(0) as CollisionShape3D
	slab_shape.position.y = -SLAB_DEPTH / 2.0 - slab.position.y
	slab.set_meta(&"layout_support", true)
	slab.set_meta(PhysicalContactSound.MATERIAL, &"concrete")
	for index in BAYS:
		var bay_depth := depth / BAYS
		var z := (index + 0.5) * bay_depth
		box($Shell, "ConcreteBay", Vector3(width, 0.16, bay_depth - 0.025), Vector3(0, -0.08, z), concrete)
		if index > 0:
			box($Shell, "ControlJoint", Vector3(width, 0.012, 0.025), Vector3(0, -0.010, z - bay_depth / 2), shadow_line)
	for side in [-1.0, 1.0]:
		var x: float = side * (half_width + WALL_THICKNESS / 2)
		var dado_x: float = side * (half_width - 0.01)
		if side < 0.0:
			build_storage_portal_wall("SideWall", true, x, 0.0, depth, STORAGE_DOOR_A.z)
			var opening_start := STORAGE_DOOR_A.z - STORAGE_DOOR_WIDTH / 2
			var opening_end := STORAGE_DOOR_A.z + STORAGE_DOOR_WIDTH / 2
			box($Shell, "ConcreteDado", Vector3(0.025, 1.25, opening_start),
				Vector3(dado_x, 0.625, opening_start / 2), dado)
			box($Shell, "ConcreteDado", Vector3(0.025, 1.25, depth - opening_end),
				Vector3(dado_x, 0.625, (depth + opening_end) / 2), dado)
		else:
			box($Shell, "SideWall", Vector3(WALL_THICKNESS, ceiling_height, depth),
				Vector3(x, ceiling_height / 2, depth / 2), wall, true)
			box($Shell, "ConcreteDado", Vector3(0.025, 1.25, depth), Vector3(dado_x, 0.625, depth / 2), dado)
		for index in range(1, BAYS * 2):
			# Thin formwork joints remain visual so the collision wall stays planar.
			var seam_z := depth * index / (BAYS * 2)
			var seam_bottom := 1.26
			if side < 0.0 and absf(seam_z - STORAGE_DOOR_A.z) < STORAGE_DOOR_WIDTH / 2 + 0.012:
				seam_bottom = STORAGE_DOOR_HEIGHT
			box($Shell, "WallFormJoint", Vector3(0.008, ceiling_height - seam_bottom, 0.023),
				Vector3(side * (half_width - 0.006), (ceiling_height + seam_bottom) / 2, seam_z), shadow_line)
		var wing := half_width - CHAMBER_HALF_WIDTH + WALL_THICKNESS
		box($Shell, "EntranceWing", Vector3(wing, ceiling_height, WALL_THICKNESS),
			Vector3(side * (CHAMBER_HALF_WIDTH + wing / 2), ceiling_height / 2, -WALL_THICKNESS / 2), wall, true)
	build_storage_portal_wall("RearWall", false, depth + WALL_THICKNESS / 2,
		-half_width - WALL_THICKNESS, half_width + WALL_THICKNESS, STORAGE_DOOR_B.x)
	var upper_bottom := CHAMBER_WALL_HEIGHT - 0.03
	var upper := ceiling_height - upper_bottom
	# Stand off the chamber roof face so its upper slab cannot z-fight with the wall.
	box($Shell, "EntranceUpperWall", Vector3(CHAMBER_HALF_WIDTH * 2, upper, WALL_THICKNESS),
		Vector3(0, upper_bottom + upper / 2, 0.02 - WALL_THICKNESS / 2), wall, true)
	box($Shell, "RoofDeck", Vector3(width + 2 * WALL_THICKNESS, 0.30, depth),
		Vector3(0, ceiling_height + 0.15, depth / 2), roof, true)

func build_storage_portal_wall(title: String, along_z: bool, plane: float,
		start: float, end: float, door: float) -> void:
	var opening_start := door - STORAGE_DOOR_WIDTH / 2
	var opening_end := door + STORAGE_DOOR_WIDTH / 2
	wall_piece(title, along_z, plane, start, opening_start, 0.0)
	wall_piece(title + "Far", along_z, plane, opening_end, end, 0.0)
	wall_piece(title + "Header", along_z, plane, opening_start, opening_end, STORAGE_DOOR_HEIGHT)

func wall_piece(title: String, along_z: bool, plane: float, start: float, end: float, base: float) -> void:
	var length := end - start
	var height := ceiling_height - base
	var middle := (start + end) / 2
	var y := (base + ceiling_height) / 2
	var size := Vector3(WALL_THICKNESS, height, length) if along_z else Vector3(length, height, WALL_THICKNESS)
	var at := Vector3(plane, y, middle) if along_z else Vector3(middle, y, plane)
	box($Shell, title, size, at, wall, true)

func build_storage_cells() -> void:
	var cells := Node3D.new()
	cells.name = "StorageCells"
	add_child(cells)
	build_storage_cell(cells, "A", STORAGE_DOOR_A, -PI / 2, half_width + STORAGE_DOOR_A.x, STORAGE_CELL_SIZE)
	build_storage_cell(cells, "B", STORAGE_DOOR_B, 0.0, depth - STORAGE_DOOR_B.z, STORAGE_CELL_SIZE)

func build_storage_cell(parent: Node3D, letter: String, door: Vector3, yaw: float,
		inside_face: float, clear_size: Vector3) -> void:
	var cell := Node3D.new()
	cell.name = "StorageCell" + letter
	cell.position = door
	cell.rotation.y = yaw
	parent.add_child(cell)
	# The cell's +Z axis points away from the hall. The existing wall forms
	# its front; its floor starts at the hall slab edge, through the opening.
	var outside_face := inside_face + WALL_THICKNESS
	# Only the clear opening connects the slab to the full cell interior.
	# Both cell frames are axis-aligned in the Hall. Match its 100 mm floor
	# allowance and overlap the two volumes by 1 mm at the far jamb.
	storage_bounds.append(cell.transform * AABB(
		Vector3(-STORAGE_DOOR_WIDTH / 2, -0.1, 0),
		Vector3(STORAGE_DOOR_WIDTH, STORAGE_DOOR_HEIGHT + 0.1, outside_face + 0.001)))
	storage_bounds.append(cell.transform * AABB(
		Vector3(-clear_size.x / 2, -0.1, outside_face), clear_size + Vector3.UP * 0.1))
	var outside_back := outside_face + clear_size.z + WALL_THICKNESS
	var outside_width := clear_size.x + WALL_THICKNESS * 2
	box(cell, "CellFloor", Vector3(outside_width, 0.30, outside_back - inside_face),
		Vector3(0, -0.15, (inside_face + outside_back) / 2), concrete, true)
	for side: float in [-1.0, 1.0]:
		var x := side * (clear_size.x + WALL_THICKNESS) / 2
		box(cell, "CellSideWall", Vector3(WALL_THICKNESS, clear_size.y, clear_size.z),
			Vector3(x, clear_size.y / 2, outside_face + clear_size.z / 2), wall, true)
	box(cell, "CellBackWall", Vector3(outside_width, clear_size.y, WALL_THICKNESS),
		Vector3(0, clear_size.y / 2, outside_back - WALL_THICKNESS / 2), wall, true)
	box(cell, "CellCeiling", Vector3(outside_width, 0.22, outside_back - outside_face),
		Vector3(0, clear_size.y + 0.11, (outside_face + outside_back) / 2), roof, true)
	var opening_center := (inside_face + outside_face) / 2
	PersonnelFrame.build(cell, Vector3(0, 0, opening_center), STORAGE_DOOR_WIDTH, STORAGE_DOOR_HEIGHT,
		0.07, WALL_THICKNESS + 0.035, steel)
	box(cell, "ThresholdPaint", Vector3(STORAGE_DOOR_WIDTH, 0.004, WALL_THICKNESS),
		Vector3(0, 0.002, opening_center), amber)
	var sign_at := door + Basis(Vector3.UP, yaw) * Vector3(0, STORAGE_DOOR_HEIGHT + 0.20, inside_face - 0.027)
	placard("StorageCell" + letter + "Sign", "STORAGE   /   " + letter, sign_at, yaw + PI, 1.0)
	for fraction in [0.27, 0.70]:
		light_fixture(Vector3(0, clear_size.y - 0.11, outside_face + clear_size.z * fraction),
			Vector2(1.26, 0.22), 6.2, 1.65, false, cell)

func build_steelwork() -> void:
	# Five portal frames, with wall-side runway girders and secondary roof purlins.
	for index in BAYS + 1:
		var z := clampf(depth * index / BAYS, 0.24, depth - 0.24)
		for side in [-1.0, 1.0]:
			var x: float = side * (half_width - 0.22)
			box($Steelwork, "PortalColumn", Vector3(0.42, ceiling_height, 0.38), Vector3(x, ceiling_height / 2, z), steel, true)
			box($Steelwork, "BaseShoe", Vector3(0.60, 0.13, 0.62), Vector3(x, 0.065, z), flange, true)
			box($Steelwork, "GirderSeat", Vector3(0.73, 0.24, 0.42), Vector3(side * (half_width - 0.37), ceiling_height - 3.52, z), flange)
		var beam_y := ceiling_height - 0.45
		ibeam($Steelwork, "PortalGirder", Vector3(-half_width, beam_y, z),
			Vector3(half_width, beam_y, z), 0.47, 0.32)
	for side in [-1.0, 1.0]:
		var x: float = side * (half_width - 0.45)
		var y := ceiling_height - 3.25
		ibeam($Steelwork, "RunwayGirder", Vector3(x, y, 0.18), Vector3(x, y, depth - 0.18), 0.44, 0.26)
		box($Steelwork, "RunwayPrimerPlate", Vector3(0.035, 0.31, depth - 0.38),
			Vector3(x - side * 0.053, y, depth / 2), primer)
	for index in range(1, BAYS * 3):
		if index % 3 != 0:
			var z := depth * index / (BAYS * 3)
			var y := ceiling_height - 0.094
			span($Steelwork, "RoofPanelSupport", Vector3(-half_width, y, z),
				Vector3(half_width, y, z), 0.075, 0.07, flange, true)
	for index in range(1, 10):
		var x := lerpf(-half_width, half_width, index / 10.0)
		var y := ceiling_height - 0.16
		ibeam($Steelwork, "RoofPurlin", Vector3(x, y, 0), Vector3(x, y, depth), 0.14, 0.11)

func build_mezzanine() -> void:
	var deck_width := width
	var deck := box($Mezzanine, "Deck", Vector3(deck_width, 0.22, deck_depth),
		Vector3(0, deck_height - 0.11, deck_front + deck_depth / 2), dado, true)
	deck.set_meta(&"layout_support", true)
	ibeam($Mezzanine, "DeckFrontBeam", Vector3(-half_width, deck_height - 0.36, deck_front + 0.22),
		Vector3(half_width, deck_height - 0.36, deck_front + 0.22), 0.34, 0.27)
	for index in range(1, 12):
		var x := lerpf(-half_width, half_width, index / 12.0)
		ibeam($Mezzanine, "DeckJoist", Vector3(x, deck_height - 0.29, deck_front + 0.23),
			Vector3(x, deck_height - 0.29, depth - 0.06), 0.22, 0.13)
	for fraction in [-0.93, -0.36, 0.36, 0.95]:
		var at := Vector3(half_width * fraction, 0, deck_front + 0.48)
		box($Mezzanine, "DeckSupport", Vector3(0.26, deck_height - 0.20, 0.26),
			at + Vector3.UP * (deck_height - 0.20) / 2, steel, true)
		box($Mezzanine, "DeckSupportFoot", Vector3(0.48, 0.09, 0.48), at + Vector3.UP * 0.045, flange, true)

	var left := stair_x - STAIR_WIDTH / 2
	var right := stair_x + STAIR_WIDTH / 2
	# The gap in the deck rail is the full clear stair width.
	guardrail("DeckRail", Vector3(-half_width, deck_height, deck_front),
		Vector3(left, deck_height, deck_front))
	guardrail("DeckRailEnd", Vector3(right, deck_height, deck_front),
		Vector3(half_width, deck_height, deck_front))

	var rise := deck_height / STAIR_STEPS
	var run := stair_run / STAIR_STEPS
	for index in STAIR_STEPS:
		var y := (index + 1) * rise
		var z := stair_start + (index + 0.5) * run
		box($Mezzanine, "StairTread", Vector3(STAIR_WIDTH, 0.07, run), Vector3(stair_x, y - 0.035, z), flange)
		box($Mezzanine, "StairRiser", Vector3(STAIR_WIDTH, rise, 0.022),
			Vector3(stair_x, y - rise / 2, z - run / 2 + 0.011), steel)
		box($Mezzanine, "StairNosing", Vector3(STAIR_WIDTH, 0.008, 0.045),
			Vector3(stair_x, y + 0.004, z - run / 2 + 0.024), amber)
	# Use a smooth walking surface through the tread centers, with a
	# half-tread lead-in and a flat finish continuous with the landing.
	stair_collision(left, right, run / 2)
	for x in [left, right]:
		var start := Vector3(x, 0, stair_start)
		var end := Vector3(x, deck_height, deck_front)
		ibeam($Mezzanine, "StairStringer", start - Vector3.UP * 0.16, end - Vector3.UP * 0.16, 0.24, 0.14)
		guardrail("StairRail", start, end)

func stair_collision(left: float, right: float, half_tread: float) -> void:
	var body := StaticBody3D.new()
	body.name = "StairWalkingSurface"
	# Open-backed, independently supported steel treads ring under load.
	body.set_meta(PhysicalContactSound.MATERIAL, &"grate")
	$Mezzanine.add_child(body)
	var shape := ConvexPolygonShape3D.new()
	var corners := PackedVector3Array()
	for x in [left, right]:
		corners.append(Vector3(x, 0, stair_start - half_tread))
		corners.append(Vector3(x, deck_height, deck_front - half_tread))
		corners.append(Vector3(x, deck_height, deck_front))
		corners.append(Vector3(x, deck_height - 0.25, deck_front))
		corners.append(Vector3(x, -0.25, stair_start - half_tread))
	shape.points = corners
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)

func guardrail(title: String, start: Vector3, end: Vector3) -> void:
	# Preserve the fixed anchor datum and local basis used by checkpointed
	# fasteners. Only the steel members occupy space, including on the stairs.
	var guard := StaticBody3D.new()
	guard.name = "GuardCollision"
	guard.position = (start + end) * 0.5 + Vector3.UP * GUARD_HEIGHT * 0.5
	guard.basis = Basis.looking_at(start - end, Vector3.UP)
	$Mezzanine.add_child(guard, true)
	guard.add_to_group(&"open_guardrail")
	var count := maxi(1, ceili(start.distance_to(end) / 1.85))
	for index in count + 1:
		var at := start.lerp(end, float(index) / count)
		var size := Vector3(0.065, GUARD_HEIGHT, 0.065)
		var post := box($Mezzanine, "RailPost", size, at + Vector3.UP * GUARD_HEIGHT / 2, rail)
		add_box_collider(guard, size, guard.transform.affine_inverse() * post.transform)
	for height in [0.12, 0.57, GUARD_HEIGHT]:
		var lift := Vector3.UP * float(height)
		var bar := span($Mezzanine, title, start + lift, end + lift, 0.06, 0.08, rail)
		add_box_collider(guard, Vector3(0.08, 0.06, start.distance_to(end)), guard.transform.affine_inverse() * bar.transform)

func build_lighting() -> void:
	for index in BAYS:
		var z := (index + 0.5) * depth / BAYS
		for fraction in [-0.64, 0.0, 0.64]:
			var x: float = half_width * fraction
			var at := Vector3(x, ceiling_height - 1.10, z)
			box($Lighting, "HighBayHanger", Vector3(0.05, 1.0, 0.05), at + Vector3.UP * 0.55, steel)
			light_fixture(at, Vector2(1.46, 0.54), 13.5, 3.6, fraction == 0.0)
	for fraction in [-0.76, -0.27, 0.27, 0.76]:
		light_fixture(Vector3(half_width * fraction, deck_height - 0.44, deck_front + deck_depth / 2),
			Vector2(1.5, 0.22), 6.5, 1.8)
	# Small reciprocal pools of light keep both faces of the personnel threshold readable.
	for z in [0.45, -0.45]:
		var lamp := OmniLight3D.new()
		lamp.name = "ThresholdLight"
		lamp.position = Vector3(0, 2.63, z)
		lamp.omni_range = 3.2
		lamp.light_energy = 0.55
		lamp.light_color = Color("d2d5c4")
		$Lighting.add_child(lamp)

func light_fixture(at: Vector3, footprint: Vector2, reach: float, energy: float, casts_shadows := false,
		parent: Node3D = null) -> void:
	var group := parent if parent != null else $Lighting
	var housing := Node3D.new()
	housing.name = "FixtureHousing"
	housing.position = at
	group.add_child(housing, true)
	FacilityLighting.build_luminaire(housing, footprint)
	var lamp := SpotLight3D.new()
	lamp.name = "WorkLight"
	lamp.position = at - Vector3.UP * 0.12
	lamp.rotation.x = -PI / 2
	lamp.spot_range = reach
	lamp.spot_angle = 70.0
	lamp.spot_attenuation = 0.45
	lamp.spot_angle_attenuation = 1.5
	lamp.light_energy = energy
	lamp.shadow_enabled = casts_shadows
	lamp.light_color = Color("e0e4d7")
	group.add_child(lamp, true)

func build_markings() -> void:
	# Low curb marks the perimeter of a former utility footing. It is genuine
	# shell geometry and provides a climbable edge without placing equipment.
	var pad_width := 1.54
	var pad_x := -half_width + pad_width / 2
	var pad_z := depth * 10.5 / 24.384
	box($Shell, "UtilityFooting", Vector3(pad_width, 0.68, 2.8), Vector3(pad_x, 0.34, pad_z), dado, true)
	box($Markings, "FootingEdge", Vector3(0.06, 0.005, 2.70),
		Vector3(-half_width + pad_width - 0.05, 0.683, pad_z), amber)
	for side in [-1.0, 1.0]:
		var x: float = side * (half_width - 1.09)
		box($Markings, "AisleEdge", Vector3(0.045, 0.005, depth - 2), Vector3(x, 0.003, depth / 2), amber)
	box($Markings, "ThresholdStripe", Vector3(1.80, 0.005, 0.085), Vector3(0, 0.003, 0.33), amber)
	placard("HallEntrySign", "ENGINEERING TEST HALL", Vector3(0, 2.99, -0.222), PI, 4.45, "ENG 02")
	placard("ChamberReturnSign", "SYSTEMS TEST CHAMBER", Vector3(0, 2.99, 0.012), 0, 3.9, "RD-001")

func placard(title: String, caption: String, at: Vector3, yaw: float, plaque_width: float, code := "") -> void:
	var kit := IndustrialKit.new($Markings, title, at, yaw)
	kit.enamel(Vector3.ZERO, Vector2(plaque_width, plaque_width * 0.126), caption, code)
	kit.finish()

func ibeam(parent: Node3D, title: String, start: Vector3, end: Vector3, height: float, breadth: float) -> void:
	span(parent, title, start, end, height, breadth * 0.27, steel, true)
	for side in [-1.0, 1.0]:
		var along := (end - start).normalized()
		var up := Vector3.UP.slide(along).normalized()
		var offset: Vector3 = up * side * height * 0.44
		span(parent, "Flange", start + offset, end + offset, height * 0.12, breadth, flange, true)

func span(parent: Node3D, title: String, start: Vector3, end: Vector3, height: float,
		breadth: float, material: Material, solid := false) -> Node3D:
	var node := box(parent, title, Vector3(breadth, height, start.distance_to(end)),
		(start + end) * 0.5, material, solid)
	node.basis = Basis.looking_at(start - end, Vector3.UP)
	return node

func box(parent: Node3D, title: String, size: Vector3, at: Vector3, material: Material, solid := false) -> Node3D:
	var node: Node3D = StaticBody3D.new() if solid else Node3D.new()
	if solid and (material == concrete or material == wall):
		node.set_meta(PhysicalContactSound.MATERIAL, &"concrete")
	node.name = title
	node.position = at
	parent.add_child(node, true)
	if material != null:
		var mesh := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = size
		mesh.mesh = cube
		mesh.material_override = material
		node.add_child(mesh)
	if solid:
		add_box_collider(node, size)
	return node

func add_box_collider(body: Node3D, size: Vector3, pose := Transform3D.IDENTITY) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.transform = pose
	body.add_child(collider)
