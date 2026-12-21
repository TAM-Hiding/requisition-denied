class_name HeldItemPresentation
extends Node
## Collision queries affect only a frozen held model, never the camera or player.
enum Pose { NORMAL, LOWERED }
signal hammer_contact(target: PhysicsBody3D)
const STRIKE_SECONDS := 0.32
const CONTACT_SECONDS := 0.145
const FP_UPPER_REST := 0.45
var _contact_target: WeakRef
var _contact_normal := Vector3.ZERO
var _strike_point: Variant
var _hammer_face := Vector3.ZERO
var _sleeve: Node3D
var _upper_arm: Node3D
var _upper_length := 0.27
var _lower_length := 0.31
var requested_pose: Pose = Pose.NORMAL
var pose_blend: float = 0.0
var aim_requested := false
var station_active := false
var aim_blend := 0.0
var lateral_shift: float = 0.0
var item: InteractableObject
var actor: OtisController
var anchor: Node3D
var profile: HeldItemProfile
var strike_time := 0.0
var extension: float = 1.0
var obstructed: bool = false
var _previous_origin: Vector3
var _previous_valid: bool = false
var _at_prone_grip := false
var _sweep_envelope: SphereShape3D
var first_person_hand: Node3D

func request_pose(pose: Pose) -> void:
	requested_pose = pose

func configure(owner_actor: OtisController, equipment_anchor: Node3D) -> void:
	actor = owner_actor
	anchor = equipment_anchor
	process_priority = 5

func track(held: InteractableObject) -> void:
	cancel_strike()
	if is_instance_valid(first_person_hand):
		first_person_hand.hide()
		first_person_hand.queue_free()
	first_person_hand = null
	_sleeve = null
	_upper_arm = null
	item = held
	var face := held.get_node_or_null("StrikingFace") as MeshInstance3D
	if face != null and face.mesh is CylinderMesh:
		_hammer_face = face.transform * (Vector3.DOWN * (face.mesh as CylinderMesh).height * 0.5)
	profile = held.definition.held_profile
	if profile == null:
		profile = HeldItemProfile.new()
		var collider := held.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if collider != null:
			profile.envelope = collider.shape
			profile.envelope_transform = collider.transform
	extension = 1.0
	lateral_shift = 0
	_previous_valid = false
	_sweep_envelope = SphereShape3D.new()
	if profile.envelope != null:
		var bounds := profile.envelope.get_debug_mesh().get_aabb()
		var corner := bounds.position.abs().max(bounds.end.abs())
		_sweep_envelope.radius = (corner * profile.envelope_transform.basis.get_scale().abs()).length() + profile.envelope_transform.origin.length()
	if held.definition.grip != null:
		var rig := actor.get_node("ICF01_Wayfarer") as WayfarerRig
		first_person_hand = InventoryPreview.copy_visual(rig.right_grip().get_parent(), anchor)
		EquipmentGrip.pose_hand(first_person_hand, held.definition.grip)
		var forearm: Node3D = rig.limbs[1].forearm
		var wrist := forearm.get_node("WristConnection") as Node3D
		_sleeve = Node3D.new()
		first_person_hand.add_child(_sleeve)
		_lower_length = wrist.position.length()
		_upper_length = (forearm.get_parent() as Node3D).position.length()
		_sleeve.transform = (wrist.transform * Transform3D(WayfarerRig.occupied_wrist(), Vector3.ZERO)).affine_inverse()
		for part in forearm.get_children():
			if part is MeshInstance3D:
				InventoryPreview.copy_visual(part, _sleeve)
		if held.definition.properties.get("workshop_kind") == &"hammer":
			_upper_arm = Node3D.new()
			_sleeve.add_child(_upper_arm)
			for part in rig.limbs[1].shoulder.get_children():
				if part is MeshInstance3D:
					InventoryPreview.copy_visual(part, _upper_arm)
		for mesh: MeshInstance3D in first_person_hand.find_children("*", "MeshInstance3D", true, false):
			mesh.layers = WayfarerRig.FIRST_PERSON_ITEM
	update_pose(0)
	update_first_person_hand()

