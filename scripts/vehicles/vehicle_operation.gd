class_name VehicleOperation
extends Node
## Seat ownership, operator input and local floor navigation all use the drive's command port.
const MAX_SEAT_LINEAR_MPS := 0.55
const MAX_SEAT_ANGULAR_RADPS := 0.45
const MIN_SEAT_UP_DOT := 0.72
const ACTIONS: Array[StringName] = [&"mount_seat", &"vehicle_diagnostics", &"follow_otis", &"go_there", &"stop_vehicle", &"resume_vehicle", &"recharge_battery"]
const KEYS := {KEY_W: "forward", KEY_S: "back", KEY_A: "left", KEY_D: "right", KEY_Q: "yaw_left", KEY_E: "yaw_right", KEY_SPACE: "brake"}
var facility: Node
var actor: OtisController
var seat: VehicleModule
var controller: VehicleModule
var assignments := {}
var designating: VehicleModule
var exterior := true
var look := Vector2(0, -0.18)
var keys := {}
var last_status := ""
var _prior_eye := Transform3D.IDENTITY
var _mask := 0
var _layer := 0
var _seat_pose := Transform3D.IDENTITY
var _own_rid: Array[RID] = []

func configure(world: Node) -> void:
	facility = world
	actor = world.get_node("Otis")
	_own_rid.append(actor.get_rid())
	process_physics_priority = -5

func actions(part: InteractableObject) -> Array[StringName]:
	var result: Array[StringName] = []
	if part is VehicleModule:
		result.append(&"vehicle_diagnostics")
		match part.module_kind:
			"seat": result.push_front(&"mount_seat")
			"cluster": result.append_array([&"follow_otis", &"go_there", &"stop_vehicle", &"resume_vehicle"])
			"battery":
				if OS.is_debug_build() or String(ProjectSettings.get_setting("application/config/version","")).ends_with("-dev"):
					result.append(&"recharge_battery")
	return result

func act(part: VehicleModule, action: StringName) -> String:
	if not actions(part).has(action) or not InteractionService.new().permitted(actor, actor.camera, part, actor.interaction_distance):
		return "Vehicle control is outside reach or line of sight."
	match action:
		&"vehicle_diagnostics": return diagnostics(part)
		&"mount_seat": return mount(part)
		&"recharge_battery":
			part.charge_wh = part.capacity_wh
			return "Service recharge complete · %.0f Wh" % part.charge_wh
		&"follow_otis": return assign(part, "follow")
		&"go_there":
			designating = part
			return "Aim at hall floor and left-click to designate. Esc cancels."
		&"stop_vehicle":
			if assignments.has(part): assignments[part].paused = true
			facility.vehicle_drive.command(part, Vector2.ZERO, 0, true, "stop")
			return "Vehicle stopped."
		&"resume_vehicle":
			if not assignments.has(part): return "No saved follow or destination assignment."
			assignments[part].paused = false
			return "Vehicle assignment resumed."
	return ""

func assign(cluster: VehicleModule, mode: String, target := Vector3.ZERO) -> String:
	if cluster == null or cluster.module_kind != "cluster" or mode not in ["follow", "go"]:
		return "A control cluster is required."
	if controller == cluster: return "Direct operator control is active."
	assignments[cluster] = {"mode":mode, "target":target, "paused":false, "status":"Assigned"}
	return "Following Otis." if mode == "follow" else "Destination assigned."

