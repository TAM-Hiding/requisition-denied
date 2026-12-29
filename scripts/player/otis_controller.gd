class_name OtisController
extends CharacterBody3D
const Actions := preload("res://scripts/actions/body_actions.gd")
## Installed only by a department with an authored wake sequence.
var awakening: Node
var chassis := AndroidChassis.new()
var body_mass_kg: float:
	get: return chassis.effective(AndroidChassis.Attribute.MASS_KG)
var movement_speed: float:
	get: return chassis.effective(AndroidChassis.Attribute.WALK_MPS)
var acceleration: float:
	get: return chassis.effective(AndroidChassis.Attribute.ACCELERATION_MPS2)
@export var mouse_sensitivity: float = 0.0025
@export var camera_fov: float = 75.0
@export var tool_aim_fov: float = 57.0
@export var tool_aim_sensitivity: float = 0.75
var tool_aiming := false
# The tethered handpiece shares the sight transition without pinning workpieces
# or changing the pose of equipment in the belt.
var fusion_aiming := false
var precision_aiming: bool:
	get: return tool_aiming or fusion_aiming
@export var interaction_distance: float = 3.0
@export var gravity: float = 9.8
@export var interact_hold_threshold: float = 0.35
var equipment: EquipmentController
var physical_grip := PhysicalGrip.new(self)
var locomotion: OtisLocomotion
var view_camera: OtisViewCamera
var knowledge := PlayerKnowledge.new()
var survey_probe: AuroraProbe
var probe_piloting := false
var vehicle_seated := false
var controls_enabled: bool = true
@onready var placement: PrecisionPlacement = $PrecisionPlacement
@onready var camera: Camera3D = $Camera3D

func _ready() -> void:
	camera.fov = camera_fov
	equipment = EquipmentController.new()
	equipment.name = "Equipment"
	add_child(equipment)
	locomotion = OtisLocomotion.new()
	locomotion.name = "Locomotion"
	add_child(locomotion)
	view_camera = OtisViewCamera.new()
	view_camera.name = "ExternalCamera"
	add_child(view_camera)

func supporting_load_kg() -> float:
	return body_mass_kg + carrying_loads().total

func carrying_loads() -> Dictionary:
	var stored := equipment.inventory_mass_kg() if equipment != null else 0.0
	var equipped := equipment.equipped_mass_kg() if equipment != null else 0.0
	# Placement of owned equipment already counts in equipped load.
	var external := placement.suspended_mass_kg() if placement.is_grabbing() else 0.0
	return {"inventory": stored, "equipped": equipped, "external": external,
		"dragged": 0.0, "total": stored + equipped + external}

# Both pilot and stock use physical mouse travel, independent of viewport
# stretch. Relative is also supplied by virtual inputs without screen delta.
func look_motion(event: InputEventMouseMotion, gain: float) -> Vector2:
	var pixels := event.screen_relative if not event.screen_relative.is_zero_approx() else event.relative
	return pixels*(mouse_sensitivity*gain)

func _unhandled_input(event: InputEvent) -> void:
	if vehicle_seated: return
	if view_camera.route(event):
		get_viewport().set_input_as_handled()
		return
	locomotion.handle_input(event)
	if event is InputEventMouseMotion and locomotion.input_active():
		if placement.is_active() and placement.rotating:
			placement.rotate_from_mouse(event.relative)
			get_viewport().set_input_as_handled()
			return
		var angles := look_motion(event,tool_aim_sensitivity if precision_aiming else 1.)
		locomotion.try_turn(-angles.x)
		camera.rotation.x = clampf(camera.rotation.x - angles.y, -1.5, 1.5)

func equipped_tool() -> FasteningTool:
	return equipment.held_item() as FasteningTool if not equipment.placing else null

func set_tool_aiming(active: bool) -> void:
	var was_aiming := tool_aiming
	tool_aiming = active and equipped_tool() != null
	equipment.presentation.aim_requested = tool_aiming
	if tool_aiming:
		placement.set_rotating(false)
		placement.pin_workpiece()
	elif was_aiming:
		placement.resume_workpiece()

func _physics_process(delta: float) -> void:
	if fusion_aiming and (vehicle_seated or view_camera.orbiting or not controls_enabled or placement.input_suspended):
		fusion_aiming = false
	if vehicle_seated: return
	if tool_aiming and (equipped_tool() == null or not controls_enabled or placement.input_suspended):
		set_tool_aiming(false)
	camera.fov = move_toward(camera.fov, tool_aim_fov if precision_aiming else camera_fov, delta * 100.0)
	# Aurora yields underfoot. The lightweight probe must not carry the
	# player along with her as she steers out from under the capsule.
	var floor_layers := platform_floor_layers
	if standing_on_probe():
		platform_floor_layers = 0
	if awakening: awakening.prepare(delta)
	locomotion.tick(delta)
	if awakening: awakening.after_slide(delta)
	platform_floor_layers = floor_layers
	view_camera.tick(delta)

func standing_on_probe() -> bool:
	if not is_on_floor() or not is_instance_valid(survey_probe) or global_position.distance_squared_to(survey_probe.global_position) > 0.65 * 0.65:
		return false
	for i in get_slide_collision_count():
		var slide := get_slide_collision(i)
		for j in slide.get_collision_count():
			if slide.get_collider(j) == survey_probe and slide.get_normal(j).dot(up_direction) >= cos(floor_max_angle):
				return true
	return false

func physical_tool_exclusions() -> Array[RID]:
	var excluded: Array[RID] = [get_rid()]
	if is_instance_valid(survey_probe):
		excluded.append(survey_probe.get_rid())
	return excluded

func target_hit(include_probe := true, reach := -1.0) -> Dictionary:
	if reach < 0:
		reach = interaction_distance
	var eye := camera.global_position
	var shoulder := view_camera != null and view_camera.is_current() and view_camera.third_person and not view_camera.orbiting
	var view: Camera3D = view_camera if shoulder else camera
	var mask := 5 | PrecisionPlacement.WORKPIECE_LAYER
	if include_probe:
		mask |= AuroraProbe.SENSOR_LAYER
	if shoulder:
		mask |= collision_mask
	var exclusions: Array[RID] = [get_rid()]
	if not include_probe:
		exclusions = physical_tool_exclusions()
	var hit := Actions.sight(get_world_3d().direct_space_state,
		Actions.center_view(view),eye,reach,mask,exclusions,shoulder)
	if hit.is_empty(): return {}
	if hit.collider is PhysicsBody3D:
		hit.solver_body = hit.collider
		hit.collider = FasteningSystem.logical_body(hit.collider, hit.shape)
	return hit
