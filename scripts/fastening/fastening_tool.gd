class_name FasteningTool
extends InteractableObject

const CAPACITY := 20
const RANGE := 3.0
const HANDLE_CENTER := Vector3(0, -0.054, 0.10)
# The handle and its UD-1 seating face stay put. The casing shortens
# forward of the grip, keeping an unchanged centerline for the driver.
const ENVELOPE := Vector3(.124,.189,.312)
const CENTER := Vector3(0,-.0155,.024)
const MUZZLE := Vector3(0,.042,-.126)
const REAR_SIGHT_TIP := Vector3(0,.071,.115)
const GRADES: Array[FastenerGrade] = [
	preload("res://data/fasteners/standard.tres"),
	preload("res://data/fasteners/grade_8.tres"),
	preload("res://data/fasteners/megabolt.tres"),
]
var system: FasteningSystem
var removing := false:
	set(value):
		removing = value
		if indicator != null:
			var color := Color("e4b968") if value else Color("83d6a8")
			indicator.albedo_color = color
			indicator.emission = color
var removal_behavior := "Timed"
var removal_seconds := 5.0
var removal_remaining := 0.0

func configure_removal(behavior: String, seconds: float) -> void:
	if behavior != removal_behavior:
		removing = false
		removal_remaining = 0.0
	removal_behavior = behavior
	removal_seconds = seconds
	removal_remaining = minf(removal_remaining, seconds)

func removal_input(pressed: bool) -> void:
	if removal_behavior == "Hold":
		removing = pressed
	elif pressed and removal_behavior == "Toggle":
		removing = not removing
	elif pressed:
		removing = true
		removal_remaining = removal_seconds

func update_removal(delta: float, input_allowed: bool) -> void:
	if not input_allowed:
		if removal_behavior == "Hold":
			removing = false
		return
	if removing and removal_behavior == "Timed":
		removal_remaining = maxf(0.0, removal_remaining - delta)
		if is_zero_approx(removal_remaining):
			removing = false

var grade_index := 0
var rounds: Array[InstalledFastener] = []
var recovered: Array[InstalledFastener] = []
var indicator: StandardMaterial3D
var _sleeve: Node3D
var _driver: Node3D
var _spin := 0
var _elapsed := 0.

func refuse() -> void:
	FacilitySound.play(self,&"denied")

func fit_driver() -> void:
	var model := preload("res://scripts/fastening/driver_skin.gd").new()
	_sleeve = model.sleeve(self)
	_driver = model.driver(self)
	model.shell(self)
	set_physics_process(false)

func _cycle(direction: int,point: Vector3,anchored := false) -> void:
	var cue := &"uni_remove" if direction<0 else (&"uni_anchor" if anchored else &"uni_install")
	FacilitySound.play(self,cue,.82,point)
	if not _sleeve: return
	_spin = direction
	_elapsed = 0.
	set_physics_process(true)

func _notification(what: int) -> void:
	# Inventory takes the body out of processing before rebuilding its
	# display copy. A partial stroke must not reappear on a later draw.
	if what==NOTIFICATION_DISABLED and _spin:
		_rest()

func _rest() -> void:
	_spin = 0
	_driver.rotation.z = 0.
	_sleeve.position = MUZZLE
	set_physics_process(false)

func _physics_process(delta: float) -> void:
	if not _spin: return
	var previous := _elapsed
	_elapsed += delta
	# One stroke per physical driver. A subsequent accepted action replaces
	# the tail of the previous one. No timers, independent shots or tweens.
	var squeeze := smoothstep(0.,.045,_elapsed)
	var release := smoothstep(.176,.28,_elapsed)
	var chatter := sin(TAU*21.*_elapsed)*.0016 if _elapsed>.045 and _elapsed<.176 else 0.
	_sleeve.position = MUZZLE+Vector3.BACK*(.012*squeeze*(1.-release)+chatter)
	_driver.rotation.z = _spin*TAU*3.*smoothstep(.024,.21,_elapsed)
	for hit in [.055,.102,.149]:
		if previous<hit and _elapsed>=hit:
			FacilitySound.play(self,&"wrench_engage" if hit==.102 else &"wrench_tick",.44)
	if previous<.176 and _elapsed>=.176:
		FacilitySound.play(self,&"bolt_out" if _spin<0 else &"wrench_snap",.48)
	if _elapsed>=.28: _rest()