func diagnostics(part: VehicleModule) -> String:
	var config: Dictionary = facility.vehicle_drive.configuration(part)
	var status := String(config.get("status", "Disconnected"))
	var cluster: VehicleModule = config.get("cluster")
	if is_instance_valid(cluster) and assignments.has(cluster):
		var entry: Dictionary = assignments[cluster]
		status += " · %s / %s" % [entry.mode, "Stopped" if entry.paused else entry.status]
	var translation: Vector2 = config.get("translation",Vector2.ZERO)
	var mode := String(config.get("mode","idle")).capitalize()
	var request := "Brake" if config.get("brake",false) else "Neutral"
	if not translation.is_zero_approx() or absf(float(config.get("yaw",0))) > 0.01:
		request = "Right %+.1f   Forward %+.1f   Yaw %+.1f" % [translation.x,translation.y,float(config.yaw)]
	return "%s  ·  %s\n%s\n%d/%d wheels grounded  ·  %.1f kg  ·  %.0f N traction\n%d pack(s)  ·  %.1f Wh  ·  %.0f / %.0f W%s" % [
		mode,status,request,int(config.get("grounded",0)),config.get("wheels",[]).size(),float(config.get("mass_kg",0)),
		float(config.get("traction_n",0)),config.get("batteries",[]).size(),float(config.get("charge_wh",0)),float(config.get("power_w",0)),
		float(config.get("available_w",0)),"  ·  POWER LIMITED" if config.get("power_limited",false) else ""]

func mount(part: VehicleModule, restoring := false) -> String:
	if part == null or part.module_kind != "seat" or actor.vehicle_seated:
		return "An unoccupied installed operator seat is required."
	if not restoring and not InteractionService.new().permitted(actor, actor.camera, part, actor.interaction_distance):
		return "Seat is outside reach or line of sight."
	var config: Dictionary = facility.vehicle_drive.configuration(part)
	var cluster := config.get("cluster") as VehicleModule
	var body := config.get("root") as RigidBody3D
	if cluster == null or body == null or not config.get("seats", []).has(part):
		return "Bolt the seat to an assembly with one control cluster."
	if not stationary(body) or part.global_basis.y.dot(Vector3.UP) < MIN_SEAT_UP_DOT:
		return "Seat must be upright and stationary."
	if actor.placement.is_active() or actor.locomotion.climbing:
		return "Finish the current operation before mounting."
	seat = part
	controller = cluster
	_layer = actor.collision_layer
	_mask = actor.collision_mask
	_prior_eye = actor.camera.transform
	actor.vehicle_seated = true
	actor.set_tool_aiming(false)
	actor.collision_layer = 0
	actor.collision_mask = 0
	actor.velocity = Vector3.ZERO
	actor.locomotion.clear_for_seat()
	actor.camera.get_node("EquipmentAnchor").hide()
	keys.clear()
	look = Vector2(0,-0.18)
	if assignments.has(cluster): assignments[cluster].paused = true
	facility.vehicle_drive.set_operator(seat, actor.supporting_load_kg())
	facility.vehicle_drive.command(cluster, Vector2.ZERO, 0, true, "manual")
	attach_pose()
	return ""

static func stationary(body: RigidBody3D) -> bool:
	return body.linear_velocity.length() < MAX_SEAT_LINEAR_MPS and body.angular_velocity.length() < MAX_SEAT_ANGULAR_RADPS

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(actor) or not facility.world_ready: return
	if actor.vehicle_seated:
		var config: Dictionary = facility.vehicle_drive.configuration(seat) if is_instance_valid(seat) else {}
		if not is_instance_valid(controller) or config.get("cluster") != controller or not config.get("seats", []).has(seat):
			if is_instance_valid(controller): facility.vehicle_drive.clear_command(controller)
			facility.vehicle_drive.set_operator(seat if is_instance_valid(seat) else null, 0)
			controller = null
			last_status = dismount(true)
		else:
			attach_pose()
			var translation := Vector2(axis("left","right"),axis("back","forward")).limit_length()
			var yaw := axis("yaw_left","yaw_right")
			facility.vehicle_drive.command(controller, translation, yaw, keys.has("brake") or (translation.is_zero_approx() and yaw == 0), "manual")
	for cluster in assignments.keys():
		if not is_instance_valid(cluster) or cluster.is_queued_for_deletion():
			assignments.erase(cluster)
		elif cluster != controller:
			navigate(cluster, assignments[cluster])

func axis(negative: String, positive: String) -> float:
	return float(int(keys.has(positive)) - int(keys.has(negative)))

