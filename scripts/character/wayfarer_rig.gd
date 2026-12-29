class_name WayfarerRig
extends Node3D
## Visual joint hierarchy. Motion input is read from the gameplay controller.
const CHASSIS_ID := &"icf01.wayfarer"
const MODULES := {
	&"core": preload("res://scenes/character/core.tres"),
	&"head": preload("res://scenes/character/head.tres"),
	&"upper_arm": preload("res://scenes/character/upper_arm.tres"),
	&"forearm": preload("res://scenes/character/forearm.tres"),
	&"forearm_service": preload("res://scenes/character/forearm_service.tres"),
	&"hand": preload("res://scenes/character/hand.tres"),
	&"thigh": preload("res://scenes/character/thigh.tres"),
	&"shin": preload("res://scenes/character/shin.tres"),
	&"foot": preload("res://scenes/character/foot.tres"),
}
const REST_WRIST_CANT := deg_to_rad(12.0)
const FIRST_PERSON_ITEM := 1 << 18
const EXTERNAL_ONLY := 1 << 19
var remote_camera: Camera3D
var core: Node3D
var thigh_visual := Node3D.new()
var thigh_occupied := false
var belt_visual: Node3D
var satchel_visual := preload("res://scripts/character/industrial_satchel.gd").new()
var head: Node3D
var limbs: Array[Dictionary] = []
var _pre_grip_bases := {}
var _waist_mounts := {}
var owners := preload("res://scripts/character/limb_requests.gd").new()
var passive := preload("res://scripts/character/passive_palm.gd").new()
var _leaving_rest := 0.
var posture_path := preload("res://scripts/character/wayfarer_posture.gd").new()
var gait_phase := 0.0
var _steps := preload("res://scripts/character/wayfarer_steps.gd").new()
var time_alive := 0.0
var jump_age := -1.0
var jump_lead := 1.0
var pose_random := RandomNumberGenerator.new()
var landing_age := -1.0
var landing_strength := 0.0
var previous_yaw := 0.0
var displayed_item: InteractableObject
var display_meshes: Dictionary
var original_layers: Dictionary
var _exterior_mesh_layers: Dictionary
var _restore_exterior_eye_layer := false
var _both_eye_arms := false
@onready var actor := get_parent() as OtisController

func _ready() -> void:
	visible = false
	core = mount(self, "CoreChassis", MODULES[&"core"], 0.0)
	core.position.y = 0.94
	belt_visual = Node3D.new()
	belt_visual.name = "WornWorkshopBelt"
	core.add_child(belt_visual)
	belt_visual.position.y = 0.088
	satchel_visual.name = "IndustrialSatchel"
	core.get_node("RearEquipmentMount").add_child(satchel_visual)
	satchel_visual.transform = satchel_visual.tuning.attachment_transform()
	head = mount(core.get_node("HeadMount"), "HeadModule", MODULES[&"head"], 0.0)
	for side in [-1.0, 1.0]:
		var label := "Left" if side < 0.0 else "Right"
		var shoulder := mount(core.get_node(label + "ShoulderMount"), label + "UpperArm", MODULES[&"upper_arm"], side)
		var forearm := mount(shoulder.get_node("ElbowConnection"), label + "Forearm", MODULES[&"forearm"], side)
		var hand := mount(forearm.get_node("WristConnection"), label + "Hand", MODULES[&"hand"], side)
		hand.basis = resting_wrist(side)
		var thigh := mount(core.get_node(label + "HipMount"), label + "Thigh", MODULES[&"thigh"], side)
		if side > 0:
			thigh_visual.name = "RightThighSocket"
			thigh.add_child(thigh_visual)
			thigh_visual.position = Vector3(0.113, -0.10, 0.04)
		var shin := mount(thigh.get_node("KneeConnection"), label + "Shin", MODULES[&"shin"], side)
		var foot := mount(shin.get_node("AnkleConnection"), label + "Foot", MODULES[&"foot"], side)
		limbs.append({"side": side, "label": label, "shoulder": shoulder, "forearm": forearm,
			"hand": hand, "thigh": thigh, "shin": shin, "foot": foot})


func mount(parent: Node3D, slot: String, definition: ChassisModuleDefinition, side: float) -> Node3D:
	var module := definition.instantiate_module()
	if module == null:
		return null
	if "side" in module:
		module.set("side", side)
	module.name = slot
	parent.add_child(module)
	return module

func replace_forearm(side_index: int, definition: ChassisModuleDefinition) -> bool:
	if side_index < 0 or side_index >= limbs.size() or definition == null 			or definition.category != &"forearm" or definition.mounting_interface != &"elbow":
		return false
	var limb := limbs[side_index]
	var old: Node3D = limb.forearm
	var hand: Node3D = limb.hand
	var replacement := definition.instantiate_module()
	if replacement == null:
		return false
	var wrist := replacement.get_node_or_null("WristConnection") as Marker3D
	if wrist == null or not wrist.transform.is_equal_approx((hand.get_parent() as Marker3D).transform) 			or not replacement.get_node_or_null("ElbowConnection") is Marker3D 			or not replacement.get_node_or_null("ForearmAccessoryMount") is Marker3D:
		replacement.free()
		return false
	if "side" in replacement:
		replacement.set("side", limb.side)
	var parent := old.get_parent()
	parent.remove_child(old)
	replacement.name = limb.label + "Forearm"
	replacement.transform = old.transform
	parent.add_child(replacement)
	hand.reparent(wrist, false)
	old.queue_free()
	limb.forearm = replacement
	return true