func clear() -> void:
	cancel_strike()
	if is_instance_valid(first_person_hand):
		first_person_hand.hide()
		first_person_hand.queue_free()
	first_person_hand = null
	_sleeve = null
	_upper_arm = null
	item = null
	profile = null
	_at_prone_grip = false
	_previous_valid = false
	obstructed = false
	extension = 1.0

func _process(delta: float) -> void:
	# Runs after input and physics, before rendering: rotation is checked even
	# on render frames between physics ticks, including sudden camera turns.
	update_pose(delta)
	var transfer := actor.equipment.holster
	if transfer.active() and transfer.item==item and is_instance_valid(item) and item.visible and not station_active:
		var rig := actor.equipment.rig()
		var socket := actor.equipment.transfer_socket(rig)
		var alignment := WorkshopEquipmentVisual.grip_basis(item)
		var model := socket.global_transform * Transform3D(alignment,-(alignment*WorkshopEquipmentVisual.grip_center(item)))
		var mix := smoothstep(transfer.PASS,transfer.FINISH,transfer.clock)
		if actor.camera.is_current() and not uses_prone_grip():
			# Keep the grasp at the socket until the handle clears retention.
			# The view hand then comes up below the sightline. The outside
			# camera still sees the complete articulated wrist pass.
			var ready := item.global_transform
			var lower := ready
			lower.origin += actor.camera.global_basis*Vector3(-.035,-.112,.107)
			# A small cant keeps an inverted belt tool on one rotation arc.
			lower.basis = Basis(actor.camera.global_basis.z,-.12)*ready.basis
			var carry := smoothstep(transfer.CONTACT+.10,transfer.PASS-.09,transfer.clock)
			model = model.interpolate_with(lower,carry)
		model = model.interpolate_with(item.global_transform,mix)
		if prone_pose_clear(model): item.global_transform = model
		else: item.hide()
	update_first_person_hand()

func update_first_person_hand() -> void:
	if not is_instance_valid(first_person_hand):
		return
	var show_hand := is_instance_valid(item) and item.visible and actor.camera.is_current() and not station_active and not uses_prone_grip()
	first_person_hand.visible = show_hand
	if show_hand:
		var grip := first_person_hand.get_node("ToolAlignment") as Node3D
		var socket := Transform3D(WorkshopEquipmentVisual.grip_basis(item).inverse(), WorkshopEquipmentVisual.grip_center(item))
		first_person_hand.global_transform = item.global_transform * socket * grip.transform.affine_inverse()
		if is_instance_valid(_upper_arm):
			var angles := hammer_angles(false)
			_sleeve.basis = WayfarerRig.occupied_wrist().inverse() * Basis(Vector3.RIGHT, -angles.z)
			if _strike_point is Vector3 and strike_time > 0:
				# As the hand crosses the sightline, keep the elbow to the
				# operator's right and the shoulder out of the eye line.
				var eye_up := first_person_hand.global_basis.inverse() * actor.camera.global_basis.y
				_sleeve.basis = Basis(eye_up.normalized(), 0.74 * contact_guide()) * _sleeve.basis
			_sleeve.position = _sleeve.basis * Vector3.UP * _lower_length
			_upper_arm.basis = Basis(Vector3.RIGHT, -(PI / 2 - FP_UPPER_REST + angles.y))
			_upper_arm.position = _upper_arm.basis * Vector3.UP * _upper_length

func set_station_active(active: bool) -> void:
	station_active = active
	if active:
		cancel_strike()
	_previous_valid = false
	if active and is_instance_valid(item):
		item.hide()
	elif not active:
		update_pose(0.0)
	update_first_person_hand()

func query(shape: Shape3D, transform: Transform3D, motion: Vector3 = Vector3.ZERO) -> PhysicsShapeQueryParameters3D:
	var parameters := PhysicsShapeQueryParameters3D.new()
	parameters.shape = shape
	parameters.transform = transform
	parameters.motion = motion
	parameters.margin = profile.clearance_margin
	parameters.collision_mask = 1
	parameters.exclude = [actor.get_rid(), item.get_rid()]
	return parameters

