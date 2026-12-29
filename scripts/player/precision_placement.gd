class_name PrecisionPlacement
extends Node
## Both interaction lifecycles share the same camera-relative placement solver.
signal grab_feedback(message: String)
const HOLD_THRESHOLD_USEC := 200000
# Selected by the eye and fastener rays. A frozen precision preview must
# never become an infinite-mass support for a dynamic vehicle or crane load.
const WORKPIECE_LAYER := 1 << 10
const FACE_CONTACT_FRACTION := 0.025
const MIN_RESPONSE := 0.30
@export var minimum_distance := 0.45
@export var maximum_distance := 3.0
@export var initial_distance := 1.35
@export var wheel_step := 0.15
@export var follow_speed := 20.0
@export_range(0.001, 0.03, 0.001) var rotation_sensitivity := 0.009
@export var invert_horizontal_rotation := false
@export var invert_vertical_rotation := false
const MAX_TRACKBALL_PACKET := 0.75
const MAX_PENDING_TURNS := 24
const MAX_ROTATION_STEP := 0.035

var distance := 1.35
var rotating := false
var valid := false
var _pressed_at := -1
var _hold_consumed := false
var _trackball_cursor := Vector2.ZERO
var _pending_turns: Array[Quaternion] = []
var pickup_debug := false
var last_grab_feedback := ""
var _grab_system: FasteningSystem
var _grab_revision := -1
var alignment := PlacementAlignment.new()
var mechanical_settings := MechanicalInteractionSettings.new()
var _seating_socket: MechanicalMount
var _seating_path: Array[Transform3D] = []
var _seating_elapsed := 0.0
var _seating_duration := 0.0
var _seating_turn_fraction := 0.0
var _grab_candidate: InteractableObject
var _grab: InteractableObject
var _world_anchor: Variant = null
var _resume_offset := Vector3.ZERO
var _recovering_stock := false
var _grip_offset_m := 0.0
var _drag := preload("res://scripts/player/supported_manipulation.gd").new()
var _supported := false
var _supported_was_locked := false
var _world_layer := 1
var _world_mask := 1
var _contact_spent_frame := -1
var contact_impulse_ns := 0.0
var contact_body := ""
var input_suspended := false
var _clearance: PlacementClearance
@onready var actor: OtisController = get_parent() as OtisController

func is_active() -> bool:
	return actor.equipment.placing or is_grabbing()

func is_grabbing() -> bool:
	return is_instance_valid(_grab)

func is_supported_grab() -> bool:
	return is_grabbing() and _supported

# Capture relative island transforms only for a suspended precision lift.
# Floor drags keep every joint live.
var _partners := {}
var _grab_members: Array[PhysicsBody3D] = []

func _load_kg(item: RigidBody3D) -> float:
	var kg := item.mass
	if item == _grab:
		# A supported drag leaves the other solvers live. Re-evaluate their
		# combined load if carried gear or actuator capacity changes.
		if _supported:
			var network := actor.get_parent().get("machines") as MachineNetwork
			if network: return network.assembly(item).mass_kg
		for other in _partners:
			if is_instance_valid(other): kg += other.mass
	return kg

func _sync_lift(item: RigidBody3D) -> void:
	for other in _partners:
		if is_instance_valid(other):
			other.global_transform = item.global_transform * _partners[other].offset

func suspended_mass_kg() -> float:
	if is_grabbing():
		return 0.0 if _supported else _load_kg(_grab)
	if actor.equipment.placing and is_instance_valid(actor.equipment.held_item()):
		return actor.equipment.held_item().mass
	return 0.0

func load_fraction() -> float:
	return clampf(suspended_mass_kg() / maxf(lift_capacity(), 0.001), 0.0, 1.0)

func lift_capacity() -> float:
	return actor.chassis.effective(AndroidChassis.Attribute.LIFT_KG)

func carried_gear_kg() -> float:
	return actor.equipment.equipped_mass_kg() + actor.equipment.inventory_mass_kg()

func available_capacity(offset_m := 0.0) -> float:
	return actor.chassis.available_lift(carried_gear_kg(), offset_m)