func _process(delta: float) -> void:
	if actor.awakening and not actor.vehicle_seated: return
	advance_pose(delta)

## During the awakening, sample once in the 60 Hz movement step. This is the
## same skeleton used for presentation, including the fitted forearm.
func advance_pose(delta: float) -> void:
	if actor.equipment == null:
		return
	if not actor.equipment.changed.is_connected(refresh_belt):
		actor.equipment.changed.connect(refresh_belt)
		refresh_belt()
	if not actor.locomotion.jumped.is_connected(start_jump):
		actor.locomotion.jumped.connect(start_jump)
		actor.locomotion.landed.connect(start_landing)
	# IK owns the whole local basis for one rendered frame. Restore the normal
	# pose before its hinge animation updates a subset of rotation axes.
	for joint: Node3D in _pre_grip_bases:
		if is_instance_valid(joint): joint.basis = _pre_grip_bases[joint]
	_pre_grip_bases.clear()
	for hip: Node3D in _waist_mounts:
		hip.transform = _waist_mounts[hip]
	_waist_mounts.clear()
	var held := actor.equipment.held_item()
	var holding := is_instance_valid(held) and not actor.equipment.placing
	if actor.awakening: transform = Transform3D.IDENTITY
	animate(delta, holding and not actor.equipment.holster.left_carry(), actor.placement.is_active())
	var prone_tool := holding and actor.locomotion.posture == OtisLocomotion.Posture.PRONE
	var show_aim_arm := prone_tool and actor.camera.is_current() and actor.controls_enabled and held is FasteningTool \
		and (actor.tool_aiming or actor.equipment.presentation.aim_blend > 0.0)
	var gripping := actor.physical_grip.active
	resolve_arms(holding,gripping,delta)
	if gripping:
		# Looking around while hanging must not cross the two rigid arms.
		# Keep shoulder order fixed to the member until release.
		_pre_grip_bases[core] = core.basis
		var right := actor.physical_grip.shoulder_axis()
		var yaw := actor.global_basis.x.signed_angle_to(right, Vector3.UP)
		core.global_basis = Basis(Vector3.UP, yaw) * core.global_basis
	var reaching: bool = actor.awakening != null and actor.awakening.pose(self,holding)
	if gripping:
		for limb in limbs:
			for joint: Node3D in [limb.shoulder,limb.forearm,limb.hand]:
				_pre_grip_bases[joint] = joint.basis
			pose_grip_arm(limb, actor.physical_grip.hand_point(limb.side))
	update_eye_arm(show_aim_arm or ((gripping or reaching) and actor.camera.is_current()), gripping or reaching)
	if not actor.view_camera.is_current():
		var remote := is_instance_valid(remote_camera) and remote_camera.is_current()
		visible = remote or actor.probe_piloting or show_aim_arm or gripping or reaching
	if prone_tool or not visible:
		clear_display_item()
	else:
		update_display_item(held if holding and held.visible and not actor.vehicle_seated else null)

func refresh_belt() -> void:
	var thigh_socket := actor.equipment.workshop.thigh_socket
	thigh_occupied = is_instance_valid(thigh_socket) and not thigh_socket.storage.items().is_empty()
	WorkshopEquipmentVisual.build_thigh(thigh_visual, thigh_socket)
	WorkshopEquipmentVisual.build_belt(belt_visual, actor.equipment.workshop.belt)
	if not _exterior_mesh_layers.is_empty():
		for mesh: MeshInstance3D in belt_visual.find_children("*", "MeshInstance3D", true, false) + thigh_visual.find_children("*", "MeshInstance3D", true, false):
			_exterior_mesh_layers[mesh] = mesh.layers
			mesh.layers = EXTERNAL_ONLY

func update_eye_arm(active: bool, both := false) -> void:
	if active and not _exterior_mesh_layers.is_empty() and _both_eye_arms != both:
		update_eye_arm(false)
	if active and _exterior_mesh_layers.is_empty():
		_both_eye_arms = both
		var right_arm: Node3D = limbs[1].shoulder
		var left_arm: Node3D = limbs[0].shoulder
		for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
			if not right_arm.is_ancestor_of(mesh) and not (both and left_arm.is_ancestor_of(mesh)):
				_exterior_mesh_layers[mesh] = mesh.layers
				mesh.layers = EXTERNAL_ONLY
		_restore_exterior_eye_layer = (actor.camera.cull_mask & EXTERNAL_ONLY) != 0
		actor.camera.cull_mask &= ~EXTERNAL_ONLY
	elif not active and not _exterior_mesh_layers.is_empty():
		for mesh: MeshInstance3D in _exterior_mesh_layers:
			if is_instance_valid(mesh):
				mesh.layers = _exterior_mesh_layers[mesh]
		_exterior_mesh_layers.clear()
		if _restore_exterior_eye_layer:
			actor.camera.cull_mask |= EXTERNAL_ONLY

func worn_anchor(attachment: WorkshopWearable = null) -> Node3D:
	if attachment != null:
		if attachment == actor.equipment.workshop.thigh_socket:
			return thigh_visual
		var socket := belt_visual.get_node_or_null(NodePath(String(attachment.definition.object_id))) as Node3D
		if socket != null:
			return socket
	return belt_visual

