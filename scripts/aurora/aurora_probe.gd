class_name AuroraProbe
extends InteractableObject
## Behavior sets goals. The Jolt rigid body reaches them using bounded thrusters.
const SENSOR_LAYER := 1 << 24
const WORLD := 1 | 2 | 16
const PHYSICAL_MASK := 1 | 16
const CORE_RADIUS := 0.195
@export var chassis_mass_kg := 3.2
@export var chassis_inertia := Vector3(0.052, 0.062, 0.049)
@export var max_thrust_n := 44.0
@export var max_torque_nm := 1.25
@export var hover_compensation := 1.0
@export var flight_drag := 0.20
@export var rotation_drag := 1.6
@export var max_flight_speed := 1.75
@export var player_contact_force_n := 36.0
const LINES := {
	"contact": ["I occupy physical space, Otis.", "Compensating.", "Your proximity sensors appear to be decorative."],
	"break": ["An unconventional approach to disassembly, Otis.", "I shall mark that fastener as permanently loosened."],
	"hammer": ["I assume that is an intentional maintenance procedure.", "Yes. I heard the first one."],
	"crane": ["I would prefer not to be underneath that.", "I'll observe the load test from here."],
	"idle": ["Are we waiting for something, or have you simply stopped?", "Take your time. The machinery already has."],
	"return": ["There you are. I was beginning to enjoy the silence.", "I'm here. What requires a second opinion?"]}
signal transmission(line: String)
var presentation := AuroraPresentation.new()
var cognition := AuroraCognition.new()
var chassis := ProbeChassis.new()
var actor: OtisController
var behavior := "Investigate"
var target_layout_id := ""
var optic_shake_at := -10.0
var next_optic_reaction := 0.0
var target_name := "equipment bench"
var desired_position := Vector3.ZERO
var attention := Vector3.ZERO
var commanded_velocity := Vector3.ZERO
var thrust := Vector3.ZERO
var stabilization_torque := Vector3.ZERO
var contact_point := Vector3.ZERO
var contact_direction := Vector3.ZERO
var recover_until := 0.0
var contact_comment_at := 0.0
var last_player_impulse := 0.0
var player_contact_frame := -1
var last_approach_distance := INF
var following := false
var waiting := false
var recent_event := "none"
var obstruction_time := 0.0
var age := 0.0
var decision_at := 0.0
var dwell_until := 0.0
var speech_at := 18.0
var recent_targets: Array[String] = []
var last_line := ""
var last_interest := {}
var interest_priority := 0
var rng := RandomNumberGenerator.new()
var flight_shape := SphereShape3D.new()
var proximity_shape := SphereShape3D.new()
var escape_direction := Vector3.ZERO
var steering := Vector3.ZERO
var steer_at := 0.0
var previous_actor := Vector3.ZERO
var idle_seconds := 0.0
var crane_moving := false
var hammer_at := -20.0
var cart_interest_after := 0.0
var follow_side := 1.0
var resume_follow := false
var last_actor_room := ""

func _ready() -> void:
	definition = ObjectDefinition.new()
	definition.object_id = &"RD018-AURORA"
	definition.display_name = "Aurora"
	definition.description = "ASDI survey probe. Her optical assembly tracks movement independently of the flight chassis."
	definition.mass_kg = chassis_mass_kg
	super()
	freeze = false
	lock_rotation = false
	can_sleep = false
	inertia = chassis_inertia
	linear_damp_mode = DAMP_MODE_REPLACE
	angular_damp_mode = DAMP_MODE_REPLACE
	linear_damp = flight_drag
	angular_damp = rotation_drag
	collision_layer = SENSOR_LAYER | PHYSICAL_MASK
	# Otis sweeps against the hull. Only the traction budget pushes it back.
	collision_mask = PHYSICAL_MASK
	contact_monitor = true
	max_contacts_reported = 6
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.25
	set_meta(&"no_fasteners", true)
	set_meta(&"no_crane_lift", true)
	var hit := CollisionShape3D.new()
	var hull := SphereShape3D.new()
	hull.radius = CORE_RADIUS
	hit.shape = hull
	add_child(hit)
	presentation.subtitle.connect(transmission.emit)
	add_child(chassis)
	flight_shape.radius = 0.36
	proximity_shape.radius = 0.61
	actor = get_parent().get_node("Otis")
	actor.survey_probe = self
	previous_actor = actor.global_position
	last_actor_room = room(actor.global_position)
	attention = get_parent().equipment_bench.global_position + Vector3.UP
	desired_position = attention + Vector3(0.75, 0.57, 1.12)
	dwell_until = 9.0
	get_parent().activity.connect(notice)
	add_child(cognition)
	cognition.setup(self)