func pose_origin_camera() -> Vector3:
	var base := actor.camera.to_local(anchor.global_position)
	var normal := base + profile.lowered_offset * pose_blend
	if item is FasteningTool:
		return FasteningTool.sight_pose(aim_blend)
	if item.definition.grip == null or not item.definition.grip.camera_aligned:
		return normal
	var grip := WorkshopEquipmentVisual.grip_center(item)
	# The grip follows the arc of two hinged links about a fixed shoulder.
	var angles := hammer_angles(false)
	var upper := Vector3.DOWN * _upper_length
	var lower := Vector3.DOWN * _lower_length
	var reach := upper.rotated(Vector3.RIGHT, FP_UPPER_REST + angles.x) - upper.rotated(Vector3.RIGHT, FP_UPPER_REST)
	reach += lower.rotated(Vector3.RIGHT, PI / 2 + angles.x + angles.y) - lower.rotated(Vector3.RIGHT, PI / 2)
	var model_basis := actor.camera.global_basis.inverse() * presentation_basis()
	var origin := normal + reach - model_basis * grip
	if _strike_point is Vector3 and strike_time > 0:
		var face := origin + model_basis * _hammer_face
		var target := actor.camera.to_local(_strike_point)
		# Move across the sightline as the elbow opens. Distant interactions
		# keep a bounded arm reach, and the regular volume sweep stops at walls.
		if target.z < -0.01:
			var depth := clampf(target.z + 0.012, face.z - 0.16, face.z + 0.06)
			origin += (target * (depth / target.z) - face) * contact_guide()
	return origin

func contact_guide() -> float:
	var elapsed := STRIKE_SECONDS - strike_time
	return smoothstep(0.045, CONTACT_SECONDS, elapsed) * (1.0 - smoothstep(0.178, STRIKE_SECONDS, elapsed))

func sight_replaces_crosshair() -> bool:
	if uses_prone_grip() or not aim_requested or aim_blend < 0.999 or not is_instance_valid(item) or not item.visible:
		return false
	var tip := actor.camera.to_local(item.to_global(FasteningTool.REAR_SIGHT_TIP))
	return absf(tip.x) < 0.001 and absf(tip.y) < 0.001 and -tip.z > actor.camera.near + 0.01

func cancel_strike() -> void:
	strike_time = 0
	_contact_target = null
	_contact_normal = Vector3.ZERO
	_strike_point = null

func start_hammer(hit: Dictionary) -> void:
	if strike_time > 0:
		return
	strike_time = STRIKE_SECONDS
	var target := hit.get("collider") as PhysicsBody3D
	_contact_target = weakref(target) if target != null else null
	_contact_normal = hit.get("normal", Vector3.ZERO)
	_strike_point = hit.get("position")

func _physics_process(delta: float) -> void:
	if strike_time <= 0:
		return
	var before := STRIKE_SECONDS - strike_time
	strike_time = maxf(0, strike_time - delta)
	if before < CONTACT_SECONDS and STRIKE_SECONDS - strike_time >= CONTACT_SECONDS and _contact_target != null:
		var target := _contact_target.get_ref() as PhysicsBody3D
		_contact_target = null
		if is_instance_valid(target):
			hammer_contact.emit(target)

