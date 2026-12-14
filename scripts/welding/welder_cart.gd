class_name WelderCart
extends RigidBody3D
## One unpowered Jolt body. Spherical tread proxies provide normal support.
## Resolve rolling resistance, axle grip and braking at actual tread contacts.
const CartSkin := preload("res://scripts/welding/welder_skin.gd")
const HANDLE := Vector3(0,.965,.515)
const SOCKET := Vector3(-.132,.53,.426)
const DOCK := Vector3(-.132,.86,.263)
const TRAIL := .032
const RADII := [.118,.118,.066,.066]
const HUBS := [Vector3(-.24,.118,.252),Vector3(.24,.118,.252),
	Vector3(-.185,.066,-.272),Vector3(.185,.066,-.272)]
var parked := true:
	set(value):
		parked = value
		if value:
			set_handle(false,null)
		if is_instance_valid(_lever):
			_lever.rotation.x = 0.0 if parked else -.84
		sleeping = false
var held := false:
	set(value):
		held = value
		if is_instance_valid(_torch):
			_torch.visible = not value
var handling := false
var _actor: Node3D
var _grip_offset := Vector3.ZERO
var _torch: Node3D
var _lever: Node3D
var _wheels: Array[Node3D] = []
var _forks: Array[Node3D] = []

func socket_position() -> Vector3:
	return to_global(SOCKET)

func socket_basis() -> Basis:
	return global_basis

func dock_position() -> Vector3:
	return to_global(DOCK+Vector3.BACK*.25)

func handle_position() -> Vector3:
	return to_global(HANDLE)

func set_handle(active: bool, actor: Node3D) -> void:
	handling = false
	can_sleep = true
	_actor = null
	if not active or not is_instance_valid(actor):
		return
	var gap := handle_position() - actor.global_position
	gap.y = 0
	if gap.length() > 1.55 or global_basis.y.y < .68:
		return
	_actor = actor
	_grip_offset = actor.global_basis.inverse() * gap.limit_length(.80)
	handling = true
	can_sleep = false
	parked = false

func _collider(at: Vector3, form: Shape3D) -> void:
	var node := CollisionShape3D.new()
	node.position = at
	node.shape = form
	add_child(node)

func _box(at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_collider(at,shape)

func _ready() -> void:
	mass = 156
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	# The self-contained supply sits low on the base tray.
	center_of_mass = Vector3(0,.285,0)
	linear_damp = .08
	angular_damp = 1.6
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = .0
	max_contacts_reported = 20
	# The first four shapes correspond directly to the four wheels.
	for i in 4:
		var tread := SphereShape3D.new()
		tread.radius = RADII[i]
		_collider(HUBS[i],tread)
		var carrier := Node3D.new()
		carrier.position = HUBS[i]
		carrier.name = ("Axle" if i < 2 else "Caster") + str(i % 2)
		add_child(carrier)
		_forks.append(carrier)
		_wheels.append(CartSkin.wheel(carrier, i >= 2, RADII[i], TRAIL))
	_box(Vector3(0,.534,0),Vector3(.478,.532,.76))
	_box(Vector3(0,.221,0),Vector3(.386,.094,.76))
	_box(HANDLE,Vector3(.49,.043,.043))
	for side: float in [-1,1]:
		_box(Vector3(side*.213,.817,.444),Vector3(.033,.33,.032))
		get_child(-1).rotation.x = .45
	_lever = CartSkin.cabinet(self,SOCKET,HANDLE)
	_torch = preload("res://scripts/welding/fusion_effects.gd").handpiece()
	add_child(_torch)
	_torch.position = DOCK
	_torch.visible = not held
	_lever.rotation.x = 0.0 if parked else -.84

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var support := 0
	for j in state.get_contact_count():
		var i := state.get_contact_local_shape(j)
		var normal := state.get_contact_local_normal(j)
		var at := state.get_contact_local_position(j)
		if i >= 4 or normal.dot(global_basis.y) < .65:
			_housing_contact(state,j,at,normal)
			continue
		if support & (1 << i):
			continue
		support |= 1 << i
		# Use the rolling plane only. Reacting to transient pitch/roll
		# corrections by the normal solver creates false brake impulses.
		var yaw := normal * state.angular_velocity.dot(normal)
		var velocity := state.linear_velocity + yaw.cross(at-global_position)
		velocity -= state.get_contact_collider_velocity_at_position(j)
		var tangent := velocity.slide(normal)
		var carrier := _forks[i]
		if i >= 2 and not parked and tangent.length_squared() > .0004:
			# A positive trail makes the yoke flip when travel reverses.
			var local := global_basis.inverse() * tangent
			var goal := atan2(-local.x,-local.z)
			carrier.rotation.y = rotate_toward(carrier.rotation.y,goal,minf(12,tangent.length()/TRAIL)*state.step)
		var lateral := carrier.global_basis.x.slide(normal).normalized()
		var speed := tangent.dot(-carrier.global_basis.z)
		_wheels[i].rotate_x(-speed * state.step / RADII[i])
		var drag := -tangent * 9.0 - tangent.limit_length(.055) * 62.0
		drag -= lateral * tangent.dot(lateral) * (1080.0 if i < 2 else 56.0)
		if parked:
			drag = -tangent * 1010.0
		var force := drag.limit_length(mass*2.0)
		state.apply_force(force,at-global_position)
		var other := state.get_contact_collider_object(j) as RigidBody3D
		if other and not other.freeze:
			other.apply_force(-force,at-other.global_position)
	if not handling:
		return
	if not is_instance_valid(_actor) or global_basis.y.y < .68:
		set_handle(false,null)
		return
	var error := _actor.global_position + _actor.global_basis * _grip_offset - handle_position()
	if absf(error.y + HANDLE.y) > .70 or error.slide(Vector3.UP).length() > .90:
		set_handle(false,null)
		return
	if support:
		var arm := global_basis * HANDLE
		var velocity := state.linear_velocity + state.angular_velocity.cross(arm - global_basis*center_of_mass)
		var push := (error*1700.0 - velocity*380.0).slide(Vector3.UP)
		# Transfer the grip load at the uprights' frame mounts. This preserves
		# the steering lever and leaves the body free to pitch and roll.
		state.apply_force(push.limit_length(310.0),global_basis * Vector3(0,.668,HANDLE.z))

## The common zero-friction material lets treads roll. Shell and sidewall
## contacts must still dissipate slip, including spin relative to the floor.
func _housing_contact(state: PhysicsDirectBodyState3D, j: int, at: Vector3, normal: Vector3) -> void:
	var arm := at - global_position
	var velocity := state.linear_velocity + state.angular_velocity.cross(arm - global_basis * center_of_mass)
	var slip := (velocity - state.get_contact_collider_velocity_at_position(j)).slide(normal)
	# Share supported weight among reported patches. The low-speed slope
	# avoids reversing the slide as the body settles.
	var weight := mass * maxf(0.0,-state.total_gravity.dot(normal)) / state.get_contact_count()
	var friction := -slip.limit_length(.45) * (weight * .52/.45)
	state.apply_force(friction,arm)
	var other := state.get_contact_collider_object(j) as RigidBody3D
	if other and not other.freeze:
		other.apply_force(-friction,at-other.global_position)
