class_name BridgeCrane
extends Node3D
## OC-01's original powered axes pay out a tension-only suspension in world space.

signal endstop_contact(axis: StringName, signed_speed: float)
signal rig_disconnected(reason: String)

const NOMINAL_CAPACITY_KG := 50000

@export var rail_height := 9.52
@export var bridge_speed := 1.65
@export var bridge_acceleration := 0.90
@export var bridge_braking := 1.35
@export var trolley_speed := 1.30
@export var trolley_acceleration := 0.95
@export var trolley_braking := 1.50
@export var hoist_speed := 0.85
@export var hoist_acceleration := 1.25
@export var minimum_suspension_length := 0.78
@export var minimum_hook_height := 0.44
@export var maximum_hook_slack := 0.50
@export_range(1.0, 40.0, 0.5) var normal_angle_degrees := 15.0
@export_range(1.0, 45.0, 0.5) var soft_angle_degrees := 25.0
@export_range(1.0, 50.0, 0.5) var maximum_angle_degrees := 30.0
@export var precision_multiplier := 0.25
@export var hoist_step := 0.10
@export var precision_hoist_step := 0.01
@export var bridge_impact_speed := 1.25
@export var trolley_impact_speed := 0.98

var audio := CraneAudio.new()
var geometry: CraneGeometry
var maintenance: CraneMaintenance
var bridge: CraneTravelAxis
var trolley: CraneTravelAxis
var suspension: CraneSuspension
var hook: CraneHook
var load_obstruction := CraneLoadObstruction.new()
var rigging: CraneRigging
var fastening_system: FasteningSystem
var mass_properties := LiftMassProperties.new()

var _trolley_demand := 0.0
var _bridge_demand := 0.0
var _precise := false
var _hoist_precise := false
var _obstruction_time := 0.0
var _second_target: WeakRef
var _second_point := Vector3.ZERO
var _rig_target: WeakRef
var _rig_point := Vector3.ZERO
var _rig_refresh_time := 0.0
var _rig_revision := -1

func configure(hall: Node3D) -> void:
	geometry = CraneGeometry.new()
	geometry.name = "CraneGeometry"
	add_child(geometry)
	geometry.build(hall.get("width"), hall.get("depth"), rail_height)
	bridge = CraneTravelAxis.new(geometry.bridge_min, geometry.bridge_max, 8.0)
	trolley = CraneTravelAxis.new(geometry.trolley_min, geometry.trolley_max, -1.5)
	var outlet := geometry.suspension_origin_y
	suspension = CraneSuspension.new(outlet, minimum_suspension_length, outlet - minimum_hook_height, 5.75)
	hook = CraneHook.new()
	hook.name = "PhysicalHook"
	hook.top_level = true
	hook.position = to_global(Vector3(trolley.position, suspension.height, bridge.position))
	add_child(hook)
	rigging = CraneRigging.new()
	rigging.name = "Rigging"
	add_child(rigging)
	_present()

	maintenance = CraneMaintenance.new()
	maintenance.name = "Maintenance"
	add_child(maintenance)
	maintenance.configure(geometry.component_anchors)
	audio.configure(geometry.component_anchors)
	maintenance.install_service_access(hall)


func set_controls(trolley_axis: float, bridge_axis: float, precise: bool) -> void:
	_trolley_demand = clampf(trolley_axis, -1.0, 1.0)
	_bridge_demand = clampf(bridge_axis, -1.0, 1.0)
	_precise = precise


func adjust_hook_steps(steps: float, precise: bool) -> void:
	if is_zero_approx(steps) or not maintenance.motion_allowed(&"hoist", steps):
		return
	_hoist_precise = precise
	var increment := precision_hoist_step if precise else hoist_step
	suspension.request_height(suspension.target + steps * increment)


func clear_controls() -> void:
	set_controls(0.0, 0.0, false)
	suspension.stop(hoist_acceleration)


func hook_attachment() -> Transform3D:
	return hook.global_transform * Transform3D(Basis.IDENTITY, CraneHook.HOOK_EYE)


func hook_collision_body() -> RigidBody3D:
	return hook


func rigged_body() -> RigidBody3D:
	return rigging.load_body if rigging.is_attached() else null