func right_grip() -> Marker3D:
	return limbs[1].hand.get_node("ToolAlignment") as Marker3D

static func resting_wrist(side: float) -> Basis:
	# Turn the palm toward the thigh, then tip the fingers inward in the
	# forearm frame. The grip frame stays the reference for equipment.
	return Basis(Vector3.BACK, -side * REST_WRIST_CANT) * Basis(Vector3.UP, side * PI / 2.0)

static func standing_wrist(side: float) -> Basis:
	# Counter the relaxed elbow flex and wider arm spacing so fingers hang down.
	return Basis(Vector3.RIGHT, -0.21) * Basis(Vector3.BACK, -side * 0.08) * resting_wrist(side)

func start_jump() -> void:
	jump_lead = -1.0 if pose_random.randi_range(0, 1) == 0 else 1.0
	jump_age = 0.0
	landing_age = -1.0

func start_landing(speed: float) -> void:
	jump_age = -1.0
	landing_age = 0.0
	landing_strength = clampf((speed - 0.7) / 4.5, 0, 1)

static func occupied_wrist() -> Basis:
	# Rotate the palm inward about the long forearm axis. Flexion comes
	# from the elbow. Both grasp types share the same neutral wrist.
	return Basis(Vector3.UP, PI / 2.0)

func seated_pose() -> void:
	_steps.reset()
	transform = Transform3D.IDENTITY
	core.position = Vector3(0,0.08,0)
	core.rotation = Vector3(-0.05,0,0)
	head.rotation = Vector3(clampf(actor.camera.rotation.x,-0.2,0.25),clampf(actor.camera.rotation.y,-0.65,0.65),0)
	for limb in limbs:
		limb.thigh.rotation = Vector3(1.48,0,limb.side * 0.10)
		limb.shin.rotation = Vector3(-1.53,0,0)
		limb.foot.rotation = Vector3(0.05,0,0)
		limb.shoulder.rotation = Vector3(0.31,0,limb.side * 0.13)
		limb.forearm.rotation = Vector3(0.93,0,0)
		limb.hand.basis = resting_wrist(limb.side)
	jump_age = -1.0
	landing_age = -1.0

