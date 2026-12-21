extends InteractableObject
## Hinge frames are stored relative to the physical mounting cartridge,
## then mapped onto the active rigid solver whenever its island changes.
var hinge: RID
var mount: Transform3D
var axis: Vector3
var range_deg: Vector2
var brake := INF
var commanded_w := 0.
var solver: PhysicsBody3D
var socket: Transform3D
var rate := 3.
var response := 6.
var hold_nm := 0.

func _ready() -> void:
	super()
	lock_rotation = false
	max_contacts_reported = 8
	angular_damp = .45

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and hinge.is_valid():
		PhysicsServer3D.free_rid(hinge)

func bind_hinge(parent: PhysicsBody3D,frame: Transform3D) -> void:
	solver = parent
	socket = frame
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
	var speed := rate*scale if scale>0 else 1.0
	var error := deg_to_rad(clampf(target,range_deg.x,range_deg.y)-angle)
	if hold_nm>0.: speed = minf(speed,watts/hold_nm)
	var command := clampf(error*response,-speed,speed)
	# A braked leg is a passive, torque-limited stop. Chasing the
	# remembered angle when the ground deflects a sole feeds work back
	# into the standing linkage every frame, even with an empty pack.
	if scale <= 0. and (get_meta(&"oem_cartridge").module_kind == &"leg" or get_meta(&"oem_cartridge").get_meta(&"oem_rig").has("swing")):
		command = 0.
	# The impulse below already applies supply scale. Budget the unscaled
	# share at this tick's real commanded speed. Stall torque stays finite.
	torque = minf(torque,watts/maxf(absf(command),.001))
	commanded_w = absf(command)*torque*scale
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

# Reuse the existing link RID and pivot. Jolt's first rotation is twist X,
# preceded by swing about Y/Z. Suppress Y swing on the shoulder trunnion.
func bind_spatial() -> void:
	PhysicsServer3D.joint_disable_collisions_between_bodies(hinge,false)
	PhysicsServer3D.joint_make_generic_6dof(hinge,solver.get_rid(),socket,get_rid(),Transform3D.IDENTITY)
	PhysicsServer3D.joint_disable_collisions_between_bodies(hinge,true)
	var spans := Vector3(72,0,82) if name == &"Pivot0" else Vector3(175,175,175)
	if get_meta(&"oem_cartridge").module_kind==&"leg":
		# Hip yaw and roll share a swing cone. Ankle has a single roll
		# trunnion, with a narrow margin to absorb contact deflection.
		spans = Vector3(108,45,34) if name==&"Pivot0" else Vector3(92,2,34)
	for i in 3:
		PhysicsServer3D.generic_6dof_joint_set_flag(hinge,i,PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_LINEAR_LIMIT,true)
		for param in [PhysicsServer3D.G6DOF_JOINT_LINEAR_LOWER_LIMIT,PhysicsServer3D.G6DOF_JOINT_LINEAR_UPPER_LIMIT]:
			PhysicsServer3D.generic_6dof_joint_set_param(hinge,i,param,0.)
		PhysicsServer3D.generic_6dof_joint_set_param(hinge,i,PhysicsServer3D.G6DOF_JOINT_ANGULAR_LOWER_LIMIT,-deg_to_rad(spans[i]))
		PhysicsServer3D.generic_6dof_joint_set_param(hinge,i,PhysicsServer3D.G6DOF_JOINT_ANGULAR_UPPER_LIMIT,deg_to_rad(spans[i]))
		PhysicsServer3D.generic_6dof_joint_set_flag(hinge,i,PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_ANGULAR_LIMIT,true)
		PhysicsServer3D.generic_6dof_joint_set_flag(hinge,i,PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_ANGULAR_MOTOR,true)
		PhysicsServer3D.generic_6dof_joint_set_param(hinge,i,PhysicsServer3D.G6DOF_JOINT_ANGULAR_MOTOR_FORCE_LIMIT,0.)

func spatial_servo(target: Basis,torque: float,scale: float,watts: float) -> Vector3:
	var live := ((solver.global_basis*socket.basis).inverse()*global_basis).orthonormalized()
	# Jolt's angular motor is expressed in the rotating child frame and
	# positive velocity drives clockwise. A zero command is a passive brake.
	var q := (target.inverse()*live).get_rotation_quaternion()
	if q.w < 0.: q = -q
	var omega := (Vector3(q.x,q.y,q.z)*20.).limit_length(1.5*scale)
	# Reserve lifting torque across the shoulder gearbox, even when yaw
	# and pitch run together. Otherwise a loaded wrist can sag onto the
	# chassis as soon as the controller requests a large upward swing.
	if name == &"Pivot0": omega /= maxf(1.,omega.abs().dot(Vector3.ONE)/1.05)
	# Each component shares the same finite gearbox torque and input power.
	# Bound sum(abs(omega[i])*motor_limit) even at a diagonal stall.
	var cap := minf(torque/sqrt(3.),watts/maxf(.001,omega.abs().dot(Vector3.ONE)))
	commanded_w = cap*omega.abs().dot(Vector3.ONE)*scale
	for i in 3:
		PhysicsServer3D.generic_6dof_joint_set_param(hinge,i,PhysicsServer3D.G6DOF_JOINT_ANGULAR_MOTOR_FORCE_LIMIT,cap*(scale if scale>0 else 1.))
		PhysicsServer3D.generic_6dof_joint_set_param(hinge,i,PhysicsServer3D.G6DOF_JOINT_ANGULAR_MOTOR_TARGET_VELOCITY,omega[i])
	return live.get_euler(EULER_ORDER_ZXY)*180./PI

func leg_servo(target: Basis,torque: float,scale: float,watts: float,ratio := Vector3.ONE) -> Vector3:
	var live := ((solver.global_basis*socket.basis).inverse()*global_basis).orthonormalized()
	var q := (target.inverse()*live).get_rotation_quaternion()
	if q.w<0.: q = -q
	var omega := (Vector3(q.x,q.y,q.z)*(2.*response)).limit_length(rate*scale)
	# Leg transmissions share the available power between the three
	# rotating axes. At rest the motor becomes a limited passive brake.
	if watts<=0.:
		omega = Vector3.ZERO
	elif hold_nm>0.:
		omega /= maxf(1.,omega.abs().dot(ratio)*hold_nm/watts)
	var demand := omega.abs().dot(ratio)
	var cap := minf(torque,watts/maxf(.001,demand))
	commanded_w = cap*demand*scale
	for i in 3:
		PhysicsServer3D.generic_6dof_joint_set_param(hinge,i,PhysicsServer3D.G6DOF_JOINT_ANGULAR_MOTOR_FORCE_LIMIT,cap*ratio[i]*(scale if scale>0 else 1.))
		PhysicsServer3D.generic_6dof_joint_set_param(hinge,i,PhysicsServer3D.G6DOF_JOINT_ANGULAR_MOTOR_TARGET_VELOCITY,omega[i])
	return live.get_euler(EULER_ORDER_YZX)*180./PI
