class_name OtisLocomotion
extends Node
## Posture/traversal state owns the character collider; ownership stays in equipment.
signal feedback(message: String)
signal jumped
signal landed(impact_speed: float)
enum Posture { STANDING, CROUCHING, PRONE }
enum ClimbVariant { SCRAMBLE, MAINTENANCE_HOIST, AWKWARD_RECOVERY }
var intent := preload("res://scripts/locomotion/motion_intent.gd").new()
@export var tuning: LocomotionTuning = preload("res://data/locomotion/wayfarer_movement.tres")
var posture := Posture.STANDING
var _eyes := preload("res://scripts/character/wayfarer_posture.gd").new()
var cart: WelderCart
var sprinting := false
var climbing := false
var climb_variant := -1
var climb_progress := 0.0
var climb_edge := Vector3.ZERO
var climb_rise := 0.0
var climb_random := RandomNumberGenerator.new()
var last_feedback := ""
var local_motion := Vector3.ZERO
var current_speed := 0.0
var load_modifiers := {"ratio": 0.0, "jump": 1.0, "sprint": 1.0, "walk": 1.0, "acceleration": 1.0}
# Shared by the upright visual stride and footfall sounds. One cycle
# covers two steps. The gameplay controller never reads visual joint poses.
var step_phase := 0.0
var stride_length := 0.0
var _alt_pressed_at := -1
var _alt_consumed := false
var _jump_pending := false
var _profiles: Array[Dictionary] = []
var _climb_path: Array[Vector3] = []
var _climb_speed := 0.0
var _climb_distance := 0.0
var _last_variant := -1
var _variant_streak := 0
var _support: PhysicsBody3D
var _support_pose := Transform3D.IDENTITY
@onready var actor := get_parent() as OtisController
@onready var collider := actor.get_node("CollisionShape3D") as CollisionShape3D

func _ready() -> void:
	register_action(&"locomotion_sprint", KEY_SHIFT)
	register_action(&"locomotion_jump", KEY_SPACE)
	register_action(&"locomotion_posture", KEY_ALT)
	for height in [tuning.standing_height, tuning.crouch_height]:
		var shape := CapsuleShape3D.new()
		shape.radius = tuning.upright_radius
		shape.height = height
		_profiles.append({"shape": shape, "pose": Transform3D(Basis.IDENTITY, Vector3(0, height / 2, 0))})
	var prone_shape := BoxShape3D.new()
	# Conservative horizontal footprint includes the existing shoulder/hand
	# reach and messenger satchel; no chassis geometry is resized.
	prone_shape.size = Vector3(tuning.prone_width, tuning.prone_height, tuning.prone_length)
	_profiles.append({"shape": prone_shape,
		"pose": Transform3D(Basis.IDENTITY, Vector3(0, tuning.prone_height / 2, tuning.prone_center_z))})
	apply_profile()

static func register_action(action: StringName, key: Key) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = key
	InputMap.action_add_event(action, event)

func input_active() -> bool:
	return actor.controls_enabled and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func interaction_restricted() -> bool:
	return actor.physical_grip.active or actor.placement.is_supported_grab() or actor.placement.is_seating()

func clear_for_seat() -> void:
	actor.physical_grip.release()
	actor.physical_grip.airborne_release = false
	cancel_input()
	_support = null
	current_speed = 0.0
	local_motion = Vector3.ZERO
	step_phase = 0.0
	stride_length = 0.0

func handle_input(event: InputEvent) -> void:
	if not input_active() or not (event is InputEventKey or event is InputEventAction) or event.is_echo():
		return
	if actor.physical_grip.active and not event.is_action_pressed("locomotion_jump"):
		return
	if event.is_action_pressed("locomotion_posture"):
		press_posture()
		get_viewport().set_input_as_handled()
	elif event.is_action_released("locomotion_posture"):
		release_posture()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("locomotion_jump"):
		_jump_pending = true
		get_viewport().set_input_as_handled()

func press_posture(now := -1) -> void:
	_alt_pressed_at = Time.get_ticks_usec() if now < 0 else now
	_alt_consumed = false

func advance_posture(now := -1) -> void:
	if now < 0:
		now = Time.get_ticks_usec()
	if _alt_pressed_at >= 0 and not _alt_consumed and now - _alt_pressed_at >= int(tuning.posture_hold_seconds * 1000000):
		_alt_consumed = true
		request_posture(Posture.PRONE)