func manipulation_capacity() -> float:
	if is_grabbing():
		return available_capacity(_grip_offset_m)
	# Owned hand equipment already contributes to the gear load.
	var held := actor.equipment.held_item()
	return actor.chassis.available_lift(carried_gear_kg() - (held.mass if held != null else 0.0))

static func response_factor(mass_kg: float, capacity_kg: float) -> float:
	return lerpf(1.0, MIN_RESPONSE, clampf(mass_kg / maxf(capacity_kg, 0.001), 0.0, 1.0))

func press_drop(now: int = -1) -> void:
	if input_suspended or is_seating():
		return
	_pressed_at = Time.get_ticks_usec() if now < 0 else now
	_hold_consumed = false
	_grab_candidate = null
	if not is_active() and (actor.equipment.held_item() == null or actor.equipment.held_item() is FasteningTool):
		var target := actor.target_hit().get("collider") as InteractableObject
		if is_instance_valid(target) and (target.fastened or target.mobility() != ObjectDefinition.Mobility.FIXED):
			_grab_candidate = target

func advance_drop(now: int = -1) -> void:
	if now < 0:
		now = Time.get_ticks_usec()
	if _pressed_at < 0 or _hold_consumed or now - _pressed_at < HOLD_THRESHOLD_USEC:
		return
	_hold_consumed = true
	if is_instance_valid(_grab_candidate):
		begin_world(_grab_candidate)
	elif not is_active():
		if actor.equipped_tool() != null:
			report_grab("Aim at movable stock or a free assembly and hold G.")
		else:
			begin()

func release_drop(now: int = -1) -> void:
	if _pressed_at < 0:
		return
	advance_drop(now)
	var tapped := not _hold_consumed
	clear_gesture()
	if tapped:
		if is_active():
			confirm()
		elif actor.equipment.held_item() != null and actor.equipped_tool() == null:
			actor.equipment.drop()

func clear_gesture() -> void:
	_grab_candidate = null
	_pressed_at = -1
	_hold_consumed = false

func begin() -> bool:
	var item := actor.equipment.held_item()
	if input_suspended or item == null or item is FasteningTool or is_active():
		return false
	var clearance := PlacementClearance.new()
	if not clearance.configure(item) or not clearance.clear(item.global_transform, 1):
		actor.equipment.result(false, "Move to clear space before placing.")
		return false
	if not actor.equipment.begin_placement():
		return false
	alignment.reset()
	_clearance = clearance
	distance = clampf(initial_distance, minimum_distance, maximum_distance)
	set_rotating(false)
	valid = false
	return true

func report_grab(message: String) -> void:
	last_grab_feedback = message
	if not message.is_empty():
		grab_feedback.emit(message)

