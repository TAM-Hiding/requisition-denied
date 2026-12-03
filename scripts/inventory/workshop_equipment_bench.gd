class_name WorkshopEquipmentBench
extends Node3D

const DEEP := &"RD016-DEEP"
const UNI := &"RD016-UNI"
const BELT := &"RD016-BELT"
const WRENCH := &"RD016-WRENCH"
const HAMMER := &"RD016-HAMMER"
const UNI_HOLSTER := &"RD016-UHOL"
const WRENCH_HOLSTER := &"RD016-WHOL"
const SMALL := &"RD016-P1"
const LARGE := &"RD016-P2"

var equipment: EquipmentController
var registry: Dictionary[StringName, InteractableObject] = {}
var packed_belt: WorkshopWearable

func build(facility: Node3D) -> void:
	equipment = facility.get_node("Otis").equipment
	var dark: Material = facility.material(Color("#34474c"))
	var amber: Material = facility.material(Color("#b28a4a"))
	var steel: Material = facility.material(Color("#899a96"))
	facility.box(self, "BenchTop", Vector3(2.5, 0.10, 0.82), Vector3(0, 0.91, 0), dark, true)
	for x in [-1.06, 1.06]:
		facility.box(self, "BenchLeg", Vector3(0.12, 0.86, 0.63), Vector3(x, 0.43, 0), steel, true)
	facility.label_at(self, "PERSONNEL EQUIPMENT", Vector3(0, 1.60, -0.38), 30)
	facility.label_at(self, "Pick up belt  •  T to fit and configure", Vector3(0, 1.43, -0.38), 18)

	packed_belt = wearable(BELT, "Service belt", 0.8, Vector3(0.672, 0.26, 0.115), Vector3(0, 1.20, 0.12), 0)
	packed_belt.mounting_cells = 6
	facility.box(packed_belt, "Buckle", Vector3(0.10, 0.055, 0.018), Vector3(0.19, 0.08, 0.03), amber)
	var uni := attachment(UNI_HOLSTER, "Uni-Bolt holster", 2, Vector3(0.40, 0.26, 0.17), 3.6, &"uni_bolt", Vector3.ZERO)
	var wrench := attachment(WRENCH_HOLSTER, "Wrench holster", 1, Vector3(0.365, 0.13, 0.09), 1.6, &"wrench", Vector3.ZERO)
	var small := attachment(SMALL, "Utility pouch", 1, Vector3(0.19, 0.10, 0.10), 1.0, &"", Vector3.ZERO)
	var large := attachment(LARGE, "Long utility pouch", 2, Vector3(0.30, 0.12, 0.11), 2.0, &"", Vector3.ZERO)
	attachment(&"RD016-SPARE1", "Spare utility pouch", 1, small.storage_size, small.storage_mass, &"", Vector3(0.48, 1.03, -0.32))
	attachment(&"RD016-SPARE2", "Spare long pouch", 2, large.storage_size, large.storage_mass, &"", Vector3(0.94, 1.04, 0.12))
	attachment(DEEP, "Deep utility pouch", 2, Vector3(0.40, 0.26, 0.17), 3.6, &"", Vector3(0.51, 1.07, 0.23))
	attachment(&"RD016-SPAREW", "Spare wrench holster", 1, wrench.storage_size, wrench.storage_mass, &"wrench", Vector3(-0.65, 1.04, 0.13))
	for item in registry.values():
		var module := item as WorkshopWearable
		var material: Material = dark if module.footprint == 0 else facility.material(Color("#59664c") if module.reversible else Color("#625843"))
		var envelope: Vector3 = module.get_node("CollisionShape3D").shape.size
		facility.box(module, "Shell", Vector3(envelope.x, envelope.y * (0.22 if module.footprint == 0 else 1.0), envelope.z), Vector3.ZERO, material)
		if module.footprint > 0:
			facility.box(module, "Webbing", Vector3(envelope.x * 0.8, 0.02, 0.007),
				Vector3(0, envelope.y * 0.18, envelope.z / 2.0), amber)

	var tool: FasteningTool = facility.make_uni_bolt(UNI, "BenchUniBolt", self, Vector3(-0.4, 1.12, 0.0))
	tool.definition.display_name = "Uni-Bolt™ / Hall bench"
	register_item(tool)
	var spanner := new_item(WRENCH, "Service wrench", 1.0, Vector3(0.086, 0.05, 0.30), Vector3(0.4, 1.0, -0.1))
	spanner.definition.properties["workshop_kind"] = &"wrench"
	facility.box(spanner, "Handle", Vector3(0.028, 0.025, 0.23), Vector3(0, 0, 0.025), steel)
	for side in [-1.0, 1.0]:
		facility.box(spanner, "Jaw", Vector3(0.023, 0.034, 0.068), Vector3(side * 0.031, 0, -0.116), steel)
	facility.box(spanner, "Bridge", Vector3(0.086, 0.032, 0.038), Vector3(0, 0, -0.083), steel)
	var hammer := new_item(HAMMER, "Ball-peen hammer", 0.9, Vector3(0.105, 0.052, 0.26), Vector3(0.85, 1.0, -0.18))
	facility.box(hammer, "Handle", Vector3(0.034, 0.032, 0.22), Vector3(0, 0, 0.018), amber)
	hammer.definition.properties["workshop_kind"] = &"hammer"
	facility.box(hammer, "Head", Vector3(0.072, 0.036, 0.036), Vector3(0, 0, -0.097), steel)
	var face := CylinderMesh.new()
	face.top_radius = 0.022
	face.bottom_radius = 0.022
	face.height = 0.019
	face.radial_segments = 10
	var striking_face := MeshInstance3D.new()
	striking_face.mesh = face
	striking_face.material_override = steel
	striking_face.position = Vector3(0.042, 0, -0.097)
	striking_face.rotation.z = PI / 2.0
	hammer.add_child(striking_face)
	var ball := SphereMesh.new()
	ball.radius = 0.022
	ball.height = 0.044
	ball.radial_segments = 10
	ball.rings = 5
	var peen := MeshInstance3D.new()
	peen.mesh = ball
	peen.material_override = steel
	peen.position = Vector3(-0.029, 0, -0.097)
	hammer.add_child(peen)
	var gauge := new_item(&"RD016-GAUGE", "Inspection gauge", 0.35, Vector3(0.105, 0.035, 0.065), Vector3(1.06, 1.0, -0.12))
	facility.box(gauge, "Case", Vector3(0.105, 0.035, 0.065), Vector3.ZERO, steel)
	var ballast := new_item(&"RD016-PLUG", "Satchel test block", 24.4, Vector3(0.23, 0.13, 0.21), Vector3(-1.01, 1.03, 0.05))
	ballast.definition.description = "A dense test load. Store it in the personal satchel to leave only 0.6 kg of its structural rating free."
	facility.box(ballast, "Block", Vector3(0.23, 0.13, 0.21), Vector3.ZERO, amber)

	# Seed the bench with a loaded belt; the parent owns the same live tools
	# that are subsequently transferred by the player.
	if not facility.resume_equipment_checkpoint:
		seed_defaults()
	for item in registry.values():
		item.set_meta(&"no_fasteners", true)