func release_posture(now := -1) -> void:
	if _alt_pressed_at < 0:
		return
	advance_posture(now)
	if not _alt_consumed:
		request_posture(Posture.CROUCHING if posture != Posture.CROUCHING else Posture.STANDING)
	_alt_pressed_at = -1
	_alt_consumed = false

func report(message: String) -> void:
	last_feedback = message
	feedback.emit(message)

func profile_clear(candidate: Posture, at: Transform3D) -> bool:
	var profile: Dictionary = _profiles[candidate]
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = profile.shape
	query.transform = at * profile.pose
	query.collision_mask = actor.collision_mask
	query.exclude = [actor.get_rid()]
	# Permit a resting floor contact, never clearance through a ceiling.
	query.margin = -0.001
	return actor.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func request_posture(candidate: Posture) -> bool:
	if actor.awakening and not actor.awakening.posture_allowed(candidate):
		report("Bring a leg drive online before standing." if actor.awakening.legs_out == 2 else "Wait for contact before changing stance.")
		return false
	if climbing:
		report("Finish climbing before changing posture.")
		return false
	if candidate == posture:
		return true
	if not profile_clear(candidate, actor.global_transform):
		report("Not enough clearance to stand." if candidate == Posture.STANDING else "Not enough clearance for that posture.")
		return false
	last_feedback = ""
	posture = candidate
	FacilitySound.play(actor, &"servo", 0.46)
	sprinting = false
	apply_profile(true)
	return true

func apply_profile(transition := false) -> void:
	if not transition: _eyes.advance(posture,1.)
	collider.shape = _profiles[posture].shape
	collider.transform = _profiles[posture].pose

func try_turn(angle: float) -> void:
	if posture != Posture.PRONE:
		actor.basis = (Basis(Vector3.UP, angle) * actor.basis).orthonormalized()
		return
	# Short bounded angular samples prevent the longer footprint sweeping
	# through corners. Standing capsules are rotationally symmetric.
	var remaining := clampf(angle, -2.56, 2.56)
	for iteration in 64:
		if absf(remaining) < 0.00001:
			break
		var step := clampf(remaining, -0.04, 0.04)
		var candidate := actor.global_transform
		candidate.basis = (Basis(Vector3.UP, step) * candidate.basis).orthonormalized()
		if not profile_clear(posture, candidate):
			break
		actor.global_basis = candidate.basis
		remaining -= step

func cancel_input() -> void:
	intent.stop()
	_alt_pressed_at = -1
	_alt_consumed = false
	_jump_pending = false
	sprinting = false
	if climbing:
		cancel_climb("Climb interrupted.")

func request_jump() -> bool:
	if actor.awakening:
		if actor.awakening.zero_g: return actor.awakening.push_off()
		if actor.awakening.legs_out: return false
	if actor.physical_grip.active:
		return try_climb()
	if not input_active() or posture == Posture.PRONE or climbing or interaction_restricted():
		report("Cannot jump during this movement or manipulation state.")
		return false
	if posture == Posture.CROUCHING and not request_posture(Posture.STANDING):
		return false
	if try_climb():
		return true
	if not actor.is_on_floor():
		return false
	var height := maxf(0.02, tuning.jump_height * load_modifiers.jump)
	last_feedback = ""
	actor.velocity.y = sqrt(2.0 * maxf(actor.gravity, 0.001) * height)
	jumped.emit()
	FacilitySound.play(actor, &"jump", 0.7)
	return true

