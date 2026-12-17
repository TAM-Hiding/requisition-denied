extends InteractableObject
## Hinge frames are stored relative to the physical mounting cartridge,
## then mapped onto the active rigid solver whenever its island changes.
var hinge: RID
var mount: Transform3D
var axis: Vector3
var range_deg: Vector2
var brake := INF

func _ready() -> void:
	super()
	lock_rotation = false
	max_contacts_reported = 8
	angular_damp = .45

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and hinge.is_valid():
		PhysicsServer3D.free_rid(hinge)

func bind_hinge(parent: PhysicsBody3D,frame: Transform3D) -> void:
	if not hinge.is_valid():
		hinge = PhysicsServer3D.joint_create()
	else:
		# Replacing a Jolt hinge retains its old pair exception. Release it
		# while both endpoints still refer to the previous solver island.
		PhysicsServer3D.joint_disable_collisions_between_bodies(hinge,false)
	# Jolt's Godot hinge sign is clockwise around local +Z.
	var axes := Basis(Vector3.UP.cross(-axis),Vector3.UP,-axis)
	var child_frame := Transform3D(axes,Vector3.ZERO)
	PhysicsServer3D.joint_make_hinge(hinge,parent.get_rid(),frame*child_frame,get_rid(),child_frame)
	PhysicsServer3D.joint_disable_collisions_between_bodies(hinge,true)
	PhysicsServer3D.hinge_joint_set_param(hinge,PhysicsServer3D.HINGE_JOINT_LIMIT_LOWER,deg_to_rad(range_deg.x))
	PhysicsServer3D.hinge_joint_set_param(hinge,PhysicsServer3D.HINGE_JOINT_LIMIT_UPPER,deg_to_rad(range_deg.y))
	PhysicsServer3D.hinge_joint_set_flag(hinge,PhysicsServer3D.HINGE_JOINT_FLAG_USE_LIMIT,true)
	PhysicsServer3D.hinge_joint_set_flag(hinge,PhysicsServer3D.HINGE_JOINT_FLAG_ENABLE_MOTOR,true)
	PhysicsServer3D.hinge_joint_set_param(hinge,PhysicsServer3D.HINGE_JOINT_MOTOR_MAX_IMPULSE,0.)

func servo(parent: PhysicsBody3D,target: float,torque: float,delta: float,scale: float,watts := INF) -> float:
	var ref := parent.global_basis*mount.basis
	var angle := rad_to_deg(ref.y.signed_angle_to(global_basis.y,ref*axis))
	if not hinge.is_valid(): return angle
	if scale <= 0:
		if not is_finite(brake): brake = angle
		target = brake
	else:
		brake = INF
	var speed := 3.0*scale if scale>0 else 1.0
	var error := deg_to_rad(clampf(target,range_deg.x,range_deg.y)-angle)
	var command := clampf(error*6.0,-speed,speed)
	# A braked leg is a passive, torque-limited stop. Chasing the
	# remembered angle when the ground deflects a sole feeds work back
	# into the standing linkage every frame, even with an empty pack.
	if scale <= 0. and get_meta(&"oem_cartridge").module_kind == &"leg":
		command = 0.
	# The impulse below already applies supply scale. Budget the unscaled
	# share at this tick's real commanded speed. Stall torque stays finite.
	torque = minf(torque,watts/maxf(absf(command),.001))
	PhysicsServer3D.hinge_joint_set_param(hinge,PhysicsServer3D.HINGE_JOINT_MOTOR_MAX_IMPULSE,torque*delta*(scale if scale>0 else 1.0))
	PhysicsServer3D.hinge_joint_set_param(hinge,PhysicsServer3D.HINGE_JOINT_MOTOR_TARGET_VELOCITY,command)
	return angle

## Leg links use reflected drive inertia. Add the diagonal moments of
## attached pieces, approximating each by its own oriented collision bounds.
## Accumulate about the bare link center, then shift to the combined center.
func attachment_inertia(graph: FasteningSystem) -> Vector3:
	if not graph or not fastened:
		if has_meta(&"shoe_centroid"):
			center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_AUTO
			remove_meta(&"shoe_centroid")
		return Vector3.ZERO
	var origin := Vector3.ZERO
	for child in get_children():
		if child is CollisionShape3D and child.has_meta(&"oem_pad"):
			origin = child.position
			break
	var moments := Vector3.ZERO
	var first := Vector3.ZERO
	var members := graph.connected_members(self)
	for item in members:
		if item == self or not item is InteractableObject: continue
		var box := ContainerPacking.local_bounds(item)
		var pose := global_transform.affine_inverse()*item.global_transform
		var displacement := pose*box.get_center()-origin
		var kg := graph.uncombined_mass(item)
		first += kg*displacement
		moments += kg*displacement*displacement
		for i in 3:
			var extent := pose.basis[i]*box.size[i]
			moments += kg*extent*extent/12.0
	# Jolt's automatic centroid weights the pad and added steel by
	# collision volume. That contradicts the cartridge mass distribution
	# and the parallel axis correction below. Payload-bearing assemblies
	# already receive a mass-weighted centroid from the fastening system.
	if has_meta(&"sole") and not members.any(func(item): return item.has_meta(&"machine_module")):
		center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
		center_of_mass = origin + first/mass
		set_meta(&"shoe_centroid",true)
	moments -= first*first/mass
	return Vector3.ONE*moments.dot(Vector3.ONE)-moments