func begin_world(target: InteractableObject) -> bool:
	if actor.awakening and actor.awakening.arms_out == 2:
		report_grab("Both hand drives offline. Use the service cradle.")
		return false
	if actor.physical_grip.active or input_suspended or is_active():
		report_grab("Finish the current interaction before moving another object.")
		return false
	var hit := actor.target_hit()
	if not is_instance_valid(target) or hit.get("collider") != target:
		report_grab("The target is out of reach or sight.")
		return false
	var root_body := target.assembly_root()
	if not is_instance_valid(root_body):
		report_grab("Invalid assembly state. No live physics root.")
		return false
	if root_body.has_meta(CraneRigging.ATTACHED_META):
		report_grab("Release the crane strap before starting a precision grab.")
		return false
	var item := root_body as InteractableObject
	if item == null or item.mobility() == ObjectDefinition.Mobility.FIXED:
		var support_name := String(root_body.name).capitalize()
		report_grab("The assembly is anchored to %s. Remove its support fasteners before moving it." % support_name if target.fastened else "The object is fixed.")
		return false
	if item.state != InteractableObject.State.WORLD or item.freeze:
		report_grab("Invalid assembly state. The physics root is unavailable." if target.fastened
			else "The object's physics body is unavailable.")
		return false

	var partners: Array[RigidBody3D] = []
	var graph := actor.get_parent().get("fastening") as FasteningSystem
	var kg := item.mass
	if graph:
		for part in graph.articulated_members(item):
			var other := graph.physics_root(part)
			if other == item or other in partners: continue
			if not other is RigidBody3D or other.freeze or other.has_meta(CraneRigging.ATTACHED_META):
				report_grab("Unrig and free the entire mechanism before lifting.")
				return false
			partners.append(other)
			kg += other.mass
	var details := PackedStringArray()
	if target.fastened or partners:
		details.append("Connected assembly · %.2f kg." % kg)
	var state := PhysicsServer3D.body_get_direct_state(item.get_rid())
	var local_center := state.center_of_mass_local if state != null else item.center_of_mass
	# The touched link is only one part of the load. Use the mass
	# moment of every rigid island, including any attachments.
	var moment := item.to_global(local_center) * item.mass
	for partner in partners:
		var other_state := PhysicsServer3D.body_get_direct_state(partner.get_rid())
		var center := other_state.center_of_mass_local if other_state else partner.center_of_mass
		moment += partner.to_global(center) * partner.mass
	var lever: Vector3 = hit.position - moment / kg
	var offset := Vector2(lever.x, lever.z).length()
	# A second hand can brace the adjacent link. Keep the full mass
	# and COM, with at most 100 mm of reach toward the load.
	if partners:
		offset = maxf(0.0, offset - 0.10)
	var capacity := available_capacity(offset)
	var supported := kg > capacity
	if supported and kg > actor.chassis.max_drag_mass(carried_gear_kg()):
		report_grab("Load exceeds floor handling capacity. Use the crane or divide the assembly.")
		return false
	if supported:
		details.append("Lift capacity exceeded · %.2f kg / %.2f kg. Supported movement and rotation available." % [kg, capacity])
	var clearance := PlacementClearance.new()
	if not clearance.configure(item,partners):
		details.append("Unsupported collision geometry. Cannot verify pickup clearance.")
		report_grab(" ".join(details))
		return false
	var pose := item.global_transform
	# The player is part of the clearance volume. For overweight objects,
	# diagnose the lift path separately while retaining the supported drag.
	var recovering := false
	if not supported and item.has_meta(ScrapSupply.PROVENANCE) and clearance.clear(pose, 2) and not clearance.physically_clear(pose):
		var depth := clearance.overlap_depth(pose)
		if depth > PlacementClearance.PICKUP_LIMIT:
			report_grab("Stock is embedded beyond the 25 mm recovery limit.")
			return false
		recovering = depth > PlacementClearance.MOTION_EPSILON
	if recovering:
		details.append("Stock intersects its support. Pull away to recover it.")
	elif not clearance.release_clear(pose):
		var recovered := clearance.pickup_pose(pose, pickup_debug, actor.camera.global_position - pose.origin)
		var obstructed := not clearance.physically_clear(recovered)
		if obstructed:
			details.append("Pickup path obstructed by Otis. Step back and try again."
				if not clearance.clear(recovered, 2, -PlacementClearance.RELEASE_MARGIN)
				else "Pickup path obstructed by nearby geometry.")
			if not supported:
				report_grab(" ".join(details))
				return false
		if not supported:
			pose = recovered
	if not supported:
		for other in partners:
			_partners[other] = {"layer":other.collision_layer,"mask":other.collision_mask,
				"offset":item.global_transform.affine_inverse()*other.global_transform}
			other.freeze = true
			other.collision_layer = WORKPIECE_LAYER
			other.collision_mask = 0
		_world_layer = item.collision_layer
		_world_mask = item.collision_mask
		item.freeze = true
		item.collision_layer = WORKPIECE_LAYER
		item.collision_mask = 0
		item.global_transform = pose
		_sync_lift(item)
		item.state = InteractableObject.State.CARRIED
		item.support_carrier = actor
		alignment.reset()
		_clearance = clearance
	else:
		# Jolt handles contacts during the supported drag.
		_supported_was_locked = item.lock_rotation
		item.lock_rotation = false
		_clearance = clearance
		alignment.reset()
		_drag.begin(item, partners, hit.position)
		item.move_goal = item.global_position
		item.move_speed_scale = 0.50
		item.move_force_newtons = actor.chassis.floor_force(carried_gear_kg())
		item.state = InteractableObject.State.MOVING
		item.sleeping = false
	actor.equipment.presentation.request_pose(HeldItemPresentation.Pose.LOWERED)
	_world_anchor = null
	_resume_offset = Vector3.ZERO
	_grip_offset_m = offset
	_grab = item
	if graph: _grab_members = graph.articulated_members(item)
	_grab_system = graph
	_grab_revision = _grab_system.topology_revision if _grab_system != null else -1
	_supported = supported
	distance = clampf((item.global_position - actor.camera.global_position).dot(-actor.camera.global_basis.z),
		minimum_distance, maximum_distance)
	_recovering_stock = recovering
	if recovering:
		_resume_offset = actor.camera.to_local(item.global_position) + Vector3.BACK * distance
	set_rotating(false)
	if actor.tool_aiming:
		pin_workpiece()
	valid = supported or clearance.release_clear(pose)
	report_grab(" ".join(details))
	return true