func tick(delta: float) -> void:
	var enabled := input_active()
	# Disconnected wrists remove hand capacity, not leg drive. Keep the
	# inventory weight on the frame even when no active grip remains.
	var rated := actor.placement.lift_capacity()
	if actor.awakening and actor.awakening.arms_out:
		rated = actor.chassis.base(AndroidChassis.Attribute.LIFT_KG)
	load_modifiers = LocomotionLoad.modifiers(actor.carrying_loads().total, rated,
		tuning.jump_load_factors, tuning.sprint_load_factors)
	if not enabled:
		cancel_input()
	else:
		advance_posture()
	var axis := Input.get_vector("move_left", "move_right", "move_forward", "move_back") if enabled else Vector2.ZERO
	intent.sample(Vector2(axis.x,-axis.y),0.,enabled and Input.is_action_pressed("locomotion_sprint"),
		posture == Posture.CROUCHING,_jump_pending)
	if intent.jump:
		_jump_pending = false
		request_jump()
	if actor.awakening: actor.awakening.articulate(axis,delta)
	if climbing:
		advance_climb(delta)
		update_camera(delta)
		return
	if actor.physical_grip.active:
		sprinting = false
		actor.physical_grip.update_motion(delta, axis, intent.boost)
		if actor.awakening: actor.awakening.sweep(delta)
		var before_slide := actor.velocity
		actor.move_and_slide()
		actor.physical_grip.react_contact(before_slide, delta)
		if actor.is_on_floor():
			ContactPush.apply_weight(actor, delta)
		local_motion = actor.global_basis.inverse() * actor.velocity
		update_camera(delta)
		return
	var towing := is_instance_valid(cart) and cart.handling
	var can_sprint := not towing and posture == Posture.STANDING and not actor.placement.is_active() and not actor.tool_aiming
	if actor.awakening and actor.awakening.legs_out: can_sprint = false
	sprinting = can_sprint and intent.boost and intent.move.y > 0.1
	var base := minf(actor.movement_speed,1.35) if towing else actor.movement_speed
	current_speed = intent.speed(tuning,base,sprinting,posture==Posture.CROUCHING,load_modifiers.walk,load_modifiers.sprint)
	if posture == Posture.PRONE:
		current_speed *= tuning.crawl_multiplier
	var direction := actor.global_basis * intent.local_direction()
	var change: float = actor.acceleration * load_modifiers.acceleration * delta
	var weightless := is_zero_approx(actor.gravity)
	var drifting := not actor.is_on_floor() and (actor.physical_grip.airborne_release or weightless)
	var ballistic: bool = actor.awakening != null and (weightless or not actor.is_on_floor()) and actor.awakening.in_incident()
	if ballistic: drifting = true
	if actor.awakening:
		current_speed = actor.awakening.propulsion(current_speed)
	if drifting:
		# A released swing or moving deck already supplied world velocity.
		# Airborne steering cannot erase it on the next neutral-input tick.
		if not weightless and not ballistic:
			actor.velocity += direction * minf(2.0, actor.acceleration) * delta
	elif enabled:
		var planar := intent.planar(actor.velocity,direction,current_speed,change)
		actor.velocity.x = planar.x
		actor.velocity.z = planar.y
	else:
		actor.velocity.x = 0
		actor.velocity.z = 0
	if not actor.is_on_floor():
		actor.velocity.y -= actor.gravity * delta
	elif actor.velocity.y <= 0:
		actor.velocity.y = 0
	# CharacterBody3D handles collision and sliding before the contacted bodies
	# receive any impulse. Idle, airborne and dedicated manipulation cannot push.
	var approach := direction * current_speed
	var platform_velocity := actor.get_platform_velocity() if actor.is_on_floor() else Vector3.ZERO
	var can_push := enabled and not axis.is_zero_approx() and not interaction_restricted()
	var airborne_before := not actor.is_on_floor()
	var impact_speed := -actor.velocity.y
	if actor.awakening: actor.awakening.sweep(delta)
	actor.move_and_slide()
	if actor.is_on_floor():
		actor.physical_grip.airborne_release = false
	elif not airborne_before and not platform_velocity.is_zero_approx():
		actor.physical_grip.airborne_release = true
	update_foot_audio(delta, enabled and not axis.is_zero_approx(), platform_velocity)
	if actor.is_on_floor():
		if airborne_before:
			landed.emit(impact_speed)
			if impact_speed > 0.9:
				FacilitySound.play(actor, &"land", clampf(impact_speed / 6.0, 0.2, 1.0))
		ContactPush.apply_weight(actor, delta)
		if can_push:
			ContactPush.apply(actor, approach, delta, platform_velocity)
	local_motion = actor.global_basis.inverse() * Vector3(actor.velocity.x, 0, actor.velocity.z)
	update_camera(delta)