func seed_defaults() -> void:
	var placements := [[UNI_HOLSTER, UNI, 0], [WRENCH_HOLSTER, WRENCH, 2], [SMALL, &"", 3], [LARGE, HAMMER, 4]]
	for entry in placements:
		var module := registry[entry[0]] as WorkshopWearable
		packed_belt.mount(module, entry[2], 0)
		if registry.has(entry[1]):
			var issue := module.storage.insert(registry[entry[1]])
			assert(issue.is_empty(), issue)
	equipment.workshop.bindings = {2: UNI_HOLSTER, 3: WRENCH_HOLSTER, 4: LARGE}

func resume(path: String) -> void:
	var issue := EquipmentCheckpoint.load_into(self, path)
	if not issue.is_empty():
		seed_defaults()
		equipment.feedback.emit("Equipment checkpoint unavailable. " + issue)

func wearable(id: StringName, title: String, mass_kg: float, size: Vector3, at: Vector3, cells: int) -> WorkshopWearable:
	var item := WorkshopWearable.new()
	item.footprint = cells
	define(item, id, title, mass_kg, size, at)
	return item

func attachment(id: StringName, title: String, cells: int, interior: Vector3, limit: float,
		kind: StringName, at: Vector3) -> WorkshopWearable:
	var item := WorkshopWearable.new()
	item.footprint = cells
	item.storage_size = interior
	item.storage_mass = limit
	item.reversible = kind.is_empty()
	if not kind.is_empty():
		item.accepted_tools.append(kind)
	# External dimensions include the entire storage volume and its walls.
	var axes := [interior.x, interior.y, interior.z]
	axes.sort()
	var envelope := Vector3(axes[2], axes[0], axes[1]) + Vector3(0.008, 0.008, 0.008)
	define(item, id, title, 0.27 if cells == 1 else 0.40, envelope, at)
	return item

func new_item(id: StringName, title: String, mass_kg: float, size: Vector3, at: Vector3) -> InteractableObject:
	var item := InteractableObject.new()
	define(item, id, title, mass_kg, size, at)
	return item

func define(item: InteractableObject, id: StringName, title: String, mass_kg: float, size: Vector3, at: Vector3) -> void:
	item.name = String(id)
	item.definition = ObjectDefinition.new()
	item.definition.object_id = id
	item.definition.display_name = title
	item.definition.mass_kg = mass_kg
	item.definition.mobility = ObjectDefinition.Mobility.CARRYABLE
	item.position = at
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	collision.name = "CollisionShape3D"
	item.add_child(collision)
	add_child(item)
	register_item(item)

func register_item(item: InteractableObject) -> void:
	registry[item.definition.object_id] = item
