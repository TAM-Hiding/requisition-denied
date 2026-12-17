extends WorkshopWearable
## A structural six-cell rail accepts the same clips as the worn belt.
func _ready() -> void:
	mounting_cells = 6
	super()

func mount_pose(attachment: WorkshopWearable, mount_spec: Vector2i) -> Transform3D:
	var slot := empty_size.z/mounting_cells
	var offset := empty_size.z*.5-(mount_spec.x+attachment.footprint*.5)*slot
	var box: BoxShape3D = attachment.get_node("CollisionShape3D").shape
	var facing := Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT)
	if mount_spec.y==180: facing = facing.rotated(Vector3.UP,PI)
	return Transform3D(facing,Vector3(0,(box.size.x+empty_size.y)*.5,offset))

# Publish the same loaded datum for the crane, handling and solver.
func update_mass() -> void:
	var gross := definition.mass_kg
	var moment := Vector3.ZERO
	for clip in mounts:
		moment += clip.position*clip.mass
		gross += clip.mass
	definition.properties[&"center_of_mass_local"] = moment/gross
	super()
	if not fastened:
		center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass = moment/gross

func update_envelope() -> void:
	# Do not resize the fabricated beam or invalidate its fasteners.
	pass

func query_actions() -> Array[StringName]:
	var result := super()
	result.push_front(&"fit_attachment")
	if not mounts.is_empty(): result.push_front(&"remove_attachment")
	return result

func operate(equipment: EquipmentController,remove: bool) -> String:
	if state!=State.WORLD or not equipment.workshop.ready_to_transfer(): return "Finish handling equipment first."
	if assembly_root().has_meta(CraneRigging.ATTACHED_META): return "Release crane first."
	if remove:
		if equipment.held_item()!=null: return "Free your hands."
		if mounts.is_empty(): return "Rail empty."
		var last: WorkshopWearable = mounts.keys().back()
		if last.mass>equipment.actor.placement.available_capacity(): return "Insufficient free lift capacity."
		if not _clear(last,last.global_transform): return "Attachment blocked."
		unmount(last)
		equipment.equip_from_storage(last)
		equipment.changed.emit()
		return "Unclipped "+last.definition.display_name
	var attachment := equipment.held_item() as WorkshopWearable
	if not attachment or attachment.footprint<1 or attachment.integrated: return "Carry a loose pouch or holster first."
	for cell in mounting_cells:
		if not check_mount(attachment,cell,0).is_empty(): continue
		if not _clear(attachment,global_transform*mount_pose(attachment,Vector2i(cell,0))): continue
		equipment.release_hand()
		mount(attachment,cell,0)
		equipment.changed.emit()
		return "Fitted %s at cell %d" % [attachment.definition.display_name,cell+1]
	return "No clear rail cells."

func _clear(clip: WorkshopWearable,pose: Transform3D) -> bool:
	var shape: CollisionShape3D = clip.get_node("CollisionShape3D")
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.transform = pose*shape.transform
	query.transform.origin += global_basis.y*.002
	query.collision_mask = 1|2
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
