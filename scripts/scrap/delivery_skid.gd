class_name DeliverySkid
extends RefCounted
## The skid and every stacked article are ordinary independent stock bodies.
const ID := "fabrication_stock_skid"
const ENVELOPE := Vector3(1.50, 0.22, 0.99)
const DECK_Y := 0.070
const FLOOR_POSE := Transform3D(Basis.IDENTITY, Vector3(0, 0.112, 0))
const LIMIT := 12

static func recipe() -> Dictionary:
	var item := ScrapCatalog.industrial_entry(ID, "FS-15 · Steel fabrication skid", "▤", ENVELOPE,
		"Welded tubular steel runners and cross-deck, with raised side rails. Rig at both yellow side-rail marks.")
	# Collision uses capped steel sections. Compute material mass from the actual
	# section walls, keeping the fork entries and the slots between slats open.
	for z: float in [-0.335, 0.335]:
		_section(item, Vector3(1.48, 0.135, 0.080), Vector3(0, -0.0425, z), 0.003)
	for i in range(-4, 5):
		_section(item, Vector3(0.13, 0.045, 0.96), Vector3(i * 0.161, 0.0475, 0), 0.003)
	for z: float in [-0.477, 0.477]:
		_section(item, Vector3(1.50, 0.040, 0.036), Vector3(0, 0.090, z), 0.003)
	item.mass = snappedf(item.volume * ScrapCatalog.DENSITY, 0.01)
	item.center_of_mass = item.first_moment / item.volume
	return item

static func _section(item: Dictionary, size: Vector3, center: Vector3, wall: float) -> void:
	ScrapCatalog.add_box(item, size, center)
	var cavity := size - Vector3.ONE * (2.0 * wall)
	var void_volume := cavity.x * cavity.y * cavity.z
	item.volume -= void_volume
	item.first_moment -= center * void_volume

static func supports(entry: Dictionary) -> bool:
	return entry.get("category") in ["Flat plate", "Square tubing"] and entry.get("size", Vector3.INF).x <= 1.25

static func arrangement(entry: Dictionary, quantity: int) -> Array[Transform3D]:
	var positions: Array[Transform3D] = []
	if not supports(entry) or quantity < 1 or quantity > LIMIT:
		return positions
	var size: Vector3 = entry.size
	if entry.category == "Flat plate":
		return _plates(size, quantity)
	var lanes := mini(6, quantity)
	var pitch := size.z + 0.011
	for i in quantity:
		var tier := floori(float(i) / lanes)
		var lane := i % lanes
		if tier > 0:
			# Fill the center of the second tier first, over whole lower tubes.
			lane = [2, 3, 1, 4, 0, 5][lane]
		var z := (lane - (lanes - 1) * 0.5) * pitch
		var y := DECK_Y + size.y * 0.5 + 0.0015 + tier * (size.y + 0.0008)
		positions.append(Transform3D(Basis.IDENTITY, Vector3(0, y, z)))
	return positions

static func _plates(size: Vector3, quantity: int) -> Array[Transform3D]:
	var poses: Array[Transform3D] = []
	var basis := Basis(Vector3.UP, PI / 2) if size.x > 0.65 else Basis.IDENTITY
	var footprint: Vector3 = (basis * size).abs()
	var width := mini(quantity, maxi(1, floori(1.40 / (footprint.x + 0.012))))
	var depth := mini(ceili(float(quantity) / width), maxi(1, floori(0.91 / (footprint.z + 0.012))))
	for i in quantity:
		var tier := floori(float(i) / (width * depth))
		var row := floori(float(i % (width * depth)) / width)
		var x := (i % width - (width - 1) * 0.5) * (footprint.x + 0.012)
		var z := (row - (depth - 1) * 0.5) * (footprint.z + 0.012)
		var y := DECK_Y + size.y * 0.5 + 0.0015 + tier * (size.y + 0.0008)
		poses.append(Transform3D(basis, Vector3(x, y, z)))
	return poses

static func plan(entry: Dictionary, quantity: int) -> Array[Dictionary]:
	var parts: Array[Dictionary] = []
	var poses := arrangement(entry, quantity)
	if poses.is_empty():
		return parts
	parts.append({"entry":recipe(), "pose":FLOOR_POSE})
	for pose in poses:
		parts.append({"entry":entry, "pose":FLOOR_POSE * pose})
	return parts

static func mark_lift_points(skid: InteractableObject) -> void:
	var paint := FacilityPalette.get_surface("yellow")
	for z: float in [-0.477, 0.477]:
		var stripe := BoxMesh.new()
		stripe.size = Vector3(0.22, 0.041, 0.037)
		stripe.material = paint
		var graphic := MeshInstance3D.new()
		graphic.name = "LiftMark"
		graphic.mesh = stripe
		graphic.position = Vector3(0, 0.090, z)
		skid.add_child(graphic, true)
		var label := Label3D.new()
		label.text = "LIFT"
		label.font_size = 48
		label.pixel_size = 0.00027
		label.outline_size = 0
		label.modulate = Color("26312e")
		label.rotation = Vector3(-PI/2, PI if z < 0 else 0.0, 0)
		label.position = Vector3(0, 0.1112, z)
		skid.add_child(label)
