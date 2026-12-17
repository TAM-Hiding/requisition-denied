class_name WorkshopWearable
extends InteractableObject
## A live belt or attachment. Ownership follows the body through every transfer.

var integrated := false
var pendant_clip := false
var mounting_cells := 0
var footprint := 0
var reversible := true
var accepted_tools: Array[StringName] = []
var storage_size := Vector3.ZERO
var storage_mass := 0.0
var storage: InventoryContainer
var fabric: Material
var webbing_visual: Node3D
var belt_shape: CollisionShape3D
var empty_size := Vector3.ZERO
var mounts: Dictionary[WorkshopWearable, Vector2i] = {}

func _ready() -> void:
	super()
	if footprint == 0:
		belt_shape = get_node("CollisionShape3D")
		empty_size = belt_shape.shape.size
		return
	storage = InventoryContainer.new()
	storage.name = "Contents"
	storage.definition = ContainerDefinition.new()
	storage.definition.container_id = definition.object_id
	storage.definition.container_type = &"belt_attachment"
	storage.definition.interior_style = &"pouch"
	storage.definition.insertion_dimensions = storage_size
	storage.definition.capacity_m3 = storage_size.x * storage_size.y * storage_size.z
	storage.definition.maximum_mass_kg = storage_mass
	storage.definition.physical_packing = true
	storage.packing_validator = check_contents
	add_child(storage)
	storage.changed.connect(update_mass)

func check_contents(record: InventoryItem) -> String:
	var item := record.body
	if integrated and not item is FasteningTool:
		return "The thigh socket accepts Uni-Bolt tools only."
	if item is WorkshopWearable or item is PhysicalContainer:
		return "This attachment cannot hold another container."
	var kind: StringName = item.definition.properties.get("workshop_kind", &"uni_bolt" if item is FasteningTool else &"")
	if not accepted_tools.is_empty() and not accepted_tools.has(kind):
		return "This holster is shaped for a different tool."
	return ""

func quick_draw_item() -> InteractableObject:
	var first: InteractableObject
	for item in storage.items():
		if not item.compatible_equipment_slots().has(&"tool"):
			continue
		if pendant_clip and item is CraneRemote:
			return item
		if first == null:
			first = item
	return first

func check_mount(attachment: WorkshopWearable, cell: int, direction: int) -> String:
	if mounting_cells == 0 or not is_instance_valid(attachment) or attachment.footprint < 1 or attachment.integrated:
		return "A belt attachment is required."
	if direction not in [0, 180] or (direction == 180 and not attachment.reversible):
		return "This attachment does not support that orientation."
	if cell < 0 or cell + attachment.footprint > mounting_cells:
		return "Attachment extends beyond the mounting surface."
	for installed: WorkshopWearable in mounts:
		if installed == attachment:
			continue
		var start := mounts[installed].x
		if cell < start + installed.footprint and start < cell + attachment.footprint:
			return "Mounting cells are already occupied."
	return ""

func mount(attachment: WorkshopWearable, cell: int, direction: int) -> void:
	if attachment.get_parent() != self:
		keep_body(attachment, self)
	mounts[attachment] = Vector2i(cell, direction)
	attachment.transform = mount_pose(attachment, mounts[attachment])
	attachment.show()
	update_envelope()
	update_mass()

## A validated arrangement keeps existing modules on the same parent.
func apply_mounts(arrangement: Dictionary) -> void:
	for attachment: WorkshopWearable in arrangement:
		if attachment.get_parent() != self:
			keep_body(attachment, self)
		mounts[attachment] = arrangement[attachment]
		attachment.transform = mount_pose(attachment, mounts[attachment])
		attachment.show()
	update_envelope()
	update_mass()

func unmount(attachment: WorkshopWearable) -> void:
	mounts.erase(attachment)
	attachment.equipment_owner = null
	update_envelope()
	attachment.state = State.HELD
	update_mass()

static func keep_body(item: WorkshopWearable, parent: Node3D) -> void:
	item.equipment_owner = parent
	item.state = State.STOWED
	item.freeze = true
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.collision_layer = 0
	item.collision_mask = 0
	item.reparent(parent)
	item.transform = Transform3D.IDENTITY
	item.hide()

func update_mass() -> void:
	var loaded := definition.mass_kg
	if storage != null:
		loaded += storage.mass_kg()
	for attachment in mounts:
		loaded += attachment.mass
	if fastened and is_instance_valid(fastening_system):
		fastening_system.update_payload(self,loaded)
	else:
		mass = loaded
	if equipment_owner is WorkshopWearable:
		equipment_owner.update_mass()

func mount_pose(attachment: WorkshopWearable, mount_spec: Vector2i) -> Transform3D:
	var slot := empty_size.x / mounting_cells
	var offset := (mount_spec.x + attachment.footprint * 0.5) * slot - empty_size.x * 0.5
	var angle := PI * 0.5 if mount_spec.y == 0 else -PI * 0.5
	return Transform3D(Basis(Vector3.BACK, angle), Vector3(offset, 0.0, 0.0))

func envelope(planned_mounts: Dictionary) -> AABB:
	var bounds := AABB(-empty_size * 0.5, empty_size)
	for attachment: WorkshopWearable in planned_mounts:
		var shape: BoxShape3D = attachment.get_node("CollisionShape3D").shape
		var extension := AABB(-shape.size * 0.5, shape.size)
		bounds = bounds.merge(mount_pose(attachment, planned_mounts[attachment]) * extension)
	return bounds

func update_envelope() -> void:
	var bounds := envelope(mounts)
	belt_shape.position = bounds.get_center()
	belt_shape.shape.size = bounds.size