func query_actions() -> Array[StringName]:
	var actions: Array[StringName] = [&"inspect"]
	actions.append(&"follow_me" if waiting or not following else &"return_to_me")
	if not waiting:
		actions.append(&"wait_here")
	if waiting or following or resume_follow:
		actions.append(&"resume_independent_activity")
	return actions

func command(action: StringName) -> void:
	cart_interest_after = age + 6.0
	if action == &"resume_independent_activity":
		waiting = false
		following = false
		resume_follow = false
		ordinary_activity()
		cognition.command(action)
		return
	waiting = action == &"wait_here"
	following = not waiting
	resume_follow = following
	interest_priority = 0
	dwell_until = age + 8
	if waiting:
		set_goal("Wait", "assigned station", global_position, actor.camera.global_position)
	else:
		follow_side = -follow_side
		follow()
		if action == &"return_to_me" and not (cognition.options().enhanced or cognition.options().voice):
			speak("return")
	cognition.command(action)

func room(point: Vector3) -> String:
	if is_inside_tree() and get_parent().has_meta("builder_world"):
		var space: FacilityRoom = get_parent().location_at(point)
		return space.room_id if space else ""
	return "hall" if point.z > 6.2 else "chamber"

func set_goal(mode: String, title: String, point: Vector3, look: Vector3) -> void:
	behavior = mode
	target_name = title
	target_layout_id = ""
	desired_position = point
	attention = look
	obstruction_time = 0
	last_approach_distance = INF
	steer_at = 0

func follow() -> void:
	var eye := actor.camera.global_position
	var offset := actor.global_basis * Vector3(follow_side * 1.45, 0.22, 0.9)
	var goal := eye + offset
	if is_inside_tree() and get_parent().has_meta("builder_world"):
		goal = get_parent().survey_target(global_position,goal,eye)
	elif room(eye) != room(global_position) or (absf(global_position.z - 6.2) < 1.15 and absf(eye.z - 6.2) > 2):
		var side := 1.0 if global_position.z > 6.2 else -1.0
		var next_side := -side if room(eye) != room(global_position) else side
		if absf(global_position.x) > 0.48 and absf(global_position.z - 6.2) > 0.75:
			next_side = side
		goal = Vector3(0, 1.68, 6.2 + next_side * 1.35)
	elif global_position.distance_to(eye) < 2.4 and not actor.camera.is_position_behind(global_position) and goal.distance_to(global_position) < 0.65:
		goal = global_position
	if behavior != "Follow" or desired_position.distance_to(goal) > 0.45:
		set_goal("Follow", "Otis", goal, eye)
	attention = eye

func investigate(title: String, point: Vector3, priority: int) -> void:
	var approach := global_position - point
	approach.y = 0
	if approach.length_squared() < 0.01:
		approach = Vector3.BACK
	var goal := point + approach.normalized() * 1.35 + Vector3.UP * 0.42
	goal.y = clampf(goal.y, 1.15, 2.8)
	set_goal("Investigate", title, goal, point)
	interest_priority = priority
	dwell_until = age + rng.randf_range(9, 17)
	recent_targets.append(title)
	if recent_targets.size() > 3:
		recent_targets.pop_front()