func animate(delta: float, holding: bool, manipulating: bool) -> void:
	if actor.vehicle_seated:
		posture_path.advance(0,1.)
		seated_pose()
		return
	time_alive += delta
	var movement := Vector2(actor.velocity.x, actor.velocity.z).length()
	var local_velocity := actor.global_basis.inverse() * Vector3(actor.velocity.x, 0, actor.velocity.z)
	var forward := clampf(-local_velocity.z / maxf(movement, 0.01), -1, 1)
	var lateral := clampf(local_velocity.x / maxf(movement, 0.01), -1, 1)
	var crouched := actor.locomotion != null and actor.locomotion.posture == OtisLocomotion.Posture.CROUCHING
	var prone := actor.locomotion != null and actor.locomotion.posture == OtisLocomotion.Posture.PRONE
	var climbing := actor.locomotion != null and actor.locomotion.climbing
	var standing := not (climbing or prone or crouched)
	var clear_tool := passive.clear_worktop(actor,holding and standing and not actor.tool_aiming,delta)
	var compression := 0.0
	var leg_lift := 0.0
	var free_arm_lift := 0.0
	if jump_age >= 0.0:
		jump_age += delta
	if landing_age >= 0.0:
		landing_age += delta
		if landing_age > 0.34:
			landing_age = -1.0
	if standing and jump_age >= 0.0 and jump_age < 0.13:
		# Show compression then extension over the first centimeters of
		# travel. The physics controller has already responded to input.
		compression = 0.83 * (1.0 - smoothstep(0.025, 0.12, jump_age))
		free_arm_lift = 0.25 * smoothstep(0.03, 0.13, jump_age)
	elif standing and not actor.is_on_floor() and (jump_age >= 0.0 or actor.velocity.y < -0.7):
		var tuck := smoothstep(-3.1, 1.2, actor.velocity.y)
		leg_lift = 0.13 + tuck * (0.80 if jump_age >= 0.0 else 0.40)
		free_arm_lift = 0.28 + 0.12 * tuck
	elif standing and landing_age >= 0.0:
		compression = landing_strength * smoothstep(0, 0.045, landing_age) * (1.0 - smoothstep(0.065, 0.34, landing_age))
		free_arm_lift = 0.32 * compression
	# Airborne changes use actual horizontal motion. Held tools keep their
	# grasp, so the empty arm takes a little more of the balancing motion.
	var forward_jump := clampf(-local_velocity.z / actor.movement_speed, -1, 1)
	var side_jump := clampf(local_velocity.x / actor.movement_speed, -1, 1)
	var climb_pose: Array = []
	var ledge_brace := 0.0
	if climbing:
		var progress := actor.locomotion.climb_progress
		climb_pose = preload("res://scripts/character/wayfarer_climb_poses.gd").sample(
			actor.locomotion.climb_variant, progress)
		# A short ledge calls for a deep brace instead of an overhead pull.
		ledge_brace = (1.0 - smoothstep(0.65, 1.15, actor.locomotion.climb_rise)) \
			* smoothstep(0, 0.19, progress) * (1.0 - smoothstep(0.60, 0.87, progress))
	var stride := clampf(movement / maxf(actor.movement_speed, 0.01), 0.0, 1.0)
	var crawl_stride := 0.0
	if prone:
		crawl_stride = clampf(stride / maxf(actor.locomotion.tuning.crawl_multiplier, 0.01), 0.0, 1.0)
	gait_phase = fposmod(gait_phase + movement * delta * (6.5 if prone else 2.65), TAU)
	var yaw_delta := angle_difference(previous_yaw, actor.rotation.y)
	previous_yaw = actor.rotation.y
	var blend := 1.0 - exp((-26.0 if climbing else -12.0) * delta)
	var turning := clampf(yaw_delta / maxf(delta, 0.001), -2.0, 2.0)
	# Articulate the same joints and collision capsule. Counter-rotate the
	# trunk over the supporting leg and lead the heel into the next step.
	var unrestrained := not climbing and not actor.physical_grip.active
	var returning := standing and posture_path.phase>0. and jump_age<0. and unrestrained
	posture_path.advance(actor.locomotion.posture if unrestrained else 0,delta if unrestrained and jump_age<0. else 1.)
	var low_pose := returning or posture_path.phase>0.
	position = Vector3.ZERO
	rotation.x = 0.
	var prone_aim := 0.0
	if prone and holding:
		prone_aim = actor.equipment.presentation.aim_blend
	var aim_transition := sin(PI * prone_aim)
	var stepping := false
	if standing and not low_pose and actor.is_on_floor() and not actor.physical_grip.active and landing_age < 0. and jump_age < 0. and absf(rotation.x) < .01:
		stepping = _steps.advance(actor, delta)
	else:
		_steps.reset()
	var core_height := (0.465 if crouched else 0.94) + 0.019 * absf(cos(gait_phase)) * stride
	var core_angles := Vector3(0.12 if crouched else 0.0, 0, turning * 0.026)
	if stepping:
		core_height = .94 - _steps.weight * (.037 + .027 * absf(_steps.twist))
		core_angles.y = .085 * _steps.twist
		core_angles.z -= .032 * _steps.shift
		core_angles.x = -.05 * stride * forward
	elif standing and actor.is_on_floor() and not actor.physical_grip.active:
		core_angles.y = .065*sin(gait_phase)*stride*forward
		core_angles.z += .025*cos(gait_phase)*stride
		core_angles.x += .035*stride*forward
	core_height -= compression * 0.125
	core_angles.x -= 0.20 * compression + 0.07 * leg_lift
	if actor.physical_grip.active:
		var effort := actor.global_basis.inverse() * actor.physical_grip.force_n
		core_angles.x += clampf(effort.z / 2200.0, -0.16, 0.16)
		if not actor.is_on_floor():
			leg_lift = 0.26 + 0.12 * minf(movement, 1.5)
			core_angles.x += .12 * actor.physical_grip.swing_input
	var core_forward := 0.0
	if climbing:
		core_height += climb_pose[1].x
		core_forward = climb_pose[1].y
		core_angles = climb_pose[0]
		core_angles.x = lerpf(core_angles.x, -1.08, ledge_brace)
		core_height = lerpf(core_height, 0.46, ledge_brace)
		core_forward *= 1.0 - ledge_brace * 0.75
	if prone:
		core_angles.z = sin(gait_phase) * crawl_stride * 0.012
		core_angles.x = aim_transition * 0.018
		core_forward = -aim_transition * 0.020
	var shift := .021 * _steps.shift if stepping else 0.
	core.position = core.position.lerp(Vector3(shift, core_height, -core_forward), blend)
	core.rotation = core.rotation.lerp(core_angles, blend)
	var low_stride := crawl_stride if prone else stride
	if low_pose:
		posture_path.pose(self,core,low_stride,sin(gait_phase),aim_transition)
	elif standing and resting_idle(movement,holding,manipulating):
		core.rotation.z += .0016*sin(time_alive*1.25)*blend
	var gaze := clampf(actor.camera.rotation.x, -0.32, 0.38)
	var prone_head_pitch := -rotation.x - core.rotation.x + 0.06 if prone else 0.0
	head.rotation.x = lerpf(head.rotation.x, gaze + prone_head_pitch + sin(time_alive * 1.8) * 0.018, blend)
	head.rotation.y = lerpf(head.rotation.y, turning * (0.04 if prone else 0.12), blend)
	for limb in limbs:
		var wave := sin(gait_phase) * float(limb.side)
		var thigh: Node3D = limb.thigh
		var shin: Node3D = limb.shin
		var foot: Node3D = limb.foot
		var shoulder: Node3D = limb.shoulder
		var forearm: Node3D = limb.forearm
		var hand: Node3D = limb.hand
		var leg_swing := wave * forward
		var crawl_pull := wave * crawl_stride * (1.0 if forward >= 0.0 else -1.0)
		var hip_goal := leg_swing * stride * (0.38 if standing else 0.31)
		var knee_goal := -maxf(0.0, leg_swing) * stride * 0.43
		if standing:
			var swing_phase := wave * forward + .22*cos(gait_phase)*float(limb.side)*absf(forward)
			knee_goal = -maxf(0.,swing_phase)*stride*.62
		var resting := not (crouched or prone or climbing)
		if resting:
			hip_goal += .36*actor.physical_grip.swing_input
			knee_goal -= .33*maxf(0,actor.physical_grip.swing_input)
			hip_goal += 0.06 + compression * 0.57 + leg_lift * (0.37 + limb.side * (0.09 * jump_lead + 0.09 * forward_jump))
			knee_goal -= 0.13 + compression * 1.15 + leg_lift * (0.93 + limb.side * (0.16 * jump_lead + 0.13 * forward_jump))
		if crouched:
			hip_goal += 1.15
			knee_goal -= 2.3
		elif prone:
			hip_goal = 0.065 + maxf(0.0, -crawl_pull) * 0.13
			knee_goal = -hip_goal - 0.12 - maxf(0.0, -crawl_pull) * 0.08
		elif climbing:
			var index := 0 if limb.side < 0 else 1
			hip_goal = climb_pose[3][index]
			knee_goal = climb_pose[3][index + 2]
			hip_goal += ledge_brace * 0.36
			knee_goal -= ledge_brace * 0.47
		thigh.rotation.x = lerpf(thigh.rotation.x, hip_goal, blend)
		var leg_roll: float = -wave * stride * lateral * 0.24 + (0.008 * float(limb.side) if resting else 0.0)
		thigh.rotation.z = lerpf(thigh.rotation.z, leg_roll + leg_lift * side_jump * 0.11, blend)
		var hip_spread: float = limb.side * (0.06 + maxf(0.0, -crawl_pull) * 0.10) if prone else turning * 0.06 * limb.side
		thigh.rotation.y = lerpf(thigh.rotation.y, hip_spread, blend)
		shin.rotation.x = lerpf(shin.rotation.x, knee_goal, blend)
		var foot_goal := -0.75 * (thigh.rotation.x + shin.rotation.x)
		if prone:
			foot_goal = -0.25 - rotation.x - core.rotation.x - thigh.rotation.x - shin.rotation.x
		foot.rotation = foot.rotation.lerp(Vector3(foot_goal, 0, 0), blend)
		if low_pose:
			posture_path.leg(actor,limb,wave,low_stride,local_velocity.normalized())
		if stepping:
			leg_swing = _steps.reach[0 if limb.side < 0 else 1]
		var tool_hand: bool = limb.side > 0 and holding
		var reaching: bool = tool_hand or manipulating
		var reach := 0.3 if manipulating else (0.59 if actor.tool_aiming else 0.38)
		var arm_goal := reach if reaching else -leg_swing * stride * (0.29 if standing else 0.21)
		var arm_roll: float = limb.side * (0.09 if reaching else 0.12)
		var elbow_goal := (1.10 if actor.tool_aiming else 0.83) if tool_hand else (0.64 if manipulating else 0.10)
		if resting and not reaching:
			if stepping:
				arm_goal = -.34 * leg_swing
				arm_roll += .08 * absf(lateral) * float(limb.side) * _steps.weight
			elbow_goal = 0.22 + .13*maxf(0.,-leg_swing)*stride + free_arm_lift * 0.65
			arm_goal += free_arm_lift
			arm_roll += float(limb.side) * free_arm_lift * (0.42 + 0.21 * absf(side_jump))
			arm_goal += free_arm_lift * (0.18 * forward_jump + (0.22 if holding else 0.0))
		if tool_hand and not prone:
			var angles := actor.equipment.presentation.hammer_angles(true)
			arm_goal += angles.x + clear_tool
			elbow_goal += angles.y
		if crouched and not reaching:
			arm_goal += 0.48
			elbow_goal += 0.72
		var forearm_pitch := 1.54 + crawl_pull * 0.10
		if prone:
			arm_goal = 0.72 + crawl_pull * (0.19 if holding else 0.15)
			arm_roll = limb.side * (0.14 + crawl_pull * 0.04)
			if tool_hand:
				arm_goal = lerpf(0.57 + crawl_pull * 0.065, 2.90, prone_aim)
				forearm_pitch = lerpf(1.94 + crawl_pull * 0.065, 1.62 + gaze * 0.25, prone_aim)
				arm_roll = lerpf(0.08, -0.03, prone_aim)
			elbow_goal = maxf(0.12, forearm_pitch - rotation.x - core.rotation.x - arm_goal)
		elif climbing and not tool_hand:
			var index := 0 if limb.side < 0 else 1
			arm_goal = climb_pose[2][index]
			elbow_goal = climb_pose[2][index + 2]
			var plant := ledge_brace * smoothstep(0.50, 1.20, arm_goal)
			if plant > 0.0:
				var brace := short_ledge_arm_pose(shoulder, forearm, limb.side)
				arm_goal = lerpf(arm_goal, brace.x, plant)
				elbow_goal = lerpf(elbow_goal, brace.y, plant)
				arm_roll *= 1.0 - plant
		if limb.side > 0 and not reaching and not prone and not crouched and thigh_occupied:
			# Lift the larger relaxed fingers clear of the receiver as the
			# thigh passes under the hand. Raised climbing arms retain their plant.
			var clearance := 1.0 if climbing else smoothstep(0.0, 0.4, stride)
			elbow_goal += 0.20 * clearance * (1.0 - smoothstep(0.25, 0.8, arm_goal))
		if low_pose and not reaching:
			var kneel := posture_path.knees-posture_path.prone
			arm_goal = lerpf(arm_goal,1.38,kneel)
			elbow_goal = lerpf(elbow_goal,.67,kneel)
		# Track the short contact frame without filtering the elbow's downstroke away.
		var arm_blend := 1.0 if tool_hand and actor.equipment.presentation.strike_time > 0.0 and not prone else blend
		shoulder.rotation.x = lerpf(shoulder.rotation.x, arm_goal, arm_blend)
		if prone and tool_hand:
			# Key the swing clearance to the actual shoulder, so the elbow
			# cannot dip as the aim request gets ahead of the animation.
			var swing := smoothstep(0.72, 1.34, shoulder.rotation.x) \
				* (1.0 - smoothstep(1.65, 2.68, shoulder.rotation.x))
			arm_roll += swing * 0.86
			elbow_goal = maxf(0.12, forearm_pitch + swing * 0.65 - rotation.x - core.rotation.x - shoulder.rotation.x)
			shoulder.rotation.z = lerpf(shoulder.rotation.z, arm_roll, 1.0 - exp(-38.0 * delta))
			forearm.rotation.x = lerpf(forearm.rotation.x, elbow_goal, 1.0 - exp(-30.0 * delta))
		else:
			shoulder.rotation.z = lerpf(shoulder.rotation.z, arm_roll, blend)
			forearm.rotation.x = lerpf(forearm.rotation.x, elbow_goal, arm_blend)
		if low_pose and posture_path.knees>.0 and not reaching:
			# At the low point the open wrist settles on the deck. Alternate
			# a short unloaded return on the opposite arm during crawl.
			var y := .046+.069*maxf(0.,-wave)*low_stride
			var length: float = hand.get_parent().position.length()
			var hinge: Basis = forearm.get_parent().global_basis
			var axis := Vector2(hinge.y.y,hinge.z.y)
			var drop := actor.to_local(forearm.global_position).y-y
			var bend := acos(clampf(drop/maxf(.001,length*axis.length()),-1.,1.)) + axis.angle()
			forearm.rotation.x = lerpf(forearm.rotation.x,maxf(.1,bend),posture_path.knees)
		var wrist_goal := standing_wrist(limb.side) if resting else resting_wrist(limb.side)
		if prone:
			wrist_goal = Basis(Vector3.RIGHT, -0.08) * Basis(Vector3.UP, PI)
			if tool_hand:
				var grip_basis := prone_tool_basis(prone_aim)
				wrist_goal = (hand.get_parent() as Node3D).global_basis.inverse() * grip_basis * EquipmentGrip.HAND_IN_TOOL_FRAME
		else:
			if climbing and not tool_hand:
				wrist_goal = wrist_goal.slerp(Basis(Vector3.RIGHT, -0.32), smoothstep(0.45, 1.0, arm_goal))
			if reaching:
				wrist_goal = Basis(Vector3.RIGHT, actor.equipment.presentation.hammer_angles(true).z) * occupied_wrist() if tool_hand else Basis.IDENTITY
		hand.quaternion = hand.quaternion.slerp(wrist_goal.get_rotation_quaternion(), arm_blend)
		if low_pose and not reaching and posture_path.knees>0.:
			var palm := actor.global_basis*Basis(Vector3.LEFT, Vector3.BACK, Vector3.UP)
			hand.global_basis = hand.global_basis.orthonormalized().slerp(palm,smoothstep(.2,.82,posture_path.knees))
		var item := actor.equipment.held_item()
		EquipmentGrip.pose_hand(hand, item.definition.grip if tool_hand and item != null else null)
		if low_pose and not reaching:
			rest_thumb(hand,posture_path.knees)

	if stepping:
		_steps.place(self, core, limbs)