func attach_pose() -> void:
	var support := seat.to_global(seat.seat_point)
	_seat_pose = Transform3D(seat.global_basis.orthonormalized(), support)
	actor.global_transform = _seat_pose
	actor.camera.transform = Transform3D(Basis.from_euler(Vector3(look.y,look.x,0)), Vector3(0,0.77,0))
	var view := actor.view_camera
	view.rig.visible = exterior
	if not exterior:
		actor.camera.make_current()
		return
	var pivot := support + Vector3.UP * 0.70
	var camera_basis := _seat_pose.basis * Basis.from_euler(Vector3(look.y,look.x,0))
	var offset := camera_basis.z * 3.7
	var exclusions := island_rids(seat)
	var hit := ray(pivot, pivot + offset, exclusions)
	view.global_transform = Transform3D(camera_basis, pivot + offset if hit.is_empty() else hit.position - offset.normalized() * 0.18)
	view.fov = actor.camera_fov
	view.make_current()

func island_rids(part: VehicleModule) -> Array[RID]:
	var excluded: Array[RID] = [actor.get_rid()]
	if is_instance_valid(part):
		for member in facility.fastening.connected_members(part):
			excluded.append(member.get_rid())
	return excluded

func ray(start: Vector3, end: Vector3, excluded: Array[RID]) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(start, end, 17, excluded)
	query.hit_from_inside = true
	return actor.get_world_3d().direct_space_state.intersect_ray(query)

func dismount(forced := false) -> String:
	if not actor.vehicle_seated: return ""
	var body := facility.fastening.physics_root(seat) as RigidBody3D if is_instance_valid(seat) else null
	if not forced and is_instance_valid(body) and not stationary(body):
		return "Brake to a stop before dismounting."
	if is_instance_valid(seat):
		_seat_pose = Transform3D(seat.global_basis.orthonormalized(), seat.to_global(seat.seat_point))
	var exit := safe_exit(forced)
	if exit.is_empty():
		if forced:
			keys.clear()
			# The seat no longer drives. Retry a physical egress each tick as debris settles.
			if is_instance_valid(seat): attach_pose()
		return "No clear standing exit. Move the obstruction."
	if is_instance_valid(controller): facility.vehicle_drive.clear_command(controller)
	if is_instance_valid(seat): facility.vehicle_drive.set_operator(seat, 0.0)
	actor.vehicle_seated = false
	actor.collision_mask = _mask
	actor.collision_layer = _layer
	actor.locomotion.posture = OtisLocomotion.Posture.STANDING
	actor.locomotion.apply_profile()
	actor.global_transform = Transform3D(Basis(Vector3.UP, _seat_pose.basis.get_euler().y), exit.point)
	actor.camera.transform = _prior_eye
	actor.camera.get_node("EquipmentAnchor").show()
	actor.view_camera.restore_view()
	actor.velocity = Vector3.ZERO
	seat = null
	controller = null
	keys.clear()
	return ""