func _grab_graph_current() -> bool:
	return _grab_system == actor.get_parent().get("fastening") and (
		not is_instance_valid(_grab_system) or _grab_revision == _grab_system.topology_revision)

func _members_intact() -> bool:
	for part in _grab_members:
		if not is_instance_valid(part) or part.is_queued_for_deletion():
			return false
	return true

func refresh_assembly_grab() -> bool:
	var intact := _members_intact()
	if intact and _grab_graph_current():
		return true
	if intact and _grab_system == actor.get_parent().get("fastening") and is_instance_valid(_grab_system):
		# Unrelated fasteners also advance the global revision. Keep the
		# grip only if its members and the original solver islands survive.
		var members := _grab_system.articulated_members(_grab)
		var roots := {}
		for part in members:
			if not _grab_members.has(part):
				intact = false
				break
			roots[_grab_system.physics_root(part)] = true
		if intact and members.size() == _grab_members.size() and roots.size() == _clearance.exclusions.size():
			for body in roots:
				if not is_instance_valid(body) or not _clearance.exclusions.has(body.get_rid()):
					intact = false
					break
			if intact and (_supported or _clearance.configure(_grab,_partners.keys())):
				_grab_revision = _grab_system.topology_revision
				return true
	_clearance = null
	cancel()
	report_grab("Assembly topology changed. Aim again to move the new group.")
	return false

func pin_workpiece() -> void:
	if is_grabbing() and not _supported and not is_seating():
		_world_anchor = _grab.global_position

func resume_workpiece() -> void:
	if _world_anchor == null:
		return
	var relative := actor.camera.to_local(_world_anchor)
	_resume_offset = relative + Vector3.BACK * distance
	_world_anchor = null

func fastening_workpiece() -> InteractableObject:
	return _grab if is_grabbing() and not _grab.fastened and not _supported and not is_seating() else null

func can_handoff_workpiece(item: InteractableObject) -> bool:
	return is_instance_valid(item) and fastening_workpiece() == item and refresh_assembly_grab() and _clearance.release_clear(item.global_transform)

func handoff_workpiece(item: InteractableObject) -> bool:
	if not can_handoff_workpiece(item):
		return false
	cancel()
	return true

## Use the same bounded withdrawal as manual stock recovery. If its shape
## changed or no swept escape exists, native physics takes over at rest.
func _settle_released_body(item: InteractableObject) -> bool:
	if _clearance == null or not _members_intact() or not _grab_graph_current():
		return true
	var pose := item.global_transform
	if _clearance.release_clear(pose):
		return false
	var contact := _clearance.rest_contact(pose)
	if not contact.is_empty():
		pose = _clearance.withdraw_overlap(pose, contact.normal * PlacementClearance.PICKUP_LIMIT)
		item.global_transform = pose
		_sync_lift(item)
	return not _clearance.release_clear(pose)