func update_foot_audio(delta: float, moving: bool, platform_velocity: Vector3) -> void:
	var travel := (actor.get_position_delta() - platform_velocity * delta).slide(Vector3.UP)
	var speed := actor.velocity.slide(Vector3.UP).length()
	if not actor.is_on_floor() or posture == Posture.PRONE or speed < .05:
		stride_length = 0.
		step_phase = 0.
		return
	if travel.is_zero_approx(): return
	var lateral := absf(actor.global_basis.x.dot(travel.normalized()))
	stride_length = intent.stride_length(speed,lateral)
	if posture == Posture.CROUCHING:
		stride_length = TAU / 2.8
	var previous := step_phase
	step_phase = intent.advance_step(previous,travel.length(),stride_length)
	if not moving or (previous < .5) == (step_phase < .5): return
	var step_side := -1. if step_phase < .5 else 1.
	var foot := actor.global_position + actor.global_basis.x * step_side * 0.10
	var probe := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.14, foot + Vector3.DOWN * 0.25, 1 | 4, [actor.get_rid()])
	var support := actor.get_world_3d().direct_space_state.intersect_ray(probe)
	if support.is_empty():
		return
	var body := FasteningSystem.logical_body(support.collider, support.shape)
	var material := PhysicalContactSound.surface(body)
	var cue: StringName = {&"concrete": &"step_concrete", &"grate": &"step_grate", &"stock": &"step_stock"}.get(material, &"step_steel")
	var level := 0.43 if posture == Posture.CROUCHING else (0.92 if sprinting else 0.69)
	FacilitySound.play(actor, cue, level, support.position)
	if step_side < 0 and actor.awakening and actor.awakening.noisy and "left_leg" not in actor.awakening.failed:
		FacilitySound.play(actor, &"servo", .72, foot)
	if step_side > 0 and load_modifiers.ratio >= 0.45:
		FacilitySound.play(actor, &"servo", clampf(load_modifiers.ratio * 0.44, 0.2, 0.53))

func update_camera(delta: float) -> void:
	var target: Vector3 = [tuning.standing_eye, tuning.crouch_eye, tuning.prone_eye][posture]
	var desired := actor.camera.position.lerp(target, 1.0 - exp(-tuning.camera_response * delta))
	if not is_equal_approx(_eyes.phase,float(posture)):
		# Use the same key times as the visible knees. Continue and seat
		# restoration bypass the transition when installing their profile.
		_eyes.advance(posture,delta)
		var squat := tuning.standing_eye.lerp(tuning.crouch_eye,_eyes.low)
		var kneel := tuning.crouch_eye.lerp(tuning.prone_eye,.59)
		desired = squat.lerp(kneel,_eyes.knees).lerp(tuning.prone_eye,_eyes.prone)
	var start := actor.to_global(Vector3(0, minf(0.4, target.y), 0))
	var ray := PhysicsRayQueryParameters3D.create(start, actor.to_global(desired), actor.collision_mask, [actor.get_rid()])
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
	actor.camera.position = actor.to_local(hit.position + hit.normal * 0.07) if not hit.is_empty() else desired

func ray(from: Vector3, to: Vector3) -> Dictionary:
	return actor.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, actor.collision_mask, [actor.get_rid()]))

func stable_support(body: PhysicsBody3D) -> bool:
	return body != null and (not body is RigidBody3D or
		(body.linear_velocity.length() < 0.1 and body.angular_velocity.length() < 0.1))

func sweep_clear(from: Transform3D, motion: Vector3) -> bool:
	var parameters := PhysicsTestMotionParameters3D.new()
	parameters.from = from
	parameters.motion = motion
	parameters.margin = 0.001
	parameters.recovery_as_collision = false
	return not PhysicsServer3D.body_test_motion(actor.get_rid(), parameters)