func safe_exit(allow_fall := false) -> Dictionary:
	var center := _seat_pose.origin
	var yaw_basis := Basis(Vector3.UP, _seat_pose.basis.get_euler().y)
	var exclusions := island_rids(seat if is_instance_valid(seat) else null)
	var shape := CapsuleShape3D.new()
	shape.radius = actor.locomotion.tuning.upright_radius
	shape.height = actor.locomotion.tuning.standing_height
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.exclude = _own_rid
	query.collision_mask = _mask
	for distance in [1.1, 1.65, 2.15, 2.7]:
		for axis_local in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3(1,0,1).normalized(),Vector3(-1,0,1).normalized()]:
			var point: Vector3 = center + yaw_basis * axis_local * distance
			var floor_hit := ray(point + Vector3.UP * 0.35, point + Vector3.DOWN * 1.65, _own_rid)
			if floor_hit.is_empty() or floor_hit.normal.y < 0.80 or exclusions.has(floor_hit.rid): continue
			var feet: Vector3 = floor_hit.position + Vector3.UP * 0.025
			if not ray(center + Vector3.UP * 0.40, feet + Vector3.UP * 0.82, exclusions).is_empty(): continue
			query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * shape.height * 0.5)
			if actor.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				return {"point":feet}
	if allow_fall:
		# A seat may tear loose or disappear above the floor. Release into
		# nearby clear air and let character gravity take over normally.
		for offset in [Vector3.ZERO,Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
			var feet: Vector3 = center + yaw_basis * offset + Vector3.UP * 0.05
			if not ray(center + Vector3.UP * 0.50,feet + Vector3.UP * 0.50,exclusions).is_empty(): continue
			query.transform = Transform3D(Basis.IDENTITY,feet + Vector3.UP * shape.height * 0.5)
			if actor.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return {"point":feet}
	return {}

func suspend_input() -> void:
	keys.clear()
	designating = null
	if is_instance_valid(controller):
		facility.vehicle_drive.command(controller,Vector2.ZERO,0.0,true,"manual")

func route(event: InputEvent) -> bool:
	if actor.vehicle_seated:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			look.x = wrapf(look.x - event.relative.x * actor.mouse_sensitivity, -PI, PI)
			look.y = clampf(look.y - event.relative.y * actor.mouse_sensitivity, -1.15, 0.9)
		elif event is InputEventKey and not event.echo:
			var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
			if KEYS.has(key):
				if event.pressed: keys[KEYS[key]] = true
				else: keys.erase(KEYS[key])
			elif key == KEY_C and event.pressed: exterior = not exterior
			elif key == KEY_F and event.pressed: last_status = dismount()
			elif key == KEY_ESCAPE and event.pressed:
				suspend_input()
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif event is InputEventMouseButton and event.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return true
	if is_instance_valid(designating):
		if event.is_action_pressed("ui_cancel"):
			designating = null
			return true
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var camera := actor.get_viewport().get_camera_3d()
			var hit := ray(camera.global_position, camera.global_position - camera.global_basis.z * 32, _own_rid)
			if hit.is_empty() or hit.normal.y < 0.88 or not hall_floor(hit):
				last_status = "Select accessible Engineering Test Hall floor."
			else:
				last_status = assign(designating, "go", hit.position)
				designating = null
			return true
	return false

func hall_floor(hit: Dictionary) -> bool:
	var room: FacilityRoom = facility.location_at(hit.position + Vector3.UP * 0.08)
	if room == null or room.room_id != "ENG-02" or not hit.collider is StaticBody3D: return false
	# This controller supports the hall floor. An elevated bench or mezzanine
	# may share the room and normal, but has no floor route from this chassis.
	return absf(room.to_local(hit.position).y) < 0.16

func navigate(cluster: VehicleModule, entry: Dictionary) -> void:
	var config: Dictionary = facility.vehicle_drive.configuration(cluster)
	var command := Vector2.ZERO
	var state := "Stopped"
	if not entry.paused and config.get("powered", false) and int(config.get("grounded", 0)) > 0:
		var target: Vector3 = actor.global_position if entry.mode == "follow" else entry.target
		var offset := target - cluster.global_position
		offset.y = 0
		var distance := offset.length()
		var clearance := 0.0
		for wheel: VehicleModule in config.wheels:
			clearance = maxf(clearance, Vector2(wheel.global_position.x - cluster.global_position.x, wheel.global_position.z - cluster.global_position.z).length())
		var stop := clearance + 1.1 if entry.mode == "follow" else 0.52
		var target_room: FacilityRoom = facility.location_at(target + Vector3.UP * 0.08)
		if target_room == null or target_room.room_id != "ENG-02" or absf(target_room.to_local(target).y) > 0.65:
			state = "Target outside accessible hall floor"
		elif distance <= stop:
			state = "Holding follow distance" if entry.mode == "follow" else "Destination reached"
		else:
			var direction := offset / distance
			var exclusions := island_rids(cluster)
			var path := path_direction(cluster, direction, clearance, exclusions, entry)
			if not path.is_zero_approx():
				var local := cluster.global_basis.inverse() * path
				command = Vector2(local.x,-local.z).normalized() * clampf((distance-stop)*0.48,0.12,0.82)
				state = "Following" if entry.mode == "follow" else "Driving to destination"
				if entry.has("detour_side"):
					command *= 0.55
					state = "Avoiding obstruction"
			else: state = "Route obstructed · checking floor"
	elif not entry.paused:
		state = String(config.get("status","Drive unavailable"))
	entry.status = state
	facility.vehicle_drive.command(cluster, command, 0.0, command.is_zero_approx(), "autonomous")

func path_direction(cluster: VehicleModule, direct: Vector3, radius: float, excluded: Array[RID], entry: Dictionary) -> Vector3:
	if corridor_clear(cluster, direct, radius, excluded):
		entry.erase("detour_side")
		entry.erase("detour_start")
		return direct
	if not entry.has("detour_start"): entry.detour_start = cluster.global_position
	if cluster.global_position.distance_to(entry.detour_start) > 2.7:
		# A long barrier needs a different destination. Keep sampling the direct
		# corridor so removing the obstruction lets the same assignment resume.
		return Vector3.ZERO
	var side := int(entry.get("detour_side",1))
	for direction_sign: int in [side,-side]:
		for angle: float in [0.72,1.18]:
			var candidate := direct.rotated(Vector3.UP, direction_sign * angle)
			if corridor_clear(cluster,candidate,radius,excluded):
				entry.detour_side = direction_sign
				return candidate
	return Vector3.ZERO

func corridor_clear(cluster: VehicleModule, direction: Vector3, radius: float, excluded: Array[RID]) -> bool:
	var right := direction.cross(Vector3.UP)
	var to_operator := actor.global_position - cluster.global_position
	var ahead := to_operator.dot(direction)
	if absf(to_operator.y) < 1.4 and ahead > 0 and ahead < radius + 0.80 and absf(to_operator.dot(right)) < radius + 0.30:
		return false
	var floor_hit := ray(cluster.global_position + Vector3.UP * 0.2, cluster.global_position + Vector3.DOWN * 2, excluded)
	if floor_hit.is_empty() or not hall_floor(floor_hit): return false
	for side in [-1,0,1]:
		var start: Vector3 = floor_hit.position + Vector3.UP * 0.27 + right * side * minf(radius, 0.85)
		var end := start + direction * (radius + 0.75)
		if not ray(start,end,excluded).is_empty(): return false
		var ground := ray(end + Vector3.UP * 0.08,end + Vector3.DOWN * 0.52,excluded)
		if ground.is_empty() or ground.normal.y < 0.86 or not hall_floor(ground): return false
	return true

func save_issue() -> String:
	if not actor.vehicle_seated: return ""
	if not is_instance_valid(seat) or not is_instance_valid(controller): return "Clear the detached operator seat before saving."
	if seat.global_basis.y.dot(Vector3.UP) < MIN_SEAT_UP_DOT: return "Right the occupied vehicle before saving."
	var root := facility.fastening.physics_root(seat) as RigidBody3D
	return "" if root != null and stationary(root) else "Stop the occupied vehicle before saving."

func capture() -> Dictionary:
	var entries := []
	for cluster in assignments:
		if not is_instance_valid(cluster): continue
		var entry: Dictionary = assignments[cluster]
		var target: Vector3 = entry.target
		entries.append({"cluster":WorldEntities.id_for(cluster),"mode":entry.mode,"paused":entry.paused,"target":[target.x,target.y,target.z]})
	return {"seat":WorldEntities.id_for(seat) if is_instance_valid(seat) else "", "camera":"exterior" if exterior else "first", "assignments":entries}

func restore(data: Dictionary) -> String:
	keys.clear()
	assignments.clear()
	exterior = data.get("camera","exterior") == "exterior"
	for entry: Dictionary in data.get("assignments",[]):
		var cluster := WorldEntities.resolve(facility,entry.cluster) as VehicleModule
		if cluster == null or cluster.module_kind != "cluster": return "Vehicle assignment control cluster is missing."
		var target: Array = entry.target
		assignments[cluster] = {"mode":entry.mode, "paused":entry.paused, "target":Vector3(target[0],target[1],target[2]), "status":"Restored"}
	if not String(data.get("seat","")).is_empty():
		return mount(WorldEntities.resolve(facility,data.seat) as VehicleModule, true)
	return ""