func _release_grab() -> void:
	var item := _grab
	if is_instance_valid(item):
		item.state = InteractableObject.State.WORLD
		item.support_carrier = null
		item.move_speed_scale = 1.0
		item.move_force_newtons = INF
		if _supported:
			item.lock_rotation = _supported_was_locked and not item.has_meta(ScrapSupply.PROVENANCE)
		var solver := item.assembly_root()
		if solver == item or not is_instance_valid(solver):
			if _supported:
				item.sleeping = false
			else:
				var trapped := _settle_released_body(item)
				item.collision_layer = _world_layer
				item.collision_mask = _world_mask
				item.lock_rotation = false
				item.freeze = false
				item.linear_velocity = Vector3.ZERO
				item.angular_velocity = Vector3.ZERO
				item.sleeping = trapped
		elif not _supported and is_instance_valid(item.fastening_system):
			item.fastening_system.restore_follower_collision(item, _world_layer, _world_mask)
	_forget_grab()

func _forget_grab() -> void:
	_drag.clear()
	for other in _partners:
		if not is_instance_valid(other): continue
		var saved: Dictionary = _partners[other]
		if other is InteractableObject and other.assembly_root() != other:
			other.fastening_system.restore_follower_collision(other,saved.layer,saved.mask)
			continue
		other.collision_layer = saved.layer
		other.collision_mask = saved.mask
		other.freeze = false
		other.linear_velocity = Vector3.ZERO
		other.angular_velocity = Vector3.ZERO
		other.sleeping = false
	_partners.clear()
	_grab_members.clear()
	_grab = null
	_grab_system = null
	_grab_revision = -1
	_world_anchor = null
	_resume_offset = Vector3.ZERO
	_recovering_stock = false
	_supported = false
	actor.equipment.presentation.request_pose(HeldItemPresentation.Pose.NORMAL)

func cancel() -> void:
	alignment.reset()
	clear_seating()
	clear_gesture()
	set_rotating(false)
	valid = false
	if is_grabbing() or not is_same(_grab, null):
		_release_grab()
	elif actor.equipment.placing:
		actor.equipment.cancel_placement()
	_clearance = null

func alignment_input(event: InputEvent) -> bool:
	if not event is InputEventKey or event.echo or is_seating() or actor.tool_aiming:
		return false
	if not mechanical_settings.values.alignment.enabled: return false
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if key == KEY_CTRL and alignment.mode != PlacementAlignment.Mode.FREE:
		alignment.bypass = event.pressed
		return true
	if not event.pressed or key not in [KEY_B,KEY_J]: return false
	if key == KEY_B:
		var enable := alignment.mode != PlacementAlignment.Mode.SQUARE
		alignment.reset()
		if enable: alignment.mode = PlacementAlignment.Mode.SQUARE
	else:
		var item := _grab if is_grabbing() else actor.equipment.held_item()
		var issue := alignment.select_face(self,item)
		if not issue.is_empty(): report_grab(issue)
	alignment.bypass = event.ctrl_pressed
	return true

func set_rotating(enabled: bool) -> void:
	rotating = enabled and not input_suspended and is_active() and not is_seating()
	alignment.relief_used = 0.
	_trackball_cursor = Vector2.ZERO
	_pending_turns.clear()

func adjust_distance(steps: float) -> void:
	if alignment.mode == PlacementAlignment.Mode.FACE: alignment.reset()
	distance = clampf(distance + steps * wheel_step, minimum_distance, maximum_distance)

func rotate_from_mouse(relative: Vector2) -> void:
	if not rotating or not is_active():
		return
	var item := _grab if is_grabbing() else actor.equipment.held_item()
	if not is_instance_valid(item):
		return
	var response := response_factor(_load_kg(item), manipulation_capacity())
	if alignment.mode == PlacementAlignment.Mode.FACE and not alignment.bypass:
		alignment.twist = wrapf(alignment.twist + relative.x * rotation_sensitivity * response * (-1.0 if invert_horizontal_rotation else 1.0),-PI,PI)
		return
	var horizontal := -relative.x if invert_horizontal_rotation else relative.x
	var vertical := relative.y if invert_vertical_rotation else -relative.y
	var travel := (Vector2(horizontal, vertical) * rotation_sensitivity * response).limit_length(MAX_TRACKBALL_PACKET)
	if travel.is_zero_approx() or _pending_turns.size() >= MAX_PENDING_TURNS:
		return
	# Recenter the virtual input surface gradually without rotating the body.
	# The next increment still has room to travel even during a long straight drag.
	var previous := _trackball_cursor * exp(-travel.length())
	_trackball_cursor = previous + travel
	var view_basis := actor.camera.global_basis.orthonormalized()
	var turn := Quaternion(view_basis * _project_trackball(previous),
		view_basis * _project_trackball(_trackball_cursor))
	# Preserve the order and direction of input, even across complete turns.
	_pending_turns.append(turn)