func prone_tool_basis(aim_blend: float) -> Basis:
	var carry_basis := actor.global_basis * Basis(Vector3.RIGHT, 0.06)
	if aim_blend <= 0.0:
		return carry_basis
	var camera := actor.camera
	var eye := camera.global_position
	var forward := -camera.global_basis.z
	var target := eye + forward * FasteningTool.RANGE
	var hit := actor.target_hit()
	var grip_origin := right_grip().global_position
	if not hit.is_empty() and (Vector3(hit.position) - grip_origin).dot(forward) > 0.40:
		target = hit.position
	# Converge the barrel toward the eye target from the offset hand. The
	# displayed reticle still follows the actual barrel during animation.
	var from := grip_origin + camera.global_basis * (FasteningTool.MUZZLE - FasteningTool.HANDLE_CENTER)
	var direction := from.direction_to(target)
	if direction.dot(forward) < 0.25:
		direction = forward
	var aim_basis := Basis.looking_at(direction, actor.global_basis.x.cross(direction))
	return carry_basis.slerp(aim_basis, aim_blend)

func resting_idle(movement: float,holding: bool,manipulating: bool) -> bool:
	return actor.is_on_floor() and movement<.02 and not actor.physical_grip.active and not holding and not manipulating

func short_ledge_arm_pose(shoulder: Node3D, forearm: Node3D, side: float) -> Vector2:
	# Fit the shoulder/elbow hinges in their shared pitch plane. The pose track
	# controls hand timing and body motion. Contact is cosmetic.
	var edge := actor.locomotion.climb_edge + actor.global_basis.x * side * 0.20
	edge.y += 0.025
	var offset: Vector3 = (shoulder.get_parent() as Node3D).to_local(edge)
	var reach := Vector2(-offset.y, -offset.z)
	var upper: float = (forearm.get_parent() as Node3D).position.length()
	var lower: float = (forearm.get_node("WristConnection") as Node3D).position.length() + 0.075
	var distance := clampf(reach.length(), absf(upper - lower) + 0.05, upper + lower - 0.005)
	var elbow := acos(clampf((distance * distance - upper * upper - lower * lower) / (2.0 * upper * lower), -1, 1))
	var pitch := reach.angle() - atan2(lower * sin(elbow), upper + lower * cos(elbow))
	return Vector2(clampf(pitch, -0.2, 1.85), minf(elbow, 1.8))

