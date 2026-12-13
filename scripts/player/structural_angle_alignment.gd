class_name StructuralAngleAlignment
extends RefCounted
## B works in the cross-section's actual material axes. J and arbitrary trackball turns remain independent.
var previous_item_id := 0
var profile := Basis.IDENTITY
var usable := false

func recognize(item: InteractableObject) -> bool:
	if item.get_instance_id() == previous_item_id: return usable
	previous_item_id = item.get_instance_id()
	usable = false
	if not String(item.get_meta("stock_recipe","")).begins_with("angle_iron_"):
		return false
	var faces: Array[Vector3] = []
	var longitudinal := Vector3.ZERO
	for child in item.get_children():
		if not child is CollisionShape3D or child.disabled or child.has_meta(&"fastener_body") or not child.shape is BoxShape3D:
			continue
		var size: Vector3 = child.shape.size
		var long_axis: Vector3 = child.basis[size.max_axis_index()].normalized()
		if faces.is_empty(): longitudinal = long_axis
		elif absf(long_axis.dot(longitudinal)) < 0.995: return false
		faces.append(child.basis[size.min_axis_index()].normalized())
		if faces.size() == 2: break
	if faces.size() != 2 or absf(faces[0].dot(faces[1])) > 0.01: return false
	# Either sign of a flange normal describes the same plane. Complete a
	# right-handed frame so quaternion turns reproduce its physical attitude.
	profile = Basis(longitudinal,faces[0],longitudinal.cross(faces[0])).orthonormalized()
	usable = true
	return true

func candidate(current: Basis, hit: Dictionary, band: float, previous: String) -> Dictionary:
	var normal: Vector3 = hit.normal
	var target_basis: Basis = hit.body.global_basis if hit.body.has_meta(&"stock_recipe") else hit.frame
	var tangent := target_basis.x.slide(normal)
	if tangent.length_squared() < 0.05: tangent = target_basis.z.slide(normal)
	if tangent.length_squared() < 0.05: tangent = target_basis.y.slide(normal)
	tangent = tangent.normalized()
	var cross_axis := tangent.cross(normal).normalized()
	var material := current * profile
	var crosswise := absf(material.x.dot(cross_axis)) > absf(material.x.dot(tangent))
	var line := cross_axis if crosswise else tangent
	var line_sign := -1.0 if material.x.dot(line) < 0 else 1.0
	line *= line_sign
	var axis_key := "axis_%d_%d" % [int(crosswise),int(line_sign)]
	var flange := 1 if absf(material.y.dot(normal)) >= absf(material.z.dot(normal)) else 2
	var face_sign := -1.0 if material[flange].dot(normal) < 0 else 1.0
	var face := normal * face_sign
	var face_key := "flange_%d_%d" % [flange,int(face_sign)]
	var line_error := material.x.angle_to(line)
	var face_error := material[flange].angle_to(face)
	var axis_close := rad_to_deg(line_error) <= band + (PlacementAlignment.RELEASE_BAND_DEG if previous.contains(axis_key) else 0.0)
	var face_close := rad_to_deg(face_error) <= band + (PlacementAlignment.RELEASE_BAND_DEG if previous.contains(face_key) else 0.0)
	var axis_label := "AXIS SQUARE" if crosswise else "AXIS PARALLEL"
	if axis_close and face_close:
		var target := Basis(line,face,line.cross(face)) if flange == 1 else Basis(line,face.cross(line),face)
		return {"basis":target * profile.inverse(),"label":"%s · FLANGE %d" % [axis_label,flange],"key":axis_key+"|"+face_key,"angle":maxf(face_error,line_error)}
	if axis_close:
		return {"basis":Basis(Quaternion(material.x,line))*current,"label":axis_label,"key":axis_key,"angle":line_error}
	if face_close:
		return {"basis":Basis(Quaternion(material[flange],face))*current,"label":"FLANGE %d PARALLEL" % flange,"key":face_key,"angle":face_error}
	return {}