static func _project_trackball(cursor: Vector2) -> Vector3:
	# A hyperbolic continuation keeps the spherical arc smooth beyond its center.
	var radius_squared := cursor.length_squared()
	var depth := sqrt(1.0 - radius_squared) if radius_squared <= 0.5 else 0.5 / sqrt(radius_squared)
	return Vector3(cursor.x, cursor.y, depth).normalized()

func set_input_suspended(suspended: bool) -> void:
	input_suspended = suspended
	if suspended: alignment.reset()
	clear_gesture()
	set_rotating(false)
	if is_supported_grab():
		_grab.move_goal = _grab.global_position
		_grab.move_speed_scale = 0.0 if suspended else 0.50
		if suspended:
			_grab.linear_velocity = Vector3.UP * _grab.linear_velocity.y

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_grab) and not is_same(_grab, null):
		cancel()
		return
	if input_suspended:
		if is_grabbing() and refresh_assembly_grab() and not _supported and not is_seating():
			yield_to_load(_grab.global_transform, maxf(0, manipulation_capacity() - _load_kg(_grab)) * actor.gravity)
	elif is_active() or is_seating():
		update_preview(delta)

func yield_to_load(pose: Transform3D, spare_newtons: float) -> bool:
	if _recovering_stock or not _clearance.incoming_overload(pose, spare_newtons) or not _clearance.release_clear(pose):
		return false
	cancel()
	report_grab("Moving load displaced the workpiece. Let it settle before re-grabbing.")
	return true

func target_position() -> Vector3:
	if _world_anchor != null:
		return _world_anchor
	return actor.camera.to_global(Vector3.FORWARD * distance + _resume_offset)