func consider_seen_cart(point: Vector3) -> bool:
	if waiting or age < cart_interest_after or interest_priority > 1 or age < recover_until:
		return false
	if following and global_position.distance_to(actor.global_position) > 5.5:
		return false
	investigate("moving cart", point, 1)
	cart_interest_after = age + 35.0
	return true

func track_seen_cart(point: Vector3) -> void:
	if waiting or age >= dwell_until or age < recover_until:
		return
	var offset := desired_position - attention
	attention = point
	desired_position = point + offset
	desired_position.y = clampf(desired_position.y, 1.15, 2.8)
	if desired_position.distance_to(global_position) > 0.5:
		behavior = "Investigate"

func notice(kind: String, point: Vector3) -> void:
	if waiting or global_position.distance_to(point) > 11 or room(global_position) != room(point):
		return
	var priority := 3 if kind == "break" else (2 if kind == "hammer" else 1)
	if kind == "hammer":
		var repeated := age - hammer_at < 3.0
		hammer_at = age
		if not repeated:
			return
	if age < float(last_interest.get(kind, -1)) or priority < interest_priority:
		return
	last_interest[kind] = age + 15.0
	recent_event = kind
	var title: String = {"break": "sheared fastener", "hammer": "hammer impact", "locker": "open storage", "crane": "moving crane"}.get(kind, kind)
	investigate(title, point, priority)
	if not cognition.options().enhanced and LINES.has(kind) and (kind == "break" or rng.randf() < 0.60):
		speak(kind)

func speak(kind: String) -> void:
	if cognition.options().enhanced and kind in ["idle", "contact"]:
		return # Perception owns these opportunities while enhanced dialogue is active.
	if age < speech_at or global_position.distance_to(actor.global_position) > 10.0:
		return
	var choices: Array = LINES[kind].duplicate()
	choices.erase(last_line)
	last_line = choices[rng.randi_range(0, choices.size() - 1)]
	speech_at = age + rng.randf_range(43, 72)
	cognition.authored(kind, last_line)

func ordinary_activity() -> void:
	var facility := get_parent()
	var points: Array[Dictionary] = []
	if facility.has_meta("builder_world"):
		set_goal("Observe","Otis",global_position,actor.camera.global_position)
		dwell_until = age + 8.
		return
	if room(global_position) == "chamber":
		points.append({"title": "auxiliary generator", "point": facility.generator.global_position + Vector3.BACK})
		points.append({"title": "administration terminal", "point": facility.get_node("Terminal").global_position + Vector3.UP})
	else:
		points.append({"title": "equipment bench", "point": facility.equipment_bench.global_position + Vector3.UP})
		var workspace: LayoutWorkspace = facility.get_node("InteractionUI").layout_editor.workspace
		for furniture in workspace.items.values():
			if furniture._type in ["drill_press", "workbench", "storage_cabinet"]:
				var record: Dictionary = furniture.get_meta("layout_record")
				points.append({"title": record.name, "id": record.id, "point": furniture.to_global(Vector3(0, 1.15, -0.65))})
	var candidates := points.filter(func(item: Dictionary) -> bool: return item.title not in recent_targets)
	if candidates.is_empty():
		candidates = points
	var choice: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
	investigate(choice.title, choice.point, 0)
	target_layout_id = choice.get("id", "")

func decide() -> void:
	var crane: BridgeCrane = get_parent().overhead_crane
	var moving := crane != null and absf(crane.bridge.velocity) + absf(crane.trolley.velocity) > 0.18
	if moving and not crane_moving:
		notice("crane", crane.hook.global_position)
	crane_moving = moving
	var actor_room := room(actor.global_position)
	var transitioned := actor_room != last_actor_room
	last_actor_room = actor_room
	if waiting:
		attention = actor.camera.global_position
		return
	var separation := global_position.distance_to(actor.global_position)
	if transitioned or (separation > 8.5 and age > dwell_until):
		following = true
	if idle_seconds > 56.0 and separation < 7:
		speak("idle")
		idle_seconds = 0
	if following and (interest_priority == 0 or age > dwell_until or transitioned):
		follow()
		if separation < 3.2 and room(global_position) == actor_room and age > dwell_until:
			following = false
			set_goal("Observe", "Otis", global_position, actor.camera.global_position)
			dwell_until = age + rng.randf_range(6, 17)
		return
	if age < dwell_until:
		return
	interest_priority = 0
	if resume_follow and separation > 4.5:
		following = true
		follow()
	elif rng.randf() < 0.28 and behavior != "Idle":
		set_goal("Idle", "station keeping", global_position, attention)
		dwell_until = age + rng.randf_range(13, 29)
	else:
		ordinary_activity()