func structural_lift_issue(body: PhysicsBody3D) -> String:
	if not is_instance_valid(body) or not is_instance_valid(fastening_system):
		return ""
	var support := fastening_system.structural_anchor(body)
	if support == null:
		return ""
	var label := String(support.name).capitalize()
	if support is InteractableObject and support.definition != null:
		label = support.definition.display_name
	return "Structurally anchored to %s. Remove the connecting fasteners before lifting." % label

# Rate the line for all suspended islands once. The body receiving the
# impulse keeps its own mass, inertia and local center at the selected point.
func suspended_mass(info: LiftMassProperties.Result) -> float:
	var total := info.mass_kg
	if not is_instance_valid(fastening_system): return total
	if not info.members.any(func(p): return p.has_meta(&"oem_rig") or p.has_meta(&"oem_cartridge")):
		return total
	var counted := {info.root:true}
	for part in fastening_system.articulated_members(info.root):
		var island := fastening_system.physics_root(part)
		if counted.has(island): continue
		if not island is RigidBody3D or island.freeze or island.has_meta(&"no_crane_lift"):
			return INF
		total += island.mass
		counted[island] = true
	return total

func rig_candidate(body: RigidBody3D, world_point: Vector3) -> String:
	if not is_instance_valid(body) or body == hook or not world_point.is_finite():
		return "Choose a physical load and attachment point."
	var anchor_issue := structural_lift_issue(body)
	if not anchor_issue.is_empty():
		return anchor_issue
	var properties := mass_properties.resolve(body)
	if not properties.is_liftable():
		var root_body := properties.root as InteractableObject
		if root_body and (root_body.state == InteractableObject.State.MOVING or (root_body.state == InteractableObject.State.CARRIED and is_instance_valid(root_body.support_carrier))):
			return "Assembly under manipulation. Release the workpiece before rigging."
		if root_body and root_body.freeze:
			return "Invalid load state: the physical root is frozen."
		if properties.solver_member_count != properties.members.size():
			return "Invalid load state: assembly and physical member counts differ."
		return "Load is fixed, unavailable or has no verified physical mass."
	if suspended_mass(properties) > NOMINAL_CAPACITY_KG:
		return "Load exceeds OC-01 rated capacity."
	return ""


static func eye_marker(body: RigidBody3D) -> Marker3D:
	return body.get_node_or_null("LiftingEyePoint") as Marker3D if is_instance_valid(body) else null

static func leg_capacity(body: RigidBody3D) -> float:
	if body is VehicleModule and eye_marker(body):
		return clampf(body.rated_capacity_kg * 9.80665, 0.0, CraneRigging.FULL_LEG_N)
	return CraneRigging.FULL_LEG_N

func lift_diagnostic(target: PhysicsBody3D) -> String:
	if not is_instance_valid(target):
		return "No physical load selected."
	var anchor := structural_lift_issue(target)
	if not anchor.is_empty():
		return anchor
	var body := target as RigidBody3D
	if body == null:
		return "Fixed Facility surface."
	var issue := rig_candidate(body, body.global_position)
	if not issue.is_empty():
		return issue
	var info := mass_properties.resolve(body)
	if info.root != rigged_body():
		return "Ready to rig (sleeping)." if info.root.sleeping else "Ready to rig."
	var snag := load_obstruction.message()
	if not snag.is_empty():
		return snag
	return "Connected · %.2f kN resultant" % (rigging.tension_newtons / 1000.0)

func attach_load(body: RigidBody3D, world_point: Vector3, other: RigidBody3D = null,
		other_world := Vector3.ZERO, extra_slack := 0.0) -> String:
	var issue := rig_candidate(body, world_point)
	if not issue.is_empty():
		return issue
	var info := mass_properties.resolve(body)
	if eye_marker(body):
		world_point = eye_marker(body).global_position
	var limit := leg_capacity(body)
	var paid := 0.0
	if other != null:
		issue = rig_candidate(other, other_world)
		if not issue.is_empty():
			return issue
		if mass_properties.resolve(other).root != info.root:
			return "Select two points on the same connected assembly."
		if eye_marker(other):
			other_world = eye_marker(other).global_position
		if not is_finite(extra_slack) or extra_slack < 0.0 or extra_slack > 1.0:
			return "Second-leg adjustment must be within 0–1 m."
		var distance := hook_attachment().origin.distance_to(other_world)
		if distance > rigging.connect_distance_m or other_world.y > hook_attachment().origin.y + 0.06 or other_world.distance_to(world_point) < CraneRigging.MIN_SPREAD:
			return "Separate both points and position the hook within reach above them."
		paid = clampf(distance + rigging.initial_slack_m, rigging.minimum_length_m, rigging.connect_distance_m) + extra_slack
		if paid > rigging.connect_distance_m:
			return "Second-leg length exceeds the 5 m reach."
		limit += leg_capacity(other)
	var kilograms := suspended_mass(info)
	if kilograms * 9.80665 > limit + 0.001:
		return "Load exceeds the selected lifting eye capacity."
	issue = rigging.attach(hook, hook_attachment().origin, info.root, world_point, kilograms, info.local_center)
	if issue.is_empty():
		rigging.first_limit_n = leg_capacity(body)
		if other != null:
			issue = rigging.add_leg(other_world, paid, leg_capacity(other))
			if not issue.is_empty():
				rigging.detach()
				return issue
			_second_target = weakref(other)
			_second_point = other.to_local(other_world)
		else:
			_second_target = null
		_rig_target = weakref(body)
		_rig_point = body.to_local(world_point)
		_rig_refresh_time = 0.0
	return issue


