extends RefCounted
## One powered jaw, one real dynamic Uni-Bolt. The machine bears the load
## through the wrist joint. No inventory mass or proxy collider while in hand.
const OWNER := &"equipped_arm"
const HEEL := FasteningTool.HANDLE_CENTER + Vector3(0,-.034,.08)
const TOOL_AXES := Basis(Vector3.LEFT,Vector3.FORWARD,Vector3.DOWN)
var arm: VehicleModule
var item: FasteningTool
var jaw: RigidBody3D
var _palm: Marker3D
var _joint: RID
var _return_time := 0.
var _pads: MeshInstance3D
var seat := Transform3D.IDENTITY

func _init(cartridge: VehicleModule) -> void:
	arm = cartridge
	_palm = arm.get_meta(&"oem_rig").datum
	jaw = _palm.get_parent()

static func offset(cartridge: VehicleModule) -> Transform3D:
	# Rubber pads extend 0.35 radii beyond the grip datum. Seat the heel
	# just outside the physical pad so releasing the lock cannot launch it.
	var gap := .036 if cartridge.stage==3 else .024
	# A lateral cartridge rotates the old jaw by a quarter turn. Index
	# the handle about the neutral grasp axis once, before locking it.
	# It must not rotate within the hand as the chassis moves.
	var neutral := OemLimbs.neutral(cartridge).basis.orthonormalized()
	var axes := TOOL_AXES
	var up := Vector3.UP.slide(neutral.y)
	if up.length_squared()>.005 and up.normalized().dot(neutral*axes.y)<.9998:
		axes = neutral.inverse()*Basis.looking_at(neutral.y,up.normalized())
	return Transform3D(axes,Vector3.UP*gap-axes*HEEL)

func grip_pose() -> Transform3D:
	return _palm.global_transform*(seat if _joint.is_valid() else offset(arm))

func _powered(machine: Dictionary,scale: float,tool: FasteningTool) -> bool:
	return is_instance_valid(arm) and is_instance_valid(jaw) and arm in machine.members \
		and machine.controlled and machine.oem_powered and machine.owner=="Remote pilot" \
		and arm.functional() and arm.rated_capacity_kg*scale>=tool.mass

func _accessible(tool: FasteningTool) -> String:
	var handle := tool.to_global(FasteningTool.HANDLE_CENTER)
	var shoulder := arm.to_global(OemLimbs.anchor(arm.stage,true,0).origin)
	if shoulder.distance_to(handle)>(1.65 if arm.stage==3 else 1.25):
		return "Move the shoulder closer to the Uni-Bolt"
	var exclude: Array[RID] = [tool.get_rid()]
	for link in arm.get_meta(&"oem_rig").joints: exclude.append(link.get_rid())
	if not tool.system.cast(_palm.global_position,handle,exclude,true,3).is_empty():
		return "Clear the path from the jaw to the handle"
	return ""

func equip(tool: FasteningTool,machine: Dictionary,from_socket := false) -> String:
	if not preload("res://scripts/robotics/arm_capability.gd").tool(arm): return "No tool coupling"
	if _joint.is_valid(): return "Stow or drop the equipped gun first"
	if not is_instance_valid(tool) or tool.state!=InteractableObject.State.WORLD \
			or tool.fastened or tool.storage_owner or tool.equipment_owner or tool.freeze \
			or tool.has_meta(OWNER) or tool.has_meta(CraneRigging.ATTACHED_META):
		return "Uni-Bolt is not free"
	if not _powered(machine,machine.oem_scale,tool): return "Insufficient grip power"
	if not from_socket:
		var reason := _accessible(tool)
		if not reason.is_empty(): return reason
	seat = offset(arm)
	var pose := _palm.global_transform*seat
	var clearance := PlacementClearance.new()
	if not clearance.configure(tool) or not clearance.physically_clear(pose):
		return "Clear space in front of the jaw"
	# Commit only after checking the full gun envelope. From here the
	# solver alone carries the gun, including impulses against the barrel.
	item = tool
	_return_time = 0.
	item.set_meta(OWNER,arm)
	item.lock_rotation = false
	item.global_transform = pose
	item.linear_velocity = ContactPush.point_velocity(jaw,pose.origin)
	item.angular_velocity = jaw.angular_velocity
	item.sleeping = false
	item.system.sync_body_transform(item)
	item.reset_physics_interpolation()
	_joint = PhysicsServer3D.joint_create()
	var handle_frame := Transform3D(Basis.IDENTITY,FasteningTool.HANDLE_CENTER)
	PhysicsServer3D.joint_make_hinge(_joint,jaw.get_rid(),_palm.transform*seat*handle_frame,item.get_rid(),handle_frame)
	PhysicsServer3D.hinge_joint_set_param(_joint,PhysicsServer3D.HINGE_JOINT_LIMIT_LOWER,0.)
	PhysicsServer3D.hinge_joint_set_param(_joint,PhysicsServer3D.HINGE_JOINT_LIMIT_UPPER,0.)
	PhysicsServer3D.hinge_joint_set_flag(_joint,PhysicsServer3D.HINGE_JOINT_FLAG_USE_LIMIT,true)
	PhysicsServer3D.joint_disable_collisions_between_bodies(_joint,true)
	_fit_pads()
	return ""

func _fit_pads() -> void:
	# The stock handle sits inside the single box collider. Project two
	# lined fingers from the existing jaw pads to the actual handle.
	var s := preload("res://scripts/visual/formed.gd").new()
	for side: float in [-1,1]:
		s.round_box(Vector3(.026*side,-.023,.045),Vector3(.010,.036,.106),&"machined",.003)
		s.round_box(Vector3(.020*side,-.023,.005),Vector3(.004,.025,.024),&"rubber",.001)
		s.block(Vector3(.032*side,-.023,.064),Vector3(.002,.020,.012),&"yellow")
	_pads = s.fit(jaw,"HandlePads","ma_handle_pads")
	_pads.transform = _palm.transform*seat*Transform3D(Basis.IDENTITY,FasteningTool.HANDLE_CENTER)

func stow() -> void:
	release()
	# Unload the wrist and return from the work surface using the normal
	# motors. A new job can replace the targets immediately.
	OemLimbs.home(arm)
	_return_time = .45

func returning() -> bool:
	return _return_time>0.

func tick(machine: Dictionary,scale: float,delta: float) -> String:
	_return_time = maxf(0.,_return_time-delta)
	if not _joint.is_valid(): return ""
	if not is_instance_valid(item) or not _powered(machine,scale,item):
		release()
		return "Grip lost power · Uni-Bolt released"
	if item.state!=InteractableObject.State.WORLD or item.fastened or item.freeze or item.get_meta(OWNER,null)!=arm:
		release()
		return "Uni-Bolt disconnected"
	return ""

func drop() -> String:
	if not is_instance_valid(item): return "No equipped tool"
	var clearance := PlacementClearance.new()
	if not clearance.configure(item) or not clearance.release_clear(item.global_transform):
		return "Move the Uni-Bolt clear before dropping"
	release()
	return ""

func release() -> void:
	_return_time = 0.
	_disconnect(_joint,item,_pads)
	_joint = RID()
	item = null
	_pads = null

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE: _disconnect(_joint,item,_pads)

static func _disconnect(joint: RID,tool,pads) -> void:
	if is_instance_valid(pads): pads.free()
	if joint.is_valid():
		if is_instance_valid(tool): PhysicsServer3D.joint_disable_collisions_between_bodies(joint,false)
		PhysicsServer3D.free_rid(joint)
	if is_instance_valid(tool):
		tool.remove_meta(OWNER)
		if not tool.freeze: tool.sleeping = false