## Both operators resolve the same input map. A physical jaw queues the
## command for the next physics tick, where it rechecks the grip and ray.
enum Command { NONE, FIRE, AIM, LOWER, MODE, MODE_UP, GRADE, REFILL }

static func command(event: InputEvent) -> Command:
	if event.is_echo(): return Command.NONE
	if event.is_action_pressed("tool_primary"): return Command.FIRE
	if event.is_action_pressed("tool_secondary_aim"): return Command.AIM
	if event.is_action_released("tool_secondary_aim"): return Command.LOWER
	if event.is_action_pressed("tool_mode_toggle"): return Command.MODE
	if event.is_action_released("tool_mode_toggle"): return Command.MODE_UP
	if event.is_action_pressed("tool_grade"): return Command.GRADE
	if event.is_action_pressed("tool_replenish"): return Command.REFILL
	return Command.NONE

## Body-specific capabilities are trigger geometry, sighting and supply.
## Otis uses the existing workshop replenishment rule. A fabricated body
## can only take matching serialized rounds from a reachable rack.
func operate(action: Command, trigger: Callable, aim: Callable, supply := Callable()) -> String:
	match action:
		Command.FIRE: return trigger.call()
		Command.AIM,Command.LOWER: aim.call(action == Command.AIM)
		Command.MODE,Command.MODE_UP:
			var previous := removing
			removal_input(action == Command.MODE)
			if previous != removing: FacilitySound.play(self,&"uni_cycle")
			return "UNI-BOLT · REMOVE" if removing else "UNI-BOLT · INSTALL"
		Command.GRADE,Command.REFILL:
			var change := action == Command.GRADE
			if change: load_grade(grade_index+1,false)
			if rounds.size() == CAPACITY and not change: return "Magazine full"
			var before := rounds.size()
			if before < CAPACITY:
				if supply.is_valid(): supply.call(self)
				else: replenish()
			if change or rounds.size() > before: FacilitySound.play(self,&"uni_reload")
			if before < CAPACITY and rounds.size() == before: return "No matching rounds in reach"
	return ""

func load_grade(index: int, auto_fill := true) -> void:
	recovered.append_array(rounds)
	rounds.clear()
	grade_index = posmod(index, GRADES.size())
	for bolt in recovered.duplicate():
		if bolt.grade == GRADES[grade_index] and rounds.size() < CAPACITY:
			recovered.erase(bolt)
			rounds.append(bolt)
	if auto_fill: replenish()

func replenish() -> void:
	while rounds.size() < CAPACITY:
		rounds.append(system.create_round(GRADES[grade_index]))

static func sight_blend(previous: float, requested: bool, delta: float) -> float:
	return move_toward(previous, 1.0 if requested else 0.0, maxf(0.0, delta) * 8.0)

static func sight_pose(blend: float) -> Vector3:
	return Vector3(0.27, -0.25, -0.56).lerp(Vector3(0, -REAR_SIGHT_TIP.y, -0.48), blend)

func aim_ray(camera: Camera3D, actor: PhysicsBody3D) -> Dictionary:
	if actor is OtisController and actor.equipment.held_item() == self and actor.equipment.presentation.uses_prone_grip():
		var presentation: HeldItemPresentation = actor.equipment.presentation
		var pose := presentation.prone_grip_pose()
		var origin := pose * MUZZLE
		if presentation.station_active or not presentation.prone_pose_clear(pose) \
				or not system.cast(pose * HANDLE_CENTER, origin, [actor.get_rid(), get_rid()], true, actor.collision_mask).is_empty():
			return {"issue": "TOOL OBSTRUCTED"}
		return {"issue": "", "origin": origin, "direction": -pose.basis.z, "prone": true}
	if actor is OtisController and actor.view_camera.third_person and actor.view_camera.is_current() and not actor.view_camera.orbiting:
		var selected: Dictionary = actor.target_hit(false, RANGE)
		if selected.is_empty():
			return {"issue": "NO REACHABLE TARGET SURFACE"}
		return {"issue": "", "origin": actor.camera.global_position, "direction": actor.camera.global_position.direction_to(selected.position)}
	var view := preload("res://scripts/actions/body_actions.gd").center_view(camera)
	return {"issue": "", "origin": view.origin, "direction": -view.basis.z}

