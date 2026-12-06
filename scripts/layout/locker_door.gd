class_name LockerDoor
extends StaticBody3D

signal opened(point: Vector3)
var handedness := 1.0
var target_angle := 0.0
var slab := CollisionShape3D.new()

func build(dimensions: Vector3, finish: Material) -> void:
	set_meta(&"no_fasteners", true)
	var shape := BoxShape3D.new()
	shape.size = dimensions
	slab.shape = shape
	slab.position.x = handedness * dimensions.x * 0.5
	add_child(slab)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = dimensions
	mesh.material_override = finish
	slab.add_child(mesh)
	var handle := MeshInstance3D.new()
	handle.mesh = BoxMesh.new()
	handle.mesh.size = Vector3(0.023, 0.13, 0.026)
	handle.position = Vector3(handedness * dimensions.x * 0.38, 0, -dimensions.z)
	handle.material_override = LayoutPlaceholder.finish(LayoutPlaceholder.SURFACE)
	slab.add_child(handle)
	set_physics_process(false)

func toggle() -> void:
	target_angle = 0.0 if absf(target_angle) > 0 else handedness * deg_to_rad(115)
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	var next := move_toward(rotation.y, target_angle, minf(delta * 2.2, 0.027))
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = slab.shape
	query.transform = global_transform.rotated_local(Vector3.UP, next - rotation.y) * slab.transform
	query.exclude = [get_rid()]
	query.collision_mask = 1 | 2 | 16
	query.margin = 0.001
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		set_physics_process(false)
		return
	if absf(next) >= 0.35 and absf(rotation.y) < 0.35:
		opened.emit(slab.global_position)
	rotation.y = next
	if is_equal_approx(next, target_angle):
		set_physics_process(false)