func detach_load() -> String:
	if not rigging.is_attached():
		return "No strap is connected."
	rigging.detach()
	load_obstruction.reset()
	_rig_target = null
	_second_target = null
	return ""


func outlet_position() -> Vector3:
	return _outlet_at(trolley.position, bridge.position)


func swing_angle() -> float:
	return _swing_angle_at(outlet_position())


func bridle_readout() -> String:
	if rigging.second_length_m <= 0:
		return ""
	return "A %.2f m  %s   B %.2f m  %s" % [
		rigging.length_m, _leg_state(rigging.first_tension_n, rigging.slack_m),
		rigging.second_length_m, _leg_state(rigging.second_tension_n, rigging.second_slack_m)]

func _leg_state(newtons: float, slack: float) -> String:
	return "%.2f kN" % (newtons / 1000.0) if newtons > 1.0 else "slack %.2f m" % slack

func status_text() -> String:
	var text := "OC-01 / CONNECTED\nBRIDGE  %s    TROLLEY  %s\nHOOK TARGET  %.2f m    %s" % [
		_axis_status(bridge.velocity, "REAR", "ENTRY"),
		_axis_status(trolley.velocity, "+X", "−X"),
		suspension.target,
		"PRECISION" if _precise else "NORMAL",
	]
	if _obstruction_time > 0.0:
		text += "\nHOOK PATH OBSTRUCTED"
	if swing_angle() >= deg_to_rad(normal_angle_degrees):
		text += "\nSWING  %.0f°" % rad_to_deg(swing_angle())
	if rigging.second_length_m > 0:
		text += "\n" + bridle_readout()
	elif rigging.is_attached():
		text += "\nSTRAP  %s" % ("TAUT" if rigging.slack_m < 0.03 else "SLACK")
	var obstruction := load_obstruction.message()
	if rigging.is_attached() and not obstruction.is_empty():
		text += "\n" + obstruction
	var warning := maintenance.status_text()
	return text if warning.is_empty() else text + "\n" + warning


func _physics_process(delta: float) -> void:
	if suspension == null:
		return
	_obstruction_time = maxf(0.0, _obstruction_time - delta)
	if not hook.global_position.is_finite() or not hook.linear_velocity.is_finite():
		_recover_invalid_hook()
		return
	_refresh_rig(delta)
	var multiplier := precision_multiplier if _precise else 1.0
	var previous_velocity := Vector3(trolley.velocity, 0.0, bridge.velocity)
	_advance_horizontal(bridge, &"bridge", _bridge_demand, bridge_speed * multiplier,
		bridge_acceleration, bridge_braking, bridge_impact_speed, delta, _bridge_clear)
	_advance_horizontal(trolley, &"trolley", _trolley_demand, trolley_speed * multiplier,
		trolley_acceleration, trolley_braking, trolley_impact_speed, delta, _trolley_clear)
	hook.react_swivel(global_basis * (Vector3(trolley.velocity, 0.0, bridge.velocity) - previous_velocity), delta)

	var anchor := outlet_position()
	var distance := anchor.distance_to(hook.global_position)
	_step_motor(delta, distance)
	var cable_axis := (anchor - hook.global_position).normalized()
	if rigging.is_attached():
		var support_axis := cable_axis if distance >= suspension.length() - 0.02 else Vector3.ZERO
		rigging.step(delta, support_axis, hook.cable_inward_speed(suspension.length(), distance, delta))
	hook.enforce_cable(anchor, suspension.length(), delta, hook.mass + rigging.load_mass_kg)
	if hook.get_contact_count() > 0 and (absf(_bridge_demand) + absf(_trolley_demand) > 0.0
			or absf(suspension.target - suspension.height) > 0.01):
		_obstruction_time = 0.8
	_limit_outward_swing(anchor, delta)
	geometry.festoon.accelerate(delta, Vector2(trolley.velocity - previous_velocity.x, bridge.velocity - previous_velocity.z) / delta)
	_present()
	audio.tick(self, delta)


