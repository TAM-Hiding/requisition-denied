class_name FasteningTool
extends InteractableObject

const CAPACITY := 20
const RANGE := 3.0
const HANDLE_CENTER := Vector3(0, -0.054, 0.10)
const MUZZLE := Vector3(0, 0.042, -0.19)
const REAR_SIGHT_TIP := Vector3(0, 0.105, 0.115)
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

func load_grade(index: int) -> void:
	recovered.append_array(rounds)
	rounds.clear()
	grade_index = posmod(index, GRADES.size())
	for bolt in recovered.duplicate():
		if bolt.grade == GRADES[grade_index] and rounds.size() < CAPACITY:
			recovered.erase(bolt)
			rounds.append(bolt)
	replenish()

func replenish() -> void:
	while rounds.size() < CAPACITY:
		rounds.append(system.create_round(GRADES[grade_index]))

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
	return {"issue": "", "origin": camera.global_position, "direction": -camera.global_basis.z}

func aim_feedback(camera: Camera3D, actor: PhysicsBody3D) -> Dictionary:
	var ray := aim_ray(camera, actor)
	if not ray.issue.is_empty():
		return ray
	var origin: Vector3 = ray.origin
	var direction: Vector3 = ray.direction
	var feedback: Dictionary
	if removing:
		var bolt := system.target_bolt(origin, direction, RANGE, actor)
		feedback = {"issue": "NO INTACT FASTENER TARGETED"} if bolt == null else {
			"a": bolt.a, "b": bolt.b, "issue": "", "bolt": bolt, "point": bolt.head(),
		}
	else:
		feedback = system.probe(origin, direction, RANGE, actor)
		if feedback.issue.is_empty():
			feedback.structural = system.anchored(system.physics_root(feedback.a)) or system.anchored(system.physics_root(feedback.b))
	if ray.get("prone", false):
		var end := origin + direction * RANGE
		var hit := system.cast(origin, end, [actor.get_rid(), get_rid()], true, actor.collision_mask)
		feedback.prone_point = feedback.get("point", hit.get("position", end))
	return feedback

func use(camera: Camera3D, actor: PhysicsBody3D) -> String:
	var ray := aim_ray(camera, actor)
	if not ray.issue.is_empty():
		FacilitySound.play(self,&"denied")
		return ray.issue
	return fire_ray(ray.origin,ray.direction,actor)

## Otis sights through aim_ray. A powered jaw uses the physical muzzle.
## Both operate this magazine and the same installation transaction.
func fire_ray(origin: Vector3, direction: Vector3, actor: PhysicsBody3D) -> String:
	if removing:
		system.reconcile()
		var target := system.target_bolt(origin, direction, RANGE, actor)
		if target != null and not system.assembly_available(target.a):
			FacilitySound.play(self,&"denied")
			return "PLACE ASSEMBLY BEFORE REMOVING FASTENERS"
		if not system.remove(target):
			FacilitySound.play(self,&"denied")
			return "NO INTACT FASTENER TARGETED"
		if target.grade == GRADES[grade_index] and rounds.size() < CAPACITY:
			rounds.append(target)
		else:
			recovered.append(target)
		if removal_behavior == "Timed":
			removal_remaining = removal_seconds
		FacilitySound.play(self,&"uni_remove")
		return "RECOVERED %s #%d" % [target.grade.title, target.id]
	if rounds.is_empty():
		FacilitySound.play(self,&"uni_empty")
		return "MAGAZINE EMPTY"
	var bolt := rounds.back() as InstalledFastener
	var issue := system.install(bolt, origin, direction, RANGE, actor)
	if not issue.is_empty():
		FacilitySound.play(self,&"denied")
		return issue
	rounds.pop_back()
	var message := "INSTALLED %s #%d" % [bolt.grade.title, bolt.id]
	if system.last_seating_mm > 0.0 or system.last_seating_degrees > 0.0:
		message += " · SEATED"
	var anchored := system.structural_anchor(bolt.a) != null
	FacilitySound.play(self,&"uni_anchor" if anchored else &"uni_install",1.0,bolt.head())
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