## Shoulder, elbow and wrist offsets, in radians. The shoulder leads forward
## slightly while the elbow unfolds. A held impact frame precedes recovery.
func hammer_angles(exterior: bool) -> Vector3:
	if strike_time <= 0 or not is_instance_valid(item) or item.definition.properties.get("workshop_kind") != &"hammer":
		return Vector3.ZERO
	var t := STRIKE_SECONDS - strike_time
	var windup := Vector3(-0.06, 0.96, 0.09)
	var floor_weight := clampf(_contact_normal.dot(Vector3.UP), 0.0, 1.0)
	var direction := -_contact_normal
	var frame := actor.global_basis if exterior else actor.camera.global_basis
	var surface_pitch := asin(clampf((frame.inverse() * direction).y, -1.0, 1.0))
	var shoulder := lerpf(0.34, 0.17, floor_weight)
	var wrist := lerpf(-0.04, -0.16, floor_weight)
	var rest_pitch := 0.38 + 0.83 - PI / 2 if exterior else 0.0
	var elbow := clampf(surface_pitch - rest_pitch - shoulder - wrist, -0.72, 0.22)
	var impact := Vector3(shoulder, elbow, wrist)
	if t < 0.072:
		return windup * smoothstep(0, 0.072, t)
	if t < CONTACT_SECONDS:
		return windup.lerp(impact, smoothstep(0.072, CONTACT_SECONDS, t))
	return impact * (1.0 - smoothstep(0.178, STRIKE_SECONDS, t))

func presentation_basis() -> Basis:
	var aligned := item.definition.grip != null and item.definition.grip.pose in [EquipmentGrip.Pose.POWER, EquipmentGrip.Pose.TRIGGER]
	var frame := actor.camera.global_basis if item is FasteningTool or aligned else anchor.global_basis
	var angles := hammer_angles(false)
	frame *= Basis(Vector3.RIGHT, angles.x + angles.y + angles.z)
	return frame * WorkshopEquipmentVisual.grip_basis(item)

func retraction_origin_camera(normal: Vector3, amount: float, depth: float = 1.0) -> Vector3:
	var direction := -1.0 if normal.x >= 0 else 1.0
	return normal + profile.retraction_offset * depth + Vector3(direction * amount, 0, 0)

func volume_clear(space: PhysicsDirectSpaceState3D, origin: Vector3) -> bool:
	var transform := Transform3D(presentation_basis(), origin) * profile.envelope_transform
	return space.intersect_shape(query(profile.envelope, transform), 1).is_empty()

func travel_limit(space: PhysicsDirectSpaceState3D, retracted: Vector3, normal: Vector3, extra_margin: float = 0) -> float:
	var start := Transform3D(presentation_basis(), retracted) * profile.envelope_transform
	var parameters := query(profile.envelope, start, normal - retracted)
	parameters.margin += extra_margin
	# An enlarged anticipation volume may overlap at the safe retracted end.
	if not space.intersect_shape(parameters, 1).is_empty():
		return 1.0 if extra_margin > 0 else 0.0
	var fraction: float = space.cast_motion(parameters)[0]
	var allowed := maxf(0, fraction - 0.015) if fraction < 1 else 1.0
	var sphere := query(_sweep_envelope, Transform3D(Basis.IDENTITY, retracted), normal - retracted)
	sphere.margin += extra_margin
	if space.intersect_shape(sphere, 1).is_empty():
		var sphere_fraction: float = space.cast_motion(sphere)[0]
		if sphere_fraction < 1:
			allowed = minf(allowed, maxf(0, sphere_fraction - 0.015))
	return allowed

func uses_prone_grip() -> bool:
	return is_instance_valid(item) and item.state == InteractableObject.State.HELD and actor.locomotion != null \
		and actor.locomotion.posture == OtisLocomotion.Posture.PRONE

func prone_grip_pose() -> Transform3D:
	var rig := actor.get_node("ICF01_Wayfarer") as WayfarerRig
	var grip := rig.right_grip()
	var basis := WorkshopEquipmentVisual.grip_basis(item)
	return grip.global_transform * Transform3D(basis, -(basis * WorkshopEquipmentVisual.grip_center(item)))

func prone_pose_clear(pose: Transform3D) -> bool:
	if profile == null or profile.envelope == null:
		return false
	var parameters := query(profile.envelope, pose * profile.envelope_transform)
	parameters.collision_mask = actor.collision_mask
	return actor.get_world_3d().direct_space_state.intersect_shape(parameters, 1).is_empty()