func update_display_item(item: InteractableObject) -> void:
	if displayed_item != item:
		clear_display_item()
		displayed_item = item
		if is_instance_valid(item):
			var socket := actor.equipment.transfer_socket(self)
			for child in WorkshopEquipmentVisual.model_meshes(item):
				var source := child as MeshInstance3D
				original_layers[source] = source.layers
				source.layers = FIRST_PERSON_ITEM
				var display := MeshInstance3D.new()
				display.set_meta(&"transient_held_display", true)
				display.mesh = source.mesh
				display.material_override = source.material_override
				socket.add_child(display)
				display_meshes[source] = display
	if not is_instance_valid(item):
		return
	var active_socket := actor.equipment.transfer_socket(self)
	var handle := WorkshopEquipmentVisual.grip_center(item)
	for source: MeshInstance3D in display_meshes:
		if not is_instance_valid(source):
			continue
		var display: MeshInstance3D = display_meshes[source]
		if display.get_parent()!=active_socket: display.reparent(active_socket,false)
		var alignment := WorkshopEquipmentVisual.grip_basis(item)
		var model_pose := item.global_transform.affine_inverse() * source.global_transform
		model_pose.origin -= handle
		display.transform = Transform3D(alignment, Vector3.ZERO) * model_pose
		display.visible = source.is_visible_in_tree()
		display.material_override = source.material_override