func update_preview(delta: float) -> void:
	if is_grabbing() and not refresh_assembly_grab():
		return
	if is_seating():
		advance_seating(delta)
		return
	if is_supported_grab():
		var gear := carried_gear_kg()
		if _load_kg(_grab) > actor.chassis.max_drag_mass(gear):
			cancel()
			report_grab("Insufficient floor handling capacity with the current equipment.")
			return
		_drag.update(self, _grab, delta)
		return
	var item := _grab if is_grabbing() else actor.equipment.held_item()
	if is_grabbing() and _load_kg(item) > manipulation_capacity():
		if _clearance.release_clear(item.global_transform):
			cancel()
			report_grab("Grip capacity exceeded. Unload equipment before lifting again.")
			return
		_recovering_stock = true
	var capacity := manipulation_capacity()
	var response := response_factor(_load_kg(item), capacity)
	var pose := item.global_transform
	var physics_frame := Engine.get_physics_frames()
	if physics_frame != _contact_spent_frame:
		contact_impulse_ns = 0.0
		contact_body = ""
	var spare_newtons := maxf(0.0, capacity - _load_kg(item)) * actor.gravity
	if is_grabbing() and yield_to_load(pose, spare_newtons):
		return
	if _recovering_stock:
		var pull := target_position() - pose.origin
		if pull.length() > 0.0002:
			item.global_transform = _clearance.withdraw_overlap(pose, pull)
			_sync_lift(item)
		valid = _clearance.release_clear(item.global_transform)
		_recovering_stock = not valid
		return
	_resume_offset *= exp(-5.0 * delta)
	var was_mating := alignment.mode == PlacementAlignment.Mode.FACE and not alignment.bypass
	var goal := alignment.motion_goal(self,item,pose,target_position())
	var displacement := (goal - pose.origin) * (1.0 - exp(-follow_speed * response * delta))
	# Let a preview that Otis has walked into escape along a clear world route.
	# The displayed pose still has to clear Otis before it can be released.
	var mask := 3 if is_grabbing() or _clearance.clear(pose) else 1
	var requested := displacement
	var start := pose.origin
	pose = _clearance.slide(pose, displacement, mask)
	var blocked := requested - (pose.origin - start)
	if was_mating and not blocked.is_zero_approx():
		# The swept solver clips the entire request. Only the operator's
		# tangential input can do contact work against a flange or rail.
		var direction := blocked.normalized()
		blocked = direction * clampf(alignment.face_input_travel.dot(direction), 0.0, blocked.length())
	if is_grabbing() and not actor.tool_aiming and physics_frame != _contact_spent_frame and blocked.length_squared() > 0.000001:
		var fraction := FACE_CONTACT_FRACTION if was_mating else 1.0
		var floor_newtons := actor.chassis.floor_force(carried_gear_kg())
		var hit := _clearance.push_contact(pose, blocked, spare_newtons * fraction, floor_newtons * fraction, delta)
		contact_impulse_ns = hit.get("impulse", 0.0)
		if contact_impulse_ns > 0.0:
			_contact_spent_frame = physics_frame
		contact_body = hit.get("body", "")
	if mask == 3 and not rotating and (alignment.mode != PlacementAlignment.Mode.FACE or alignment.bypass):
		pose = _clearance.accommodate_contact(pose, displacement)
	for increment in 8:
		if _pending_turns.is_empty():
			break
		var pending := _pending_turns[0]
		var remaining := pending.get_angle()
		if remaining < 0.0001:
			_pending_turns.pop_front()
			continue
		var step := minf(remaining, MAX_ROTATION_STEP * response)
		var turn := Quaternion.IDENTITY.slerp(pending, step / remaining)
		var candidate := alignment.manual_turn(self, pose, turn)
		if candidate == pose:
			const BLOCKED := "Rotation blocked in this direction. Turn away or move clear."
			if last_grab_feedback != BLOCKED: report_grab(BLOCKED)
			# A following packet may be a reversal or a different axis.
			_pending_turns.pop_front()
			continue
		pose = candidate
		if step >= remaining:
			_pending_turns.pop_front()
		else:
			_pending_turns[0] = (turn.inverse() * pending).normalized()
	pose = alignment.apply(self,pose,response,delta)
	item.global_transform = pose
	_sync_lift(item)
	valid = _clearance.release_clear(pose)

func installation_candidate() -> MechanicalMount:
	if input_suspended or is_seating() or not is_grabbing() or not _grab is MechanicalComponent or _supported:
		return null
	var closest: MechanicalMount
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"mechanical_mounts"):
		var socket := node as MechanicalMount
		var gap := socket.mating_distance_squared(_grab)
		if gap < best_distance and socket.can_acquire(_grab, gap, mechanical_settings.values.installation):
			closest = socket
			best_distance = gap
	return closest

func installation_name() -> String:
	return _grab.definition.display_name

func installation_feedback(socket: MechanicalMount) -> String:
	return socket.installation_error(_grab, mechanical_settings.values.installation)

func alignment_diagnostics(socket: MechanicalMount, issue: String) -> String:
	var errors := socket.alignment(_grab, mechanical_settings.values.installation)
	var clearance := "CLEAR" if issue.is_empty() else "BLOCKED" if errors.issue.is_empty() else "NOT CHECKED"
	return "\nMOUNT  %s  %.3f m  AXIS %.1f°  KEY %.1f°\nPATH %s  ELIGIBLE %s" % [
		socket.definition.mount_id, errors.distance, errors.axis, errors.key, clearance, issue.is_empty()]

func is_seating() -> bool:
	return not _seating_path.is_empty()