func ledge_candidate() -> Dictionary:
	if posture == Posture.PRONE or actor.placement.is_active():
		return {}
	# Space follows the chassis heading, independently of camera pitch.
	# Probe down across the reach arc so a deck needs no wall underneath.
	var origin := actor.global_position
	var hanging := actor.physical_grip.active
	var ceiling := tuning.maximum_ledge_rise + .05
	if hanging:
		if not actor.physical_grip.held_guard():
			return {}
		var grip := actor.physical_grip.anchor()
		if grip.distance_to(actor.physical_grip.shoulders()) > PhysicalGrip.MAX_REACH + .07:
			return {}
		ceiling = grip.y - origin.y + .1
	for yaw in [0.,-20.,20.,-40.,40.]:
		var direction := (-actor.global_basis.z).rotated(Vector3.UP,deg_to_rad(yaw))
		var distance := .03 if hanging else tuning.upright_radius
		while distance <= tuning.ledge_reach + .14:
			var sample := origin + direction*distance
			distance += .06 # Sample even an 80 mm rail.
			var surface := ray(sample+Vector3.UP*ceiling,
				sample+Vector3.UP*(tuning.minimum_ledge_rise-.01))
			if surface.is_empty() or surface.normal.y < .7 or not stable_support(surface.collider):
				continue
			# Find the true near lip just below the measured top, even on
			# thin plate. A closer obstruction cannot stand in for that lip.
			var lip: Vector3 = surface.position - Vector3.UP*.005
			var face := ray(Vector3(origin.x,lip.y,origin.z),lip+direction*.01)
			if face.is_empty() or face.collider != surface.collider or absf(face.normal.y) > .25:
				continue
			var inward: Vector3 = -face.normal.slide(Vector3.UP).normalized()
			var edge: Vector3 = face.position+Vector3.UP*.005
			var reach := (edge-origin).slide(Vector3.UP)
			if reach.length() > tuning.ledge_reach or inward.dot(direction)<.45:
				continue
			var member := FasteningSystem.logical_body(surface.collider, surface.shape)
			var shape := actor.physical_grip.shape_from(surface)
			if PhysicalGrip.rail_member(surface.collider, member, shape):
				if FasteningSystem.logical_body(face.collider, face.shape) != member: continue
				if hanging and (member != actor.physical_grip.held_guard() or edge.distance_to(actor.physical_grip.anchor()) > .28):
					continue
				var vault := _vault(edge, inward)
				if not vault.is_empty(): return vault
				continue
			if hanging: continue
			for inset in [tuning.upright_radius+.16,.21,.16]:
				var landing := _landing(edge,inward,inset,surface.collider)
				if not landing.is_empty(): return landing
	return {}

# Never stand on the bar. Sweep up, across and down onto a separate
# planted footprint. The same collider moves along all three segments.
func _vault(edge: Vector3, inward: Vector3) -> Dictionary:
	var rise := edge.y - actor.global_position.y
	if not actor.physical_grip.active and rise > tuning.maximum_ledge_rise:
		return {}
	# Below an open bar the rounded head of the capsule can hang inside
	# the lip. Make room for the full torso before pulling upward.
	var start := actor.global_transform
	var back := tuning.upright_radius + .015 - inward.dot(edge - start.origin)
	if back > 0. and actor.physical_grip.active:
		start.origin -= inward * back
		if not sweep_clear(actor.global_transform, start.origin - actor.global_position) \
				or actor.physical_grip.anchor().distance_to(actor.physical_grip.shoulders() - inward * back) > PhysicalGrip.MAX_REACH:
			return {}
	var lifted := start
	lifted.origin.y = edge.y + .16
	var across := lifted
	across.origin = edge + inward * (tuning.upright_radius + .18) + Vector3.UP * .16
	var floor_hit := ray(across.origin, across.origin - Vector3.UP * (tuning.maximum_ledge_rise + .16))
	if floor_hit.is_empty() or floor_hit.normal.y < .85 or not stable_support(floor_hit.collider):
		return {}
	var side := inward.cross(Vector3.UP) * .16
	var depth := inward * .13
	for offset in [side+depth, side-depth, -side+depth, -side-depth]:
		var foot: Vector3 = floor_hit.position + offset
		var hit := ray(foot + Vector3.UP * .14, foot - Vector3.UP * .14)
		if hit.is_empty() or hit.collider != floor_hit.collider or hit.normal.dot(floor_hit.normal) < .99 \
				or absf(floor_hit.normal.dot(hit.position - floor_hit.position)) > .035:
			return {}
	var goal := across
	# Capsule bottom clearance on a sloped stair ramp.
	goal.origin = floor_hit.position + Vector3.UP * (.025 + tuning.upright_radius * (1.0 / floor_hit.normal.y - 1.0))
	if not profile_clear(Posture.STANDING, goal) or not sweep_clear(start, lifted.origin - start.origin) \
			or not sweep_clear(lifted, across.origin - lifted.origin) or not sweep_clear(across, goal.origin - across.origin):
		return {}
	return {"start": start.origin, "lifted": lifted.origin, "across": across.origin, "destination": goal.origin,
		"support": floor_hit.collider, "edge": edge + inward * .04, "rise": rise}