func clear_display_item() -> void:
	for source: MeshInstance3D in original_layers:
		if is_instance_valid(source):
			source.layers = original_layers[source]
	for display: MeshInstance3D in display_meshes.values():
		display.hide()
		display.queue_free()
	original_layers.clear()
	display_meshes.clear()
	displayed_item = null

## Solve the two existing rigid arm links. Lengths come from the installed
## modules; a replacement forearm does not need new animation data.
func pose_grip_arm(limb: Dictionary, palm: Vector3) -> void:
	var upper: Node3D = limb.shoulder
	var lower: Node3D = limb.forearm
	var hand: Node3D = limb.hand
	var grip: Marker3D = hand.get_node("PrimaryGrip")
	var origin := upper.global_position
	var toward := origin.direction_to(palm)
	if toward.is_zero_approx():
		return
	var normal := actor.physical_grip.surface_normal()
	var edge := actor.physical_grip.rail_fingers()
	var fingers := toward.slide(normal) if edge.is_zero_approx() else edge.normalized()
	if fingers.length_squared()<.02: fingers = Vector3.UP.slide(normal)
	if fingers.length_squared()<.02: fingers = (-actor.global_basis.z).slide(normal)
	var wrist_y := -fingers.normalized()
	var hand_basis := Basis(wrist_y.cross(normal).normalized(),wrist_y,normal)
	var wrist := palm - hand_basis * grip.position
	if not edge.is_zero_approx() and actor.physical_grip.hand_planted(limb.side):
		# The equipment socket lies inside a handle. A rail instead contacts
		# the palm pad, with knuckles hooking over the struck face's edge.
		wrist -= normal * .008
		if edge.length() <= .061:
			hook_fingers(hand, edge.length())
	var axis := origin.direction_to(wrist)
	var first := upper.global_position.distance_to(lower.global_position)
	var second := lower.global_position.distance_to(hand.global_position)
	var distance := clampf(origin.distance_to(wrist), absf(first-second) + 0.001, first + second - 0.001)
	var along := (first*first + distance*distance - second*second) / (2.0 * distance)
	var outward := (actor.physical_grip.shoulder_axis() * float(limb.side) * 0.65 + Vector3.DOWN).slide(axis).normalized()
	var elbow := origin + axis * along + outward * sqrt(maxf(0, first*first - along*along))
	aim_link(upper, lower, elbow)
	aim_link(lower, hand, origin + axis * distance)
	hand.global_basis = hand_basis

func hook_fingers(hand: Node3D, edge: float) -> void:
	for name_prefix in ["Index", "Middle", "Ring", "Little"]:
		var finger := hand.get_node(name_prefix + "Finger") as MeshInstance3D
		var middle := hand.get_node(name_prefix + "Middle") as MeshInstance3D
		var pad := hand.get_node(name_prefix + "Tip") as MeshInstance3D
		var x := finger.position.x
		var knuckle := Vector3(x, -.091 - clampf(edge,.02,.061) - .01, -.021)
		var bend := knuckle + Vector3.FORWARD * .027
		middle.show()
		EquipmentGrip.between(finger, Vector3(x,-.087,-.01), knuckle)
		EquipmentGrip.between(middle, knuckle, bend)
		EquipmentGrip.between(pad, bend, bend + Vector3.FORWARD * .017)