func _step_motor(delta: float, distance: float) -> void:
	if load_obstruction.stop_raising(self, delta):
		suspension.velocity = 0.0
		suspension.request_height(suspension.height)
		return
	var direction := signf(suspension.target - suspension.height)
	var can_raise := maintenance.motion_allowed(&"hoist", 1.0)
	var can_lower := maintenance.motion_allowed(&"hoist", -1.0)
	if (direction > 0.0 and not can_raise) or (direction < 0.0 and not can_lower):
		suspension.stop(hoist_acceleration)
	var vertical_speed := hoist_speed * (precision_multiplier if _hoist_precise else 1.0)
	var previous := suspension.height
	suspension.advance(delta, vertical_speed, hoist_acceleration, can_raise, can_lower)
	# A snag can stall the motor, and a supported hook must not feed unlimited slack.
	var pulling_against_obstruction := suspension.height > previous and distance - suspension.length() > 0.10
	var paying_excess_slack := suspension.height < previous and suspension.length() - distance > maximum_hook_slack
	if pulling_against_obstruction or paying_excess_slack:
		suspension.height = previous
		suspension.velocity = 0.0
		suspension.request_height(previous)
		_obstruction_time = 0.8


func _advance_horizontal(axis: CraneTravelAxis, id: StringName, demand: float, max_speed: float,
		acceleration: float, braking: float, impact_speed: float, delta: float, can_move: Callable) -> void:
	var command := demand if maintenance.motion_allowed(id, demand) else 0.0
	var direction := Vector3.RIGHT if id == &"trolley" else Vector3.BACK
	var anchor := outlet_position()
	if not is_zero_approx(command):
		var angle := _swing_angle_at(anchor)
		var ahead := _swing_angle_at(anchor + global_basis * direction * signf(command) * 0.02)
		if ahead > angle and angle > deg_to_rad(soft_angle_degrees):
			command *= 1.0 - smoothstep(deg_to_rad(soft_angle_degrees), deg_to_rad(maximum_angle_degrees), angle)
			_obstruction_time = 0.8
	var impact := axis.advance(delta, command, max_speed, acceleration, braking, can_move)
	if not is_zero_approx(impact):
		endstop_contact.emit(id, impact)
	if absf(impact) >= impact_speed:
		maintenance.register_impact(id, 1 if impact > 0.0 else -1, absf(impact))


func _outlet_at(x: float, z: float) -> Vector3:
	return to_global(Vector3(x, suspension.outlet_height, z))


func _bridge_clear(next: float) -> bool:
	return _outward_step_clear(_outlet_at(trolley.position, next))


func _trolley_clear(next: float) -> bool:
	return _outward_step_clear(_outlet_at(next, bridge.position))


func _outward_step_clear(next: Vector3) -> bool:
	var angle := _swing_angle_at(next)
	var moving_inward := angle < swing_angle()
	if (angle <= deg_to_rad(maximum_angle_degrees) or moving_inward) and _chain_path_clear(next, moving_inward):
		return true
	_obstruction_time = 0.8
	return false


func _chain_path_clear(next: Vector3, moving_inward: bool) -> bool:
	# The chain has no collision bodies and cannot wrap around structural steel.
	var eye := hook.to_global(Vector3.UP * 0.23)
	# The chain originates in this trolley's housing. Ignore the owning
	# crane while retaining checks against the surrounding structure.
	var excluded: Array[RID] = [hook.get_rid()]
	excluded.append_array(geometry.moving_supports)
	var query := PhysicsRayQueryParameters3D.create(next, eye, 1, excluded)
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	if moving_inward:
		query.from = outlet_position()
		var current := space.intersect_ray(query)
		return not current.is_empty() and current.rid == hit.rid
	return false