func _landing(edge: Vector3, inward: Vector3, inset: float, body: PhysicsBody3D) -> Dictionary:
	var origin := actor.global_position
	var rise := edge.y-origin.y
	if rise < tuning.minimum_ledge_rise or rise > tuning.maximum_ledge_rise:
		return {}
	var destination := edge+inward*inset+Vector3.UP*.025
	var side := inward.cross(Vector3.UP)*.16
	var depth := inward*.13
	# Require a planted footprint, including the corners, on a stable solver.
	for offset in [Vector3.ZERO,side+depth,side-depth,-side+depth,-side-depth]:
		var support := ray(destination+offset+Vector3.UP*.06,destination+offset-Vector3.UP*.09)
		if support.is_empty() or support.collider != body or support.normal.y < .7 or absf(support.position.y-edge.y)>.035:
			return {}
	var goal := Transform3D(actor.global_basis, destination)
	var lifted := actor.global_transform
	lifted.origin.y = destination.y + 0.015
	if not profile_clear(Posture.STANDING, goal) or not sweep_clear(actor.global_transform, lifted.origin - origin) \
			or not sweep_clear(lifted, destination - lifted.origin):
		return {}
	return {"lifted": lifted.origin, "destination": destination, "support": body,
		"edge": edge + inward * 0.08, "rise": rise}

func _next_climb_variant() -> int:
	var count := ClimbVariant.size()
	# After two repeats, roll only among the other variants.
	var variant := (_last_variant + climb_random.randi_range(1, count - 1)) % count \
		if _variant_streak >= 2 else climb_random.randi_range(0, count - 1)
	_variant_streak = _variant_streak + 1 if variant == _last_variant else 1
	_last_variant = variant
	return variant

func try_climb() -> bool:
	if actor.awakening and not actor.awakening.failed.is_empty(): return false
	if climbing or posture != Posture.STANDING or not input_active() or actor.placement.is_active():
		return false
	var candidate := ledge_candidate()
	if candidate.is_empty():
		return false
	if actor.physical_grip.active:
		actor.physical_grip.release()
	actor.set_tool_aiming(false)
	_support = candidate.support
	_support_pose = _support.global_transform
	_climb_path.assign([candidate.lifted, candidate.destination])
	if candidate.has("across"):
		_climb_path.insert(1, candidate.across)
		if actor.global_position.distance_to(candidate.start) > .001:
			_climb_path.push_front(candidate.start)
	_climb_distance = 0.
	var previous := actor.global_position
	for point in _climb_path:
		_climb_distance += previous.distance_to(point)
		previous = point
	climb_variant = _next_climb_variant()
	climb_progress = 0.0
	climb_edge = candidate.edge
	climb_rise = candidate.rise
	_climb_speed = _climb_distance / tuning.climb_time(climb_variant)
	last_feedback = ""
	climbing = true
	FacilitySound.play(actor, &"climb", 0.65, climb_edge)
	sprinting = false
	actor.velocity = Vector3.ZERO
	return true

func cancel_climb(message := "") -> void:
	climbing = false
	climb_variant = -1
	climb_progress = 0.0
	climb_edge = Vector3.ZERO
	climb_rise = 0.0
	_climb_path.clear()
	_support = null
	actor.velocity = Vector3.ZERO
	last_feedback = message
	if not message.is_empty():
		report(message)

func advance_climb(delta: float) -> void:
	if not is_instance_valid(_support) or not stable_support(_support) \
			or _support.global_transform.origin.distance_to(_support_pose.origin) > tuning.support_motion_tolerance \
			or _support.global_basis.orthonormalized().get_rotation_quaternion().angle_to(
				_support_pose.basis.orthonormalized().get_rotation_quaternion()) > deg_to_rad(1.0):
		cancel_climb("Support moved; climb released.")
		return
	var goal := _climb_path[0]
	var motion := actor.global_position.move_toward(goal, _climb_speed * delta) - actor.global_position
	var collision := actor.move_and_collide(motion, false, 0.001)
	if collision != null:
		cancel_climb("Climb path obstructed.")
		return
	# Key the visual pose to progress along the validated path.
	climb_progress = minf(1.0, climb_progress + motion.length() / _climb_distance)
	if actor.global_position.distance_to(goal) < 0.001:
		_climb_path.pop_front()
		if _climb_path.is_empty():
			cancel_climb()
