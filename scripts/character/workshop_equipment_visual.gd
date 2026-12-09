class_name WorkshopEquipmentVisual
extends RefCounted

static func grip_basis(item: InteractableObject) -> Basis:
	return item.definition.grip.model_basis() if item.definition.grip != null else Basis.IDENTITY

static func grip_center(item: InteractableObject) -> Vector3:
	return item.definition.grip.center if item.definition.grip != null else Vector3.ZERO

## Ignore the hidden live root but cross only explicitly mounted child bodies.
## Hidden contents have their own rendering policy in the worn rig.
static func model_meshes(item: InteractableObject) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	collect(item, result)
	return result

static func collect(node: Node3D, result: Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		if not child is Node3D or not child.visible:
			continue
		if child is InteractableObject and not (node is WorkshopWearable and child is WorkshopWearable and node.mounts.has(child)):
			continue
		if child is MeshInstance3D:
			result.append(child)
		collect(child, result)

static func copy_model(item: InteractableObject, parent: Node3D, reference := Vector3.ZERO) -> void:
	var inverse := item.global_transform.affine_inverse()
	for source in model_meshes(item):
		var mesh := MeshInstance3D.new()
		mesh.mesh = source.mesh
		mesh.material_override = source.material_override
		parent.add_child(mesh)
		mesh.transform = inverse * source.global_transform
		mesh.position -= reference

static func build_belt(parent: Node3D, belt: WorkshopWearable) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	if not is_instance_valid(belt):
		return
	var webbing := FacilityPalette.get_surface(&"rubber")
	var hardware := FacilityPalette.get_surface(&"machined")
	for index in 16:
		var angle := TAU * index / 16
		var section := box(parent, Vector3(0.059, 0.039, 0.020),
			Vector3(0.148 * sin(angle), 0, -0.125 * cos(angle)), webbing)
		section.rotation.y = -angle
	box(parent, Vector3(0.054, 0.042, 0.013), Vector3(0, 0, -0.139), hardware)
	for module: WorkshopWearable in belt.mounts:
		var mount := belt.mounts[module]
		var center := (float(mount.x) + module.footprint * 0.5) / belt.mounting_cells
		var angle := lerpf(-1.84, 1.84, center)
		var socket := Node3D.new()
		socket.name = String(module.definition.object_id)
		parent.add_child(socket)
		socket.position = Vector3(0.164 * sin(angle), -0.027, -0.146 * cos(angle))
		socket.rotation.y = -angle
		var holster := not module.accepted_tools.is_empty()
		var width := 0.050 * module.footprint
		var color := FacilityPalette.get_surface(&"cast" if holster else &"olive")
		box(socket, Vector3(width, 0.079 if holster else 0.068, 0.045), Vector3.ZERO, color)
		box(socket, Vector3(width * 0.86, 0.017, 0.010), Vector3(0, 0.019, -0.025), hardware)
		if module.pendant_clip:
			build_pendant_clip(socket, Vector3(0.037, -0.022, -0.024))
		var item := module.quick_draw_item()
		if item != null:
			var display := Node3D.new()
			display.name = String(item.definition.object_id)
			socket.add_child(display)
			display.position = Vector3(0, 0.045, -0.011)
			display.basis = Basis(Vector3.RIGHT, (1.0 if mount.y == 0 else -1.0) * PI / 2)
			display.scale = Vector3.ONE * 0.90
			if module.pendant_clip and item is CraneRemote:
				# Keypad faces the aisle, with the antenna above the spring jaws.
				display.position = Vector3(0.037, 0.018, -0.052)
				display.basis = Basis(Vector3.BACK, PI) * Basis(Vector3.RIGHT, -PI / 2)
			copy_model(item, display)

static func build_pendant_clip(parent: Node3D, at: Vector3) -> void:
	var metal := FacilityPalette.get_surface(&"machined")
	box(parent, Vector3(0.103, 0.010, 0.018), at + Vector3(0, -0.023, -0.015), metal)
	for side in [-1.0, 1.0]:
		box(parent, Vector3(0.008, 0.037, 0.028), at + Vector3(side * 0.051, -0.009, -0.011), metal)

static func build_thigh(parent: Node3D, socket: WorkshopWearable) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	# Inboard ear seats on the thigh plate. The two jaws engage the
	# receiver's left flank with clearance behind the grip and barrel.
	var metal := FacilityPalette.get_surface(&"cast")
	box(parent, Vector3(0.055, 0.084, 0.072), Vector3(-0.035, 0, -0.034), metal).name = "ThighFlange"
	box(parent, Vector3(0.042, 0.072, 0.060), Vector3(-0.010, 0, -0.026), metal).name = "DockBridge"
	box(parent, Vector3(0.028, 0.043, 0.055), Vector3(0.028, 0, 0), FacilityPalette.get_surface(&"machined"))
	if is_instance_valid(socket) and not socket.storage.items().is_empty():
		var tool := socket.storage.items()[0]
		var display := Node3D.new()
		display.name = String(tool.definition.object_id)
		parent.add_child(display)
		display.position = Vector3(0.074, -0.02, 0.005)
		display.rotation.x = -PI / 2
		copy_model(tool, display)

static func box(parent: Node3D, size: Vector3, offset: Vector3, material: Material) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.material_override = material
	parent.add_child(mesh)
	mesh.position = offset
	return mesh