func clearance(direction: Vector3, distance: float) -> float:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = flight_shape
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.collision_mask = WORLD
	query.motion = direction * distance
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.cast_motion(query)[0] * distance

func nearby_obstruction() -> Vector3:
	# Unlike a motion sweep this also finds a load that approaches a hovering probe.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = proximity_shape
	query.transform = Transform3D(Basis.IDENTITY, global_position)
	query.collision_mask = WORLD
	query.exclude = [get_rid()]
	var contact := get_world_3d().direct_space_state.get_rest_info(query)
	if not contact.is_empty():
		return contact.normal
	var held := actor.equipment.held_item()
	if held != null and held.global_position.distance_to(global_position) < 0.72:
		return held.global_position.direction_to(global_position)
	return Vector3.ZERO

func choose_steering(direction: Vector3, distance: float) -> Vector3:
	var probe := minf(1.15, distance)
	if clearance(direction, probe) >= probe - 0.005:
		return direction
	var side := direction.cross(Vector3.UP).normalized()
	var best := Vector3.ZERO
	var score := -INF
	for bias: Vector3 in [side, -side, Vector3.UP, Vector3.DOWN, side + Vector3.UP, -side + Vector3.UP]:
		var candidate := (direction * 0.28 + bias).normalized()
		var free := clearance(candidate, 0.95)
		var value := free + candidate.dot(steering) * 0.25
		if free > 0.38 and value > score:
			best = candidate
			score = value
	return best

func _physics_process(delta: float) -> void:
	age += delta
	if actor.global_position.distance_squared_to(previous_actor) > 0.06:
		previous_actor = actor.global_position
		idle_seconds = 0
	idle_seconds += delta
	if age >= decision_at:
		decision_at = age + 0.45
		decide()
	var displacement := desired_position - global_position
	var distance := displacement.length()
	var direction := displacement.normalized()
	if age >= steer_at:
		escape_direction = nearby_obstruction()
		if distance > 0.16:
			steering = choose_steering(direction, distance)
		else:
			steering = Vector3.ZERO
			if behavior == "Investigate":
				behavior = "Observe"
		steer_at = age + 0.18
	if not escape_direction.is_zero_approx():
		steering = escape_direction
		distance = maxf(0.7, distance)
	var player_gap := global_position - actor.camera.global_position
	if player_gap.length() < 0.85:
		steering = player_gap.normalized()
		distance = 0.85
	if age < recover_until:
		steering = contact_direction
		distance = maxf(distance, 0.75)
	var speed := minf(max_flight_speed if behavior == "Follow" else max_flight_speed * 0.70, distance * 1.7)
	commanded_velocity = steering * speed
	var stalled := linear_velocity.dot(direction) < 0.15 and distance >= last_approach_distance - 0.001
	if distance > 0.55 and (steering.dot(direction) < 0.5 or stalled):
		obstruction_time += delta
	else:
		obstruction_time = maxf(0, obstruction_time - delta * 0.5)
	last_approach_distance = distance
	if obstruction_time > 3.2:
		interest_priority = 0
		recent_event = "obstruction"
		if waiting:
			# Retain the requested station, but stop pressing against a blocked route.
			commanded_velocity = Vector3.ZERO
			if obstruction_time > 5.0:
				obstruction_time = 0
		else:
			following = false
			follow_side = -follow_side
			set_goal("Recover", "clearance", global_position, attention)
			dwell_until = age + 2.5
	chassis.express(age, behavior in ["Investigate", "Observe"], linear_velocity.length(), delta, age - optic_shake_at, cognition.player.playing)

	presentation.tick(self,delta)

