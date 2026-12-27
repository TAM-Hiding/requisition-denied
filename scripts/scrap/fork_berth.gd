extends Label3D
## A painted objective with a read-only completion check. Accept any free
## FS-15 and loose plate entirely within the marked footprint.
var volume := PhysicsShapeQueryParameters3D.new()
var elapsed := 0.

func _ready() -> void:
	var zone := BoxShape3D.new()
	zone.size = Vector3(1.95,.36,1.24)
	volume.shape = zone
	volume.collision_mask = DeliverySearch.MASK
	volume.transform = get_parent().global_transform.translated_local(position+Vector3(0,.19,.813))

func _physics_process(delta: float) -> void:
	elapsed += delta
	if elapsed<.25: return
	elapsed = 0.
	var pallet: InteractableObject
	var plates: Array[InteractableObject] = []
	var inserted := false
	# The skid, tines and chassis can return over 32 individual shapes.
	var hits := get_world_3d().direct_space_state.intersect_shape(volume,128)
	for hit in hits:
		var item := hit.collider as InteractableObject
		if not item: continue
		if item.has_meta(&"oem_cartridge"): inserted = true
		if item.fastened or item.freeze or item.linear_velocity.length()>.03 or item.angular_velocity.length()>.03: continue
		match item.get_meta(&"stock_recipe",""):
			DeliverySkid.ID:
				var local := volume.transform.affine_inverse()*item.global_transform
				var extents := DeliverySkid.ENVELOPE
				var bounds := local*AABB(-extents*.5,extents)
				if absf(bounds.end.y-.03)<.012 and AABB(Vector3(-.975,-.25,-.62),Vector3(1.95,.5,1.24)).encloses(bounds):
					pallet = item
			"flat_plate_280mm": plates.append(item)
	var delivered := false
	if pallet:
		for plate in plates:
			var p := pallet.to_local(plate.global_position)
			if absf(p.y-.079)<.01 and absf(p.x)<.61 and absf(p.z)<.28:
				delivered = true
				break
	text = "R   /   LOWER HERE" if not delivered else "R   /   WITHDRAW" if inserted else "R   /   DELIVERED"
	modulate = Color("64EDBA") if delivered and not inserted else Color("FFDB71")
