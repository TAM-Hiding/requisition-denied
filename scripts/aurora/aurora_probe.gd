class_name AuroraProbe
extends InteractableObject
## Only interaction rays see this body. Flight sweeps the physical world, never pushes it.
const SENSOR_LAYER := 1 << 24
const WORLD := 1 | 2 | 16
const LINES := {
	"break": ["An unconventional approach to disassembly, Otis.", "I shall mark that fastener as permanently loosened."],
	"hammer": ["I assume that is an intentional maintenance procedure.", "Yes. I heard the first one."],
	"crane": ["I would prefer not to be underneath that.", "I'll observe the load test from here."],
	"idle": ["Are we waiting for something, or have you simply stopped?", "Take your time. The machinery already has."],
	"return": ["There you are. I was beginning to enjoy the silence.", "I'm here. What requires a second opinion?"]}
signal transmission(line: String)
var chassis := ProbeChassis.new()
var actor: OtisController
var behavior := "Investigate"
var target_name := "equipment bench"
var desired_position := Vector3.ZERO
var attention := Vector3.ZERO
var flight_velocity := Vector3.ZERO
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
var follow_side := 1.0
var resume_follow := false
var last_actor_room := ""

func _ready() -> void:
	definition = ObjectDefinition.new()
	definition.object_id = &"RD018-AURORA"
	definition.display_name = "Aurora"
	definition.description = "ASDI survey probe. Her optical assembly tracks movement independently of the flight chassis."
	super()
	freeze = true
	collision_layer = SENSOR_LAYER
	collision_mask = 0
	set_meta(&"no_fasteners", true)
	var hit := CollisionShape3D.new()
	var hull := SphereShape3D.new()
	hull.radius = 0.195
	hit.shape = hull
	add_child(hit)
	add_child(chassis)
	flight_shape.radius = 0.36
	proximity_shape.radius = 0.61
	actor = get_parent().get_node("Otis")
	previous_actor = actor.global_position
	last_actor_room = room(actor.global_position)
	attention = get_parent().equipment_bench.global_position + Vector3.UP
	desired_position = attention + Vector3(0.75, 0.57, 1.12)
	dwell_until = 9.0
	get_parent().activity.connect(notice)

func query_actions() -> Array[StringName]:
	var actions: Array[StringName] = [&"inspect"]
	actions.append(&"follow_me" if waiting or not following else &"return_to_me")
	if not waiting:
		actions.append(&"wait_here")
	return actions

func command(action: StringName) -> void:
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
		if action == &"return_to_me":
			speak("return")

func room(point: Vector3) -> String:
	return "hall" if point.z > 6.2 else "chamber"

func set_goal(mode: String, title: String, point: Vector3, look: Vector3) -> void:
	behavior = mode
	target_name = title
	desired_position = point
	attention = look
	obstruction_time = 0
	steer_at = 0

func follow() -> void:
	var eye := actor.camera.global_position
	var offset := actor.global_basis * Vector3(follow_side * 1.45, 0.22, 0.9)
	var goal := eye + offset
	if room(eye) != room(global_position) or (absf(global_position.z - 6.2) < 1.15 and absf(eye.z - 6.2) > 2):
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
	if LINES.has(kind) and (kind == "break" or rng.randf() < 0.60):
		speak(kind)

func speak(kind: String) -> void:
	if age < speech_at or global_position.distance_to(actor.global_position) > 10.0:
		return
	var choices: Array = LINES[kind].duplicate()
	choices.erase(last_line)
	last_line = choices[rng.randi_range(0, choices.size() - 1)]
	speech_at = age + rng.randf_range(43, 72)
	transmission.emit(last_line)

func ordinary_activity() -> void:
	var facility := get_parent()
	var points := {}
	if room(global_position) == "chamber":
		points["auxiliary generator"] = facility.generator.global_position + Vector3.BACK
		points["administration terminal"] = facility.get_node("Terminal").global_position + Vector3.UP
	else:
		points["equipment bench"] = facility.equipment_bench.global_position + Vector3.UP
		var workspace: LayoutWorkspace = facility.get_node("InteractionUI").layout_editor.workspace
		for furniture in workspace.items.values():
			if furniture._type in ["drill_press", "workbench", "storage_cabinet"]:
				points[String(furniture.get_meta("layout_record").name)] = furniture.to_global(Vector3(0, 1.15, -0.65))
	var candidates := points.keys().filter(func(title: String) -> bool: return title not in recent_targets)
	if candidates.is_empty():
		candidates = points.keys()
	var choice: String = candidates[rng.randi_range(0, candidates.size() - 1)]
	investigate(choice, points[choice], 0)

func decide() -> void:
	var crane: BridgeCrane = get_parent().overhead_crane
	var moving := absf(crane.bridge.velocity) + absf(crane.trolley.velocity) > 0.18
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
	var speed := minf(1.75 if behavior == "Follow" else 1.22, distance * 1.7)
	flight_velocity = flight_velocity.move_toward(steering * speed, delta * 2.1)
	var travel := flight_velocity.length() * delta
	if travel > 0.0001:
		var advance := minf(travel, maxf(0, clearance(flight_velocity.normalized(), travel + 0.035) - 0.035))
		global_position += flight_velocity.normalized() * advance
	if distance > 0.55 and steering.dot(direction) < 0.5:
		obstruction_time += delta
	else:
		obstruction_time = maxf(0, obstruction_time - delta * 0.5)
	if obstruction_time > 3.2 and not waiting:
		recent_event = "obstruction"
		interest_priority = 0
		following = false
		follow_side = -follow_side
		set_goal("Recover", "clearance", global_position, attention)
		dwell_until = age + 2.5
	var look := attention - global_position
	if look.length_squared() > 0.001:
		rotation.y = lerp_angle(rotation.y, atan2(-look.x, -look.z), 1.0 - exp(-delta * 2.2))
	chassis.position.y = sin(age * 1.34) * 0.012
	chassis.rotation.z = lerpf(chassis.rotation.z, clampf(flight_velocity.dot(global_basis.x) * -0.10, -0.14, 0.14), delta * 3)
	chassis.express(age, behavior in ["Investigate", "Observe"], flight_velocity.length(), delta)

func diagnostics() -> String:
	return "AURORA  %s · %s · %s\nGOAL %s · EVENT %s · BLOCKED %.1fs" % [behavior, target_name,
		"assigned" if waiting or resume_follow else "independent", desired_position.snapped(Vector3.ONE * 0.1), recent_event, obstruction_time]