func install_grab() -> bool:
	if is_seating():
		return false
	var socket := installation_candidate()
	if socket == null:
		grab_feedback.emit("Align with a clear compatible mount first.")
		return false
	var tuning: Dictionary = mechanical_settings.values.installation
	var issue: String = socket.alignment(_grab, tuning).issue
	if not issue.is_empty():
		grab_feedback.emit(issue)
		return false
	var path := socket.seating_path(_grab, _clearance)
	if path.is_empty():
		grab_feedback.emit("Installation path blocked.")
		return false
	if not socket.reserve(_grab):
		grab_feedback.emit("Mount no longer available.")
		return false
	set_rotating(false)
	clear_gesture()
	_seating_socket = socket
	_seating_path = path
	_seating_elapsed = 0.0
	_seating_duration = tuning.snap_duration_seconds
	var turn := path[0].basis.get_rotation_quaternion().angle_to(path[1].basis.get_rotation_quaternion())
	_seating_turn_fraction = 0.35 if turn > 0.0001 else 0.0
	return true

func advance_seating(delta: float) -> void:
	var socket := _seating_socket
	if (not is_instance_valid(socket) or not socket.is_inside_tree() or not is_instance_valid(_grab)
			or socket.pending != _grab or not socket.compatibility_error(_grab).is_empty()
			or socket.access_blocker() != &"" or _load_kg(_grab) > manipulation_capacity()):
		interrupt_seating("Installation interrupted.")
		return
	var seat := socket.global_transform * (_grab as MechanicalComponent).profile.mating_transform.affine_inverse()
	if not seat.is_equal_approx(_seating_path[2]):
		interrupt_seating("Mount moved during installation.")
		return
	var previous_progress := _seating_elapsed / _seating_duration
	_seating_elapsed = minf(_seating_elapsed + delta, _seating_duration)
	var progress := _seating_elapsed / _seating_duration
	var pose := _grab.global_transform
	if previous_progress < _seating_turn_fraction:
		var aligned := _seating_path[0].interpolate_with(_seating_path[1],
			smoothstep(0.0, _seating_turn_fraction, progress))
		if not _clearance.turn_path_clear(pose, aligned):
			interrupt_seating("Installation path blocked.")
			return
		pose = aligned
	if progress >= _seating_turn_fraction:
		var destination := _seating_path[1].interpolate_with(seat, smoothstep(_seating_turn_fraction, 1.0, progress))
		if not _clearance.translation_path_clear(pose, destination):
			interrupt_seating("Installation path blocked.")
			return
		pose = destination
	_grab.global_transform = pose
	if progress >= 1.0:
		if not socket.finish_seating(_grab):
			interrupt_seating("Mount no longer available.")
			return
		_grab.collision_layer = _world_layer
		_grab.collision_mask = _world_mask
		clear_seating()
		_forget_grab()
		cancel()
		grab_feedback.emit("Installed at %s." % socket.definition.mount_id)

func clear_seating() -> void:
	if is_instance_valid(_seating_socket):
		if is_instance_valid(_grab):
			_seating_socket.cancel_seating(_grab)
		elif not is_instance_valid(_seating_socket.pending):
			_seating_socket.pending = null
	_seating_socket = null
	_seating_path.clear()

func interrupt_seating(message: String) -> void:
	clear_seating()
	if is_instance_valid(_grab):
		valid = _clearance.release_clear(_grab.global_transform)
	grab_feedback.emit(message)

func confirm() -> bool:
	if input_suspended or is_seating():
		return false
	if is_grabbing():
		if not refresh_assembly_grab():
			return false
		if not _supported and not _clearance.release_clear(_grab.global_transform):
			valid = false
			report_grab(_clearance.blocked_reason(_grab.global_transform))
			return false
		var released := _grab
		cancel()
		PhysicalContactSound.placed(released)
		return true
	var item := actor.equipment.held_item()
	if not actor.equipment.placing or item == null:
		return false
	# Recheck current geometry at the input event, including moving barriers.
	if not _clearance.release_clear(item.global_transform):
		valid = false
		actor.equipment.result(false, _clearance.blocked_reason(item.global_transform))
		return false
	actor.equipment.finish_placement(item.global_transform)
	set_rotating(false)
	_clearance = null
	valid = false
	return true
