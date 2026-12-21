extends RefCounted
## Rubber compression follows the solver. The bearing, sole datum, active
## collider and any attached steel or fastener remain completely rigid.
var strip: MeshInstance3D
var rest: Transform3D
var lower := PackedVector3Array()
var inner := 0.
var travel := 0.
var pressed := 0.

func _init(link: RigidBody3D) -> void:
	strip = link.get_node_or_null("Tread")
	if not strip:
		var boot := link.get_node_or_null("Foot")
		if not boot: return
		for child in boot.get_children():
			if child is MeshInstance3D and child.material_override==FacilityPalette.get_surface(&"rubber"):
				strip = child
				break
	if not strip: return
	rest = strip.transform
	var frame := link.global_transform.affine_inverse()*strip.global_transform
	var limits := strip.mesh.get_aabb()
	# Cartridge +Y points toward the sole. A Wayfarer insert is inverted
	# relative to that frame. Compress only in the rubber's axial direction.
	inner = limits.position.y if frame.basis.y.y>0. else limits.end.y
	travel = frame.basis.y.length()*limits.size.y
	if travel < .001: return
	for i in 8:
		var v := frame*limits.get_endpoint(i)
		if v.y > (frame*limits.get_center()).y: lower.append(v)

func update(link: RigidBody3D) -> void:
	if not is_instance_valid(strip) or lower.is_empty(): return
	var state := PhysicsServer3D.body_get_direct_state(link.get_rid())
	if not state: return
	var compression := 0.
	for i in state.get_contact_count():
		var normal := state.get_contact_local_normal(i)
		if normal.y<.75: continue
		var support := state.get_contact_collider_object(i) as StaticBody3D
		if not support: continue
		var surface := state.get_contact_collider_position(i)
		# A rounded contact normal is not the bearing plane. Use the
		# contacted box face when close to its normal, including ramps.
		var surface_index := state.get_contact_collider_shape(i)
		if surface_index<0: continue
		var id := support.shape_find_owner(surface_index)
		var item := support.shape_owner_get_owner(id) as CollisionShape3D
		var half := Vector3.ZERO
		var box := Transform3D.IDENTITY
		if item and item.shape is BoxShape3D:
			var plane_axis := item.global_basis.y.normalized()
			if absf(normal.dot(plane_axis))>.92:
				half = item.shape.size*.5
				box = item.global_transform.affine_inverse()*state.transform
				normal = plane_axis*signf(normal.dot(plane_axis))
				surface = item.global_position+normal*(item.shape.size.y*.5*item.global_basis.y.length())
		var local := state.transform.basis.transposed()*normal
		var incidence := -local.y
		if incidence<.8: continue
		var plane := normal.dot(surface-state.transform.origin)
		for corner in lower:
			# An edge contact cannot load a corner projecting past the edge.
			# Without this check the far end sees a fictitious continuation
			# of a narrow deck and the entire insert may lift off the slab.
			if half.y>0.:
				var q := box*corner
				if absf(q.x)>half.x or absf(q.z)>half.z: continue
			compression = maxf(compression,(plane-local.dot(corner))/incidence)
	# Preserve at least 20% thickness even under exceptional impacts. A
	# bottomed-out block may still clip, which must remain visible in traces.
	compression = minf(compression,travel*.80)
	if absf(pressed-compression)<.00001: return
	pressed = compression
	var basis := rest.basis
	basis.y *= 1.-pressed/travel
	strip.transform = Transform3D(basis,rest.origin+(rest.basis.y-basis.y)*inner)