func aim_feedback(camera: Camera3D, actor: PhysicsBody3D) -> Dictionary:
	var ray := aim_ray(camera, actor)
	if not ray.issue.is_empty():
		return ray
	var origin: Vector3 = ray.origin
	var direction: Vector3 = ray.direction
	var feedback := feedback_ray(origin,direction,actor)
	if ray.get("prone", false):
		var end := origin + direction * RANGE
		var hit := system.cast(origin, end, [actor.get_rid(), get_rid()], true, actor.collision_mask)
		feedback.prone_point = feedback.get("point", hit.get("position", end))
	return feedback

func feedback_ray(origin: Vector3, direction: Vector3, actor: PhysicsBody3D) -> Dictionary:
	if removing:
		var bolt := system.target_bolt(origin,direction,RANGE,actor)
		return {"issue":"NO INTACT FASTENER TARGETED"} if bolt == null else {
			"a":bolt.a,"b":bolt.b,"issue":"","bolt":bolt,"point":bolt.head(),
		}
	var feedback := system.probe(origin,direction,RANGE,actor)
	if feedback.has("gap") and feedback.gap > FasteningSystem.MAX_GAP:
		feedback.issue = "GAP %.1f mm / %.0f mm max · mate faces first" % [feedback.gap*1000.,FasteningSystem.MAX_GAP*1000.]
	if feedback.issue.is_empty():
		feedback.structural = system.anchored(system.physics_root(feedback.a)) or system.anchored(system.physics_root(feedback.b))
	return feedback

func use(camera: Camera3D, actor: PhysicsBody3D) -> String:
	var ray := aim_ray(camera, actor)
	if not ray.issue.is_empty():
		refuse()
		return ray.issue
	return fire_ray(ray.origin,ray.direction,actor)

## Otis sights through aim_ray. A powered jaw uses the physical muzzle.
## Both operate this magazine and the same installation transaction.
func fire_ray(origin: Vector3, direction: Vector3, actor: PhysicsBody3D) -> String:
	if removing:
		system.reconcile()
		var target := system.target_bolt(origin, direction, RANGE, actor)
		if target != null and not system.assembly_available(target.a):
			refuse()
			return "PLACE ASSEMBLY BEFORE REMOVING FASTENERS"
		var point := target.head() if target else global_position
		if not system.remove(target):
			refuse()
			return "NO INTACT FASTENER TARGETED"
		if target.grade == GRADES[grade_index] and rounds.size() < CAPACITY:
			rounds.append(target)
		else:
			recovered.append(target)
		if removal_behavior == "Timed":
			removal_remaining = removal_seconds
		_cycle(-1,point)
		return "RECOVERED %s #%d" % [target.grade.title, target.id]
	if rounds.is_empty():
		FacilitySound.play(self,&"uni_empty")
		return "MAGAZINE EMPTY"
	var bolt := rounds.back() as InstalledFastener
	var issue := system.install(bolt, origin, direction, RANGE, actor)
	if not issue.is_empty():
		refuse()
		return issue
	rounds.pop_back()
	var message := "INSTALLED %s #%d" % [bolt.grade.title, bolt.id]
	if system.last_seating_mm > 0.0 or system.last_seating_degrees > 0.0:
		message += " · SEATED"
	var anchored := system.structural_anchor(bolt.a) != null
	_cycle(1,bolt.head(),anchored)
	return message + " · STRUCTURALLY ANCHORED" if anchored else message

func hud_text() -> String:
	return "%s™  |  %s  |  %s  |  %d/%d  ·  %d IN RESERVE" % [
		definition.properties.get("hud_name", "UNI-BOLT"),
		"REMOVE" if removing else "INSTALL", GRADES[grade_index].title.to_upper(), rounds.size(), CAPACITY, recovered.size()]

func inventory_state() -> Dictionary:
	var state := super.inventory_state()
	var magazine: Array[Dictionary] = []
	var reserve: Array[Dictionary] = []
	for bolt in rounds:
		magazine.append({"id": bolt.id, "grade": bolt.grade.resource_path})
	for bolt in recovered:
		reserve.append({"id": bolt.id, "grade": bolt.grade.resource_path})
	state.tool = {"grade": grade_index, "rounds": magazine, "recovered": reserve,
		"removing": removing, "removal_remaining": removal_remaining,
		"removal_behavior": removal_behavior, "removal_seconds": removal_seconds}
	return state