func update_prone_pose() -> void:
	var transform := prone_grip_pose()
	# Keep the owned instance aligned even if its blocked pose is hidden.
	item.global_transform = transform
	if prone_pose_clear(transform):
		item.show()
		extension = 1.0
		obstructed = false
	else:
		item.hide()
		extension = 0.0
		obstructed = true

func update_pose(delta: float) -> void:
	# Pose requests persist even while an item is stowed; ownership never changes.
	var speed: float = profile.pose_transition_speed if profile != null else 8.0
	var target := 1.0 if requested_pose == Pose.LOWERED else 0.0
	pose_blend = lerpf(pose_blend, target, 1.0 - exp(-speed * maxf(0, delta)))
	aim_blend = FasteningTool.sight_blend(aim_blend, aim_requested, delta)
	if absf(pose_blend - target) < 0.0001:
		pose_blend = target
	if not is_instance_valid(item) or item.state != InteractableObject.State.HELD:
		return
	if station_active:
		item.hide()
		return
	if profile.envelope == null:
		item.hide()
		obstructed = true
		return
	var prone := uses_prone_grip()
	if prone != _at_prone_grip:
		_at_prone_grip = prone
		_previous_valid = false
		extension = 1.0
		lateral_shift = 0.0
	if prone:
		update_prone_pose()
		return
	var space := actor.get_world_3d().direct_space_state
	var normal_camera := pose_origin_camera()
	var normal := actor.camera.to_global(normal_camera)
	var required_shift: float = 0.0
	var depth: float = -1.0
	# Prefer backward-only travel. If an obstacle is behind the elbow, use a
	# shorter clear path rather than hiding a tool whose normal pose is clear.
	for candidate_depth in [1.0, 0.75, 0.5, 0.25, 0.0]:
		if volume_clear(space, actor.camera.to_global(retraction_origin_camera(normal_camera, 0, candidate_depth))):
			depth = candidate_depth
			break
	if depth < 0:
		for candidate_depth in [1.0, 0.75, 0.5, 0.25, 0.0]:
			var fallback := actor.camera.to_global(retraction_origin_camera(normal_camera, profile.lateral_clearance_limit, candidate_depth))
			if not volume_clear(space, fallback):
				continue
			depth = candidate_depth
			var low: float = 0
			var high := profile.lateral_clearance_limit
			for step in range(7):
				var middle := (low + high) * 0.5
				if volume_clear(space, actor.camera.to_global(retraction_origin_camera(normal_camera, middle, depth))):
					high = middle
				else:
					low = middle
			required_shift = high
			break
	if depth < 0:
		item.hide()
		extension = 0
		obstructed = true
		_previous_valid = false
		return
	# Ease lateral recovery, but never interpolate through a blocked volume.
	lateral_shift = maxf(required_shift, move_toward(lateral_shift, required_shift, delta * 0.8))
	var retracted := actor.camera.to_global(retraction_origin_camera(normal_camera, lateral_shift, depth))
	var allowed := travel_limit(space, retracted, normal)
	var anticipated := minf(allowed, travel_limit(space, retracted, normal, profile.anticipation_margin))
	var rate := profile.retract_speed if anticipated < extension else profile.restore_speed
	extension = minf(allowed, move_toward(extension, anticipated, rate * maxf(0, delta)))
	if absf(extension - anticipated) < 0.0001:
		extension = anticipated
	var position := retracted.lerp(normal, extension)
	if _previous_valid and position.distance_squared_to(_previous_origin) > 0.000001:
		# A conservative sphere covers rotation and travel between rendered poses.
		var sweep := query(_sweep_envelope, Transform3D(Basis.IDENTITY, _previous_origin), position - _previous_origin)
		if space.cast_motion(sweep)[0] < 1.0:
			extension = 0
			position = retracted
	if not volume_clear(space, position):
		item.hide()
		extension = 0
		obstructed = true
		_previous_valid = false
		return
	item.global_transform = Transform3D(presentation_basis(), position)
	item.show()
	obstructed = extension < 0.999 or lateral_shift > 0.001
	_previous_origin = position
	_previous_valid = true
