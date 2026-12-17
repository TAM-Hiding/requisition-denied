class_name PhysicalContainer
extends InteractableObject
## A world body carries authoritative container records with it.

var storage: InventoryContainer
var capacity := Vector3(0.31, 0.13, 0.21)
var load_rating := 6.0
var interior_style := &"box"
var markings := ""
var opened := false
var case_model: Node3D
var lid_visual: Node3D
var lid_hinge: Node3D

func _ready() -> void:
	super()
	storage = InventoryContainer.new()
	storage.name = "Contents"
	storage.definition = ContainerDefinition.new()
	storage.definition.container_id = definition.object_id
	storage.definition.container_type = &"world_container"
	storage.definition.interior_style = interior_style
	storage.definition.insertion_dimensions = capacity
	storage.definition.capacity_m3 = capacity.x * capacity.y * capacity.z
	storage.definition.maximum_mass_kg = load_rating
	storage.definition.physical_packing = true
	storage.packing_validator = refuse_nested
	add_child(storage)
	storage.changed.connect(update_load)

func update_load() -> void:
	var loaded := definition.mass_kg + storage.mass_kg()
	if fastened and is_instance_valid(fastening_system):
		fastening_system.update_payload(self,loaded)
	else:
		mass = loaded

func set_opened(value: bool) -> void:
	opened = value
	if is_instance_valid(lid_hinge):
		lid_hinge.rotation.x = -deg_to_rad(96) if value else 0.0
	elif is_instance_valid(lid_visual):
		lid_visual.visible = not value

func make_search_model() -> Node3D:
	var model := case_model.duplicate(0) as Node3D
	# The packing simulator's floor is y=0. World meshes are centered on the body.
	model.position.y = capacity.y * 0.5
	if lid_hinge != null:
		(model.get_node(case_model.get_path_to(lid_hinge)) as Node3D).rotation.x = -deg_to_rad(96)
	return model

static func refuse_nested(record: InventoryItem) -> String:
	if contents_of(record.body) != null or record.body is WorkshopWearable or record.body is CraneRemote:
		return "Keep containers and specialized equipment separate."
	return ""

static func contents_of(item: InteractableObject) -> InventoryContainer:
	if not is_instance_valid(item):
		return null
	if item is PhysicalContainer:
		return item.storage
	if item is WorkshopWearable:
		return item.storage
	return null

static func exterior(item: InteractableObject) -> String:
	var storage := contents_of(item)
	var size := InventoryItem.from_body(item).dimensions() * 1000
	var marking: String = item.markings if item is PhysicalContainer else String(item.definition.object_id)
	var condition := item.definition.condition
	var open_state := ""
	if item is PhysicalContainer:
		open_state = " · Open" if item.opened else " · Closed"
	return "%s%s  ·  %.2f kg gross\n%.0f × %.0f × %.0f mm\n%.1f L  ·  %.1f kg load rating\n%s" % [
		condition, open_state, item.mass, size.x, size.y, size.z,
		storage.definition.effective_capacity_m3() * 1000, storage.definition.maximum_mass_kg, marking]
