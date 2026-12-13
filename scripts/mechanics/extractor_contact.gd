class_name ExtractorContact
extends Node3D
## Contact coordinates share the rendered impeller's centre and outward +Z.
## Only the seven stationary paddles rotate into position when the drive stops.
var control: PlantSwitch
var housing := StaticBody3D.new()
var blades := StaticBody3D.new()
var sweep := Area3D.new()
var _struck := {}
var _radius := 0.0

func configure(drive: PlantSwitch, radius: float) -> void:
	control = drive
	_radius = radius
	name = "ExtractorContact"
	control.moving_part.get_parent().add_child(self)
	position = control.moving_part.position
	for solid in [housing, blades]:
		solid.set_meta(&"no_fasteners", true)
		solid.collision_mask = 0
		add_child(solid)
	housing.name = "Housing"
	blades.name = "StoppedRotor"
	# Rear throat, octagonal shroud, hub and four stationary brace arms.
	var axial := Basis(Vector3.RIGHT, PI / 2)
	cylinder(housing, radius * 1.05, 0.16, Vector3(0, 0, -0.25), axial)
	cylinder(housing, radius * 0.22, 0.33, Vector3(0, 0, 0.025), axial)
	for i in 8:
		var angle := TAU * (i + 0.5) / 8
		var radial := Vector3(cos(angle), sin(angle), 0)
		var orientation := Basis(Vector3.BACK, angle)
		box(housing, Vector3(radius * 0.16, radius * 0.82, 0.27),
			radial * radius * 1.01 + Vector3.FORWARD * 0.12, orientation)
		if i % 2 == 0:
			box(housing, Vector3(radius * 0.70, radius * 0.036, 0.067),
				radial * radius * 0.51 + Vector3.BACK * 0.12, orientation)
	var blade_shape := IndustrialKit.primitive("blade").create_convex_shape()
	for i in 7:
		shape(blades, blade_shape, IndustrialKit.blade_pose(i, radius))
	sweep.name = "RotorSweep"
	sweep.collision_layer = 0
	sweep.collision_mask = 1 | 2 | 16
	sweep.monitorable = false
	add_child(sweep)
	cylinder(sweep, radius * 0.96, 0.32, Vector3.ZERO, axial)

func shape(parent: CollisionObject3D, primitive: Shape3D, pose: Transform3D) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = primitive
	collision.transform = pose
	parent.add_child(collision)

func cylinder(parent: CollisionObject3D, radius: float, depth: float, at: Vector3, basis: Basis) -> void:
	var primitive := CylinderShape3D.new()
	primitive.radius = radius
	primitive.height = depth
	shape(parent, primitive, Transform3D(basis, at))

func box(parent: CollisionObject3D, size: Vector3, at: Vector3, basis: Basis) -> void:
	var primitive := BoxShape3D.new()
	primitive.size = size
	shape(parent, primitive, Transform3D(basis, at))

func _physics_process(_delta: float) -> void:
	if not control.facility.world_ready:
		return
	var speed := control.speed
	var stopped := speed < 0.045
	if stopped != (blades.collision_layer == 1):
		blades.collision_layer = 1 if stopped else 0
	if stopped:
		blades.rotation.z = control.motor_angle
		_struck.clear()
		return
	var frame := Engine.get_physics_frames()
	var overlapping := sweep.get_overlapping_bodies()
	# One displacement per entry. A brief exit cannot bypass the cooldown.
	for id: int in _struck.keys():
		var body := instance_from_id(id) as Node3D
		if body == null or (frame >= _struck[id] and not overlapping.has(body)):
			_struck.erase(id)
	for body in overlapping:
		var rigid := body as RigidBody3D
		if not body is OtisController and (rigid == null or rigid.freeze):
			continue
		var id := body.get_instance_id()
		if _struck.has(id):
			continue
		_struck[id] = frame + ceili(0.5 * Engine.physics_ticks_per_second)
		var local := to_local(body.global_position)
		var tangent := Vector3(-local.y, local.x, 0).limit_length(_radius) / _radius
		var direction := (global_basis * (Vector3.BACK + tangent * 0.38) + Vector3.UP * 0.32).normalized()
		if body is OtisController:
			var change := clampf(speed * 4.4 - body.velocity.dot(direction), 0, 4.4)
			body.velocity += direction * change
		else:
			var change := clampf(speed * 3.6 - rigid.linear_velocity.dot(direction), 0, 3.6)
			var impulse := direction * minf(13.0 * speed, rigid.mass * change)
			var offset := (global_basis * tangent * 0.12).limit_length(0.12)
			rigid.apply_impulse(impulse, offset)
			if rigid is AuroraProbe and change > 0.15:
				rigid.displaced(direction, rigid.global_position + offset, impulse.length() / rigid.mass)