func aim_link(link: Node3D, child: Node3D, destination: Vector3) -> void:
	var from := link.global_position.direction_to(child.global_position)
	var to := link.global_position.direction_to(destination)
	if not from.is_zero_approx() and not to.is_zero_approx():
		link.global_basis = Basis(Quaternion(from, to)) * link.global_basis

func resolve_arms(holding: bool,gripping: bool,delta: float) -> void:
	owners.begin()
	var upright := actor.locomotion.posture==OtisLocomotion.Posture.STANDING
	var carrying := actor.placement.is_active()
	var climbing := actor.locomotion.climbing
	var resting := actor.velocity.length()<.06
	for limb in limbs:
		var joint: Node3D = limb.hand
		owners.request(joint,&"idle" if resting else &"swing")
		if actor.locomotion.posture==OtisLocomotion.Posture.PRONE:
			owners.request(joint,&"crawl",joint.global_position)
		if carrying: owners.request(joint,&"reach",joint.global_position)
		if limb.side>0 and holding: owners.request(joint,&"equipment",joint.global_position)
		if gripping: owners.request(joint,&"grip",actor.physical_grip.hand_point(limb.side))
		if climbing: owners.request(joint,&"climb",joint.global_position)
	var available := not (gripping or carrying or climbing or actor.vehicle_seated)
	var draw: Dictionary = {}
	if available:
		draw = actor.equipment.transfer_pose(self)
	var free := available and upright and not holding and not actor.tool_aiming
	if draw.is_empty() or draw.index!=passive.index:
		_leaving_rest = passive.weight if free else 0.
	passive.update(actor,limbs[passive.index],free and draw.is_empty(),delta)
	if draw.is_empty():
		if free and passive.weight>0. and owners.request(limbs[passive.index].hand,&"contact",passive.target):
			reach_arm(limbs[passive.index],passive.wrist,smoothstep(0.,1.,passive.weight))
			rest_thumb(limbs[passive.index].hand,passive.weight)
		return
	var twist := clampf(draw.get("twist",0.),-.38,.38)*float(draw.weight)
	if not is_zero_approx(twist):
		# Rotate the upper body around the waist. Both hip datums and the
		# thigh holster stay on the lower side of that joint.
		_pre_grip_bases[core] = core.basis
		core.rotation.y += twist
		var counter: Basis = core.basis.inverse()*_pre_grip_bases[core]
		for limb in limbs:
			var hip: Node3D = limb.thigh.get_parent()
			_waist_mounts[hip] = hip.transform
			hip.transform = Transform3D(counter,Vector3.ZERO)*hip.transform
		draw = actor.equipment.transfer_pose(self)
	for request: Dictionary in [draw,draw.get("second",{})]:
		if request.is_empty(): continue
		var limb := limbs[request.index]
		var alignment: Node3D = limb.hand.get_node("ToolAlignment")
		var target: Transform3D = request.target * alignment.transform.affine_inverse()
		if owners.request(limb.hand,&"draw",request.target.origin):
			var blend: float = request.weight
			if request.index==passive.index and _leaving_rest>0.:
				target = passive.wrist.interpolate_with(target,blend)
				blend = lerpf(_leaving_rest,1.,blend)
				if request.weight>=.99: _leaving_rest = 0.
			reach_arm(limb,target,blend)
			if request.has("grip"): EquipmentGrip.pose_hand(limb.hand,request.grip)

func reach_arm(limb: Dictionary,wrist: Transform3D,weight: float) -> void:
	var upper: Node3D = limb.shoulder
	var lower: Node3D = limb.forearm
	var hand: Node3D = limb.hand
	var origin := upper.global_position
	var axis := origin.direction_to(wrist.origin)
	if axis.is_zero_approx() or weight<=0.: return
	var first := origin.distance_to(lower.global_position)
	var second := lower.global_position.distance_to(hand.global_position)
	var distance := clampf(origin.distance_to(wrist.origin),absf(first-second)+.001,first+second-.0001)
	var along := (first*first+distance*distance-second*second)/(2.*distance)
	var bend := actor.global_basis * Vector3(limb.side*.8,-.64,.68)
	var pole := bend.slide(axis)
	if pole.length_squared()<.001: pole = actor.global_basis.z.slide(axis)
	var elbow := origin + axis*along + pole.normalized()*sqrt(maxf(0,first*first-along*along))
	for node: Node3D in [upper,lower,hand]: _pre_grip_bases[node] = node.basis
	aim_link(upper,lower,elbow)
	aim_link(lower,hand,origin+axis*distance)
	hand.global_basis = wrist.basis.orthonormalized()
	if weight<1.:
		for node: Node3D in [upper,lower,hand]:
			var base: Basis = _pre_grip_bases[node]
			node.basis = base.orthonormalized().slerp(node.basis.orthonormalized(),weight).orthonormalized()

func rest_thumb(hand: Node3D,amount: float) -> void:
	# Open the thumb beside the fingers instead of putting the entire
	# weight of the visual contact on the folded thumb tip.
	var tip: Node3D = hand.get_node("ThumbTip")
	tip.position.z += amount*.013
	tip.rotation.x -= amount*.32
