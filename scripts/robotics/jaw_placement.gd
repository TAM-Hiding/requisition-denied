extends RefCounted
## Convert view-relative movement to a bounded goal in the cartridge frame.
## Both position and angle requests go to the real joint motors.
var goal := Vector3.ZERO
var moving := false
var turn := 0.
var message := ""
var backing: PhysicsBody3D
var _seat := Transform3D.IDENTITY
var _normal := Vector3.ZERO
var _face := Vector3.ZERO
var _alignment := PlacementAlignment.new()

# Read the actual working gap. A bracing hand keeps its joint targets
# when Tab transfers control. Avoid winding up force against a stalled part.
func measure_face(grip) -> void:
	if not is_instance_valid(backing): return
	var normal := backing.global_basis*_normal
	var pose := backing.global_transform*_seat
	var gap: float = normal.dot(grip.held.to_global(_face)-pose*grip._offset-pose.basis*grip._attitude*(_face-grip._anchor))
	if absf(gap)>.13:
		reset()
		message = "Backing moved · aim again"
		return
	message = "Face gap %.1f mm · G release" % [1000.*(gap+PlacementAlignment.FACE_GAP)]
	if gap>.0245: message += " · Close gap"

func reset() -> void:
	backing = null
	moving = false
	turn = 0.
	message = ""
	_alignment.reset()

func _move(grip, world_delta: Vector3) -> void:
	backing = null
	var arm := grip.arm as VehicleModule
	var palm: Marker3D = arm.get_meta(&"oem_rig").datum
	var start := arm.to_local(palm.to_global(grip._offset))
	var shift := arm.global_basis.inverse()*world_delta
	var factor := PrecisionPlacement.response_factor(grip.held.mass,arm.rated_capacity_kg)
	var advance := shift*factor
	message = ""
	if advance.is_zero_approx(): return
	if not moving: goal = start
	moving = true
	# Limit lead over the live jaw to avoid accumulating an unreachable
	# demand at a mechanical stop, or winding up behind a wall.
	goal = start + (goal + advance - start).limit_length(.18)

func look(grip, relative: Vector2) -> void:
	var camera := grip.optics.camera as Camera3D
	var gain: float = grip.optics.actor.mouse_sensitivity * (.32 if grip.precision else .70)
	_move(grip,camera.global_basis * Vector3(relative.x,-relative.y,0.) * gain)

func scroll(grip,steps: float) -> void:
	var eye := grip.optics.camera as Camera3D
	var step: float = grip.optics.actor.placement.wheel_step
	_move(grip,-eye.global_basis.z * steps*step*(.15 if grip.precision else .5))

func rotate(grip, relative: Vector2) -> void:
	backing = null
	var placement := grip.optics.actor.placement as PrecisionPlacement
	var factor := PrecisionPlacement.response_factor(grip.held.mass,grip.arm.rated_capacity_kg)
	var horizontal := -relative.x if placement.invert_horizontal_rotation else relative.x
	var vertical := relative.y if placement.invert_vertical_rotation else -relative.y
	var angle := horizontal if absf(horizontal) > absf(vertical) else vertical
	turn = clampf(turn + angle*placement.rotation_sensitivity*factor,-.65,.65)
	moving = false
	message = ""

func align(grip, key: Key) -> void:
	backing = null
	var item := grip.held as InteractableObject
	if not item: return
	var actor: OtisController = grip.optics.actor
	if not actor.placement.mechanical_settings.values.alignment.enabled:
		message = "Alignment disabled"
		return
	var exclude: Array[RID] = [item.get_rid()]
	# The operator selects backing beyond the held part and its own
	# fingers. Other arms, the frame and intervening stock still occlude.
	for link in grip.arm.get_meta(&"oem_rig").joints:
		exclude.append(link.get_rid())
	var hit: Dictionary = grip.optics.aim_hit(8.,exclude)
	var local: bool = not hit.is_empty() and hit.normal.length_squared()>.95
	var current := item.global_basis.orthonormalized()
	var desired: Basis
	var offset := Vector3.ZERO
	var face_point := Vector3.ZERO
	if key == KEY_B:
		var normal: Vector3 = hit.normal if local else Vector3.UP
		var reference: Basis = hit.collider.global_basis.orthonormalized() if local else Basis.IDENTITY
		var square := _alignment.square_orientation(current,reference,normal,12.,local)
		if square.is_empty():
			message = "Rotate nearer to square"
			return
		desired = square.basis
	else:
		if not local:
			message = "Aim at a mating face"
			return
		var face := _alignment.mount_face(item,hit.normal)
		if face.is_empty():
			message = "No compatible mounting face"
			return
		face_point = face.point
		_alignment.mate_normal = face.normal
		_alignment.mate_heading = face.heading
		desired = _alignment.face_basis(current,-hit.normal)
		var gap: Vector3 = item.to_global(face.point)-hit.position
		if gap.length() > PlacementAlignment.MAX_FACE_APPROACH or (item.global_position-hit.position).dot(hit.normal)<-.002:
			message = "Move closer on visible side"
			return
		offset = hit.normal*(PlacementAlignment.FACE_GAP - gap.dot(hit.normal))
	if key==KEY_J:
		# The clicked point selects a plane. Preserve the in-plane position
		# and account for the actual contact, including an off-centre grip.
		var basis: Basis = desired*grip._attitude.inverse()
		var center: Vector3 = item.global_position+offset
		center += hit.normal*hit.normal.dot(current*face_point-desired*face_point)
		var goal_pose := Transform3D(basis,center+desired*grip._anchor-basis*grip._offset)
		reset()
		if hit.collider is PhysicsBody3D:
			backing = hit.collider
			_seat = backing.global_transform.affine_inverse()*goal_pose
			_normal = backing.global_basis.inverse()*hit.normal
			_face = face_point
		var error := OemLimbs.direct(grip.arm,goal_pose)
		message = "Alignment outside travel" if error>.01 else "Mating · G release"
		return
	var axis: Vector3 = grip.arm.global_basis.y * float(grip.arm.get_meta(&"oem_rig").hand)
	var rotation := (desired*current.inverse()).get_rotation_quaternion()
	var angle := (rotation.get_axis()*rotation.get_angle()).dot(axis) if rotation.get_angle()>.0001 else 0.
	if Basis(axis,angle).get_rotation_quaternion().angle_to(rotation)>.035 or absf(offset.dot(axis))>.01:
		var palm: Marker3D = grip.arm.get_meta(&"oem_rig").datum
		var basis: Basis = desired*grip._attitude.inverse()
		var goal_pose := Transform3D(basis,palm.to_global(grip._offset)+offset-basis*grip._offset)
		reset()
		var error := OemLimbs.direct(grip.arm,goal_pose)
		message = "Alignment outside travel" if error>.01 else "Aligning"
		return
	turn = clampf(angle,-.65,.65)
	moving = false
	if not offset.is_zero_approx(): _move(grip,offset)
	message = "Face approach" if key==KEY_J else "Squaring"
