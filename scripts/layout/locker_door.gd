class_name LockerDoor
extends StaticBody3D

signal opened(point: Vector3)
var handedness := 1.0
var _starting_motion := false
var target_angle := 0.0
var slab := CollisionShape3D.new()

func build(dimensions: Vector3, _finish: Material, locker := false, formed := false) -> void:
	set_meta(&"no_fasteners", true)
	var shape := BoxShape3D.new()
	shape.size = dimensions
	slab.shape = shape
	slab.position.x = handedness * dimensions.x * 0.5
	add_child(slab)
	if formed:
		preload("res://scripts/visual/benchmark_furniture.gd").door(slab, dimensions, handedness)
	else:
		WorkshopSkin.door(slab, dimensions, handedness, locker)
	set_physics_process(false)

func toggle() -> void:
	target_angle = 0.0 if absf(target_angle) > 0 else handedness * deg_to_rad(115)
	set_physics_process(true)
	_starting_motion = true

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
	if _starting_motion and not is_equal_approx(next, rotation.y):
		FacilitySound.play(self, &"hinge", 0.65, slab.global_position)
		_starting_motion = false
	if absf(next) >= 0.35 and absf(rotation.y) < 0.35:
		opened.emit(slab.global_position)
	rotation.y = next
	if is_equal_approx(next, target_angle):
		if is_zero_approx(target_angle):
			FacilitySound.play(self, &"latch", 0.60, slab.global_position)
		set_physics_process(false)