func _swing_angle_at(anchor: Vector3) -> float:
	var drop := anchor - hook.global_position
	return atan2(Vector2(drop.x, drop.z).length(), maxf(drop.y, 0.001))


func _limit_outward_swing(anchor: Vector3, delta: float) -> void:
	var angle := _swing_angle_at(anchor)
	var soft := deg_to_rad(soft_angle_degrees)
	if angle <= soft or hook.slack_m > 0.04:
		return
	var arm := hook.global_position - anchor
	var tangent := (Vector3.UP - arm.normalized() * arm.normalized().y).normalized()
	var outward := hook.linear_velocity.dot(tangent)
	var strength := smoothstep(soft, deg_to_rad(maximum_angle_degrees), angle)
	# Ease outward velocity and use a bounded restorative impulse. Inward motion stays free.
	var deceleration := strength * (maxf(outward, 0.0) * 8.0 + 3.0)
	hook.apply_central_impulse(-tangent * hook.mass * minf(deceleration, 9.0) * delta)


func _refresh_rig(delta: float) -> void:
	if not rigging.is_attached():
		return
	_rig_refresh_time -= delta
	var revision := fastening_system.topology_revision if is_instance_valid(fastening_system) else -1
	if _rig_refresh_time > 0.0 and revision == _rig_revision:
		return
	_rig_revision = revision
	_rig_refresh_time = 0.15
	var member := _rig_target.get_ref() as RigidBody3D if _rig_target != null else null
	if member == null:
		_release_changed_load("Rigging released. The selected component is gone.")
		return
	var info := mass_properties.resolve(member)
	var kilograms := suspended_mass(info)
	if kilograms > NOMINAL_CAPACITY_KG and is_finite(kilograms):
		_release_changed_load("Rigging released. The assembly exceeds OC-01 rated capacity.")
		return
	if not info.is_liftable() or not is_finite(kilograms):
		var issue := structural_lift_issue(member)
		_release_changed_load("Rigging released. " + (issue if not issue.is_empty() else "The assembly is now fixed or ineligible."))
		return
	if rigging.second_length_m > 0:
		var other := _second_target.get_ref() as RigidBody3D if _second_target != null else null
		if other == null or mass_properties.resolve(other).root != info.root or info.root != rigging.load_body:
			_release_changed_load("Bridle released. The selected points no longer share their suspended assembly.")
			return
	var rating := rigging.first_limit_n + (rigging.second_limit_n if rigging.second_length_m > 0 else 0.0)
	if kilograms * 9.80665 > rating + 0.001:
		_release_changed_load("Rigging released. The assembly exceeds the selected lifting capacity.")
		return
	# If a rated leg remains fully loaded while stretching well past its paid
	# length, open the arrangement before the load can hang from an invisible line.
	if _leg_overstretched(rigging.load_point(), rigging.length_m, rigging.first_tension_n, rigging.first_limit_n) \
			or (rigging.second_length_m > 0 and _leg_overstretched(rigging.load_body.to_global(rigging.second_local),
				rigging.second_length_m, rigging.second_tension_n, rigging.second_limit_n)):
		_release_changed_load("Rigging released. Sling tension exceeded the available lifting capacity.")
		return
	if info.root != rigging.load_body:
		if not rigging.rebind_load(info.root, member.to_global(_rig_point), kilograms, info.local_center):
			_release_changed_load("Rigging released. The selected point moved beyond the strap.")
		return
	rigging.update_load_properties(kilograms, info.local_center)


func _leg_overstretched(point: Vector3, length: float, tension: float, limit: float) -> bool:
	if rigging.second_length_m == 0 and limit >= CraneRigging.FULL_LEG_N:
		return false
	return tension >= limit * 0.995 and rigging.hook_point().distance_to(point) - length > 0.12

func _release_changed_load(reason: String) -> void:
	detach_load()
	rig_disconnected.emit(reason)


func _recover_invalid_hook() -> void:
	if rigging.is_attached():
		detach_load()
	hook.global_transform = Transform3D(global_basis, outlet_position() - Vector3.UP * suspension.length())
	hook.linear_velocity = Vector3.ZERO
	hook.angular_velocity = Vector3.ZERO
	_obstruction_time = 0.8


func _present() -> void:
	geometry.pose_suspended(bridge.position, trolley.position, hook.global_transform)


func _axis_status(speed: float, positive: String, negative: String) -> String:
	if absf(speed) < 0.025:
		return "IDLE"
	return positive if speed > 0.0 else negative