func contact_with_otis(impulse: Vector3, world_point: Vector3, delta: float) -> void:
	var frame := Engine.get_physics_frames()
	if frame != player_contact_frame:
		player_contact_frame = frame
		last_player_impulse = 0.0
	# A floor contact and a side contact may arrive in the same sweep.
	var remaining := maxf(0, player_contact_force_n * delta - last_player_impulse)
	var limited := impulse.limit_length(remaining)
	if limited.is_zero_approx():
		return
	last_player_impulse += limited.length()
	apply_impulse(limited, (world_point - global_position).limit_length(CORE_RADIUS))
	if impulse.length() > 0.05:
		var away := impulse.normalized()
		if away.dot(Vector3.DOWN) > 0.85:
			# Slide out from under a standing load instead of driving into the deck.
			var lateral := (global_position - actor.global_position).slide(Vector3.UP)
			if lateral.length_squared() < 0.01:
				lateral = actor.global_basis.x * follow_side
			away = choose_steering(lateral.normalized(), 1.0)
		var speed := impulse.length() / mass
		displaced(away, world_point, speed)
		if speed > 0.85 and age >= next_optic_reaction:
			next_optic_reaction = age + 42.0
			if rng.randf() < 0.35:
				optic_shake_at = age + 0.7

func displaced(away: Vector3, source: Vector3, speed: float) -> void:
	contact_direction = away
	contact_point = source
	recover_until = age + 0.42
	if speed > 0.85 and age > contact_comment_at:
		contact_comment_at = age + 55.0
		speak("contact")

func _integrate_forces(body: PhysicsDirectBodyState3D) -> void:
	for i in body.get_contact_count():
		var collider := body.get_contact_collider_object(i)
		if collider is RigidBody3D or collider == actor:
			var normal := body.get_contact_local_normal(i).normalized()
			var closing := (body.get_contact_collider_velocity_at_position(i) - body.linear_velocity).dot(normal)
			if closing > 0.38:
				displaced(normal, body.get_contact_local_position(i), closing)
	# Gravity feed-forward and velocity feedback share the same finite thrust budget.
	var accel := ((commanded_velocity - body.linear_velocity) * 3.2).limit_length(4.2)
	thrust = (mass * (accel - body.total_gravity * hover_compensation)).limit_length(max_thrust_n)
	body.apply_central_force(thrust)
	var focus := contact_point if age < recover_until else attention
	if age >= optic_shake_at - 0.18 and age < optic_shake_at + 1.1:
		focus = actor.camera.global_position
	var nose := focus - body.transform.origin
	nose.y = 0
	if nose.length_squared() < 0.0001:
		nose = Vector3.FORWARD
	var level := Basis.looking_at(nose.normalized(), Vector3.UP)
	var bank := clampf(-accel.dot(level.x) * 0.04, -0.13, 0.13)
	var goal := level.rotated(level.z, bank)
	var error := (goal.get_rotation_quaternion() * body.transform.basis.get_rotation_quaternion().inverse()).normalized()
	if error.w < 0:
		error = -error
	var axis := Vector3(error.x, error.y, error.z)
	var rotation_error := axis.normalized() * (2.0 * atan2(axis.length(), error.w))
	stabilization_torque = (rotation_error * 2.20 - body.angular_velocity * 0.70).limit_length(max_torque_nm)
	body.apply_torque(stabilization_torque)

func diagnostics() -> String:
	return "AURORA  %s · %s · %s\nGOAL %s · EVENT %s · BLOCKED %.1fs · %.1f N / %.2f Nm" % [behavior, target_name,
		"assigned" if waiting or resume_follow else "independent", desired_position.snapped(Vector3.ONE * 0.1), recent_event, obstruction_time, thrust.length(), stabilization_torque.length()] + "\n" + cognition.diagnostics()
