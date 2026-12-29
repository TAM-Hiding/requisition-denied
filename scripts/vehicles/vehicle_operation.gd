class_name VehicleOperation
extends Node
## Seat ownership, operator input and local floor navigation all use the drive's command port.
const FlatPower := preload("res://scripts/robotics/flat_power.gd")
const SERVICE_MPS := 0.08
const SENSING_RANGE_M := 12.0
const NOSE_MARGIN_M := 0.85
const REACTION_SECONDS := 0.20
const DETOUR_MPS := 1.2
const MAX_SEAT_LINEAR_MPS := 0.55
const MAX_SEAT_ANGULAR_RADPS := 0.45
const MIN_SEAT_UP_DOT := 0.72
const ACTIONS: Array[StringName] = [&"mount_seat", &"vehicle_diagnostics", &"follow_otis", &"go_there", &"service_crawl", &"stop_vehicle", &"resume_vehicle", &"park_vehicle", &"select_neutral", &"recharge_battery"]
const KEYS := {KEY_W: "forward", KEY_S: "back", KEY_A: "left", KEY_D: "right", KEY_Q: "yaw_left", KEY_E: "yaw_right", KEY_SPACE: "brake", KEY_SHIFT: "precision"}
var facility: Node
var actor: OtisController
var seat: VehicleModule
var controller: VehicleModule
var assignments := {}
var designating: VehicleModule
var exterior := true
var look := Vector2(0, -0.18)
var keys := {}
var _mouse_heading := 0.0
var _steering := false
var _free_look := false
var _manual_active := false
var seated_neutral := false
var _input_suspended := false
var last_status := ""
var _prior_eye := Transform3D.IDENTITY
var _mask := 0
var _layer := 0
var _seat_pose := Transform3D.IDENTITY
var _own_rid: Array[RID] = []
var _low_section := BoxShape3D.new()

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
			"cluster":
				if can_service(part): result.append(&"service_crawl")
				result.append_array([&"follow_otis", &"go_there", &"stop_vehicle", &"resume_vehicle", &"park_vehicle", &"select_neutral"])
			"battery":
				if OS.is_debug_build() or String(ProjectSettings.get_setting("application/config/version","")).ends_with("-dev"):
					result.append(&"recharge_battery")
	return result

func can_service(cluster: VehicleModule) -> bool:
	# Offer a short, slow roll only on a chassis with physical service bays.
	var drive: Dictionary = facility.vehicle_drive.configuration_cached(cluster)
	if drive.get("cluster") != cluster or drive.get("wheels",[]).is_empty(): return false
	for socket in drive.get("roles",{}).get(&"battery_socket",[]):
		if FlatPower.is_socket(socket.get_meta(&"stock_recipe","")):
			return true
	return false

func service_crawl(cluster: VehicleModule) -> String:
	var drive: Dictionary = facility.vehicle_drive.configuration(cluster)
	if not can_service(cluster) or not can_drive(cluster,drive) or not stationary(drive.root):
		return "Stop on the Hall floor and check the service bank."
	if drive.root.linear_velocity.length() > .04 or drive.grounded < 1 or cluster.global_basis.y.y < MIN_SEAT_UP_DOT:
		return "Park upright on the Hall floor first."
	if controller == cluster or facility.optics.pilot.control == cluster:
		return "Exit direct control first."
	var forward := (-cluster.global_basis.z).rotated(cluster.global_basis.y.normalized(),-PI*.5*cluster.forward_quarters)
	forward = forward.slide(Vector3.UP).normalized()
	var target := cluster.global_position + forward*1.52
	var room: FacilityRoom = facility.location_at(cluster.global_position)
	if room == null or (room.room_id != "ENG-02" and not room.has_meta("builder_room")) or forward.is_zero_approx():
		return "Select an upright vehicle in the Hall."
	# Navigation only senses obstacles along the Hall floor. Exclude raised
	# worktops and suspended carriers even when a wheel still sees support.
	if drive.root.has_meta(CraneRigging.ATTACHED_META): return "Unrig before service travel."
	for wheel: VehicleModule in drive.wheels:
		if drive.wheel_loads.get(String(wheel.definition.object_id),0.0) <= 1.: continue
		var bottom := wheel.global_position - wheel.global_basis.y.normalized()*wheel.wheel_radius
		if absf(room.to_local(bottom).y) > .16: return "Service travel requires the Hall floor."
	target.y = room.global_position.y
	assign(cluster,"go",target)
	assignments[cluster].service_until = Engine.get_physics_frames()+15*Engine.physics_ticks_per_second
	return "Service crawl · 1.0 m ahead · 0.08 m/s · VC-1 → Stop Vehicle"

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
		&"service_crawl": return service_crawl(part)
		&"go_there":
			designating = part
			return "Aim at hall floor and left-click to designate. Esc cancels."
		&"park_vehicle", &"select_neutral":
			return select_parking(part, action == &"park_vehicle")
		&"stop_vehicle":
			return select_parking(part,true)
		&"resume_vehicle":
			if not assignments.has(part): return "No saved follow or destination assignment."
			var entry: Dictionary = assignments[part]
			if entry.has("service_until"): return "Use Service Crawl for a new short run."
			return assign(part, entry.mode, entry.target, true)
	return ""

func select_parking(cluster: VehicleModule, park: bool) -> String:
	if not is_instance_valid(cluster) or not facility.vehicle_drive.set_parking_brake(cluster,park):
		return "No connected vehicle controller."
	if assignments.has(cluster): assignments[cluster].paused = true
	if cluster == controller:
		keys.clear()
		_steering = false
		_manual_active = false
		_input_suspended = false
		seated_neutral = not park
	if not park: return "Neutral selected."
	return "Parking brake engaged." if cluster.parking_brake else "Braking to park."

# Called by machine inspection. Never query the machine graph from this callback.
func control_owner(cluster: VehicleModule, machine: Dictionary = {}) -> String:
	if not is_instance_valid(cluster): return "None"
	if facility.optics and facility.optics.pilot.control == cluster: return "Remote pilot"
	if controller == cluster and actor.vehicle_seated and (machine.is_empty() or machine.seats.has(seat)):
		return "Otis"
	if assignments.has(cluster):
		var route: Dictionary = assignments[cluster]
		if route.paused: return "Idle"
		if not machine.is_empty() and (machine.machine_id != route.machine_id or "Ground locomotion" not in machine.capabilities):
			return "Idle"
		if route.has("service_until"): return "Service crawl"
		return "Follow Otis" if route.mode == "follow" else "Go There"
	return "Idle"

func can_drive(cluster: VehicleModule, config: Dictionary) -> bool:
	return config.get("cluster") == cluster and config.get("powered", false)

# Bind a live route to this chassis. After Continue, reconstruct this binding
# from the restored physical connections instead of saving a second identity.
func route_valid(cluster: VehicleModule, config: Dictionary, route: Dictionary) -> bool:
	return can_drive(cluster, config) and config.machine_id == route.machine_id

func assign(cluster: VehicleModule, mode: String, target := Vector3.ZERO, resuming := false) -> String:
	if facility.optics.pilot.control == cluster: return "Exit machine pilot first"
	if not is_instance_valid(cluster) or cluster.module_kind != "cluster" or mode not in ["follow", "go"]:
		return "A control cluster is required."
	if controller == cluster: return "Direct operator control is active."
	# Retain destinations on loose VC-1s without arming a future chassis.
	var config: Dictionary = facility.vehicle_drive.configuration(cluster)
	var paused := not can_drive(cluster, config)
	facility.vehicle_drive.clear_command(cluster)
	assignments[cluster] = {"mode":mode, "target":target, "paused":paused, "machine_id":config.get("machine_id",""),
		"status":"Stopped" if paused else "Assigned"}
	if paused: return "Assignment paused · %s · Resume Vehicle after repair." % config.status
	if resuming: return "Vehicle assignment resumed."
	return "Following Otis." if mode == "follow" else "Destination assigned."

func diagnostics(part: VehicleModule) -> String:
	var machine: Dictionary = facility.machines.describe(part)
	if machine.is_empty(): return "Machine disconnected."
	var ids := PackedStringArray()
	for cluster: MachineComponent in machine.clusters:
		if ids.size() == 2:
			ids.append("+%d more" % (machine.clusters.size() - 2))
			break
		ids.append(WorldEntities.id_for(cluster))
	var soc: float = 100.0 * machine.charge_wh / machine.capacity_wh if machine.capacity_wh > 0.0 else 0.0
	var limit_text: String = " · Peak %.0f W for %.2f s" % [machine.peak_w,machine.peak_s] if machine.peak_w > machine.continuous_w else ""
	var lines := PackedStringArray([
		"%s · Class %s" % [WorldEntities.id_for(part), MachineComponent.CLASSES[part.service_class() - 1]],
		"Assembly %s · %d parts · %.1f kg" % [machine.machine_id, machine.members.size(), machine.mass_kg],
		"Cluster %s · Owner %s" % [", ".join(ids) if not ids.is_empty() else "absent", machine.owner],
		"%s · %s" % [machine.status, ", ".join(machine.capabilities) if not machine.capabilities.is_empty() else "Passive"],
		"Packs %d · %.1f/%.0f Wh · %.1f%% · %.0f W now" % [machine.batteries.size(),machine.charge_wh,machine.capacity_wh,soc,machine.available_w],
		"Last tick · Demand %.1f W · Delivered %.1f W" % [machine.demand_w, machine.power_w],
		"Idle %.0f W · Rated %.0f W · Margin %+.0f W" % [machine.idle_w, machine.rated_w, machine.continuous_w - machine.rated_w],
		"Steady %.0f W%s" % [machine.continuous_w, limit_text],
	])
	if machine.usable_wh < machine.charge_wh:
		lines.append("%.1f Wh online · Check pack, mount and latch" % machine.usable_wh)
	elif machine.controlled and machine.oem_demand > machine.oem_w + .001:
		lines.append("OEM power limited · optics first, reduce active load")
	elif machine.controlled and machine.demand_w > machine.power_w + .001:
		lines.append("Traction power limited · reduce load or add supply")
	if machine.roles.has(&"arm") or machine.roles.has(&"leg"):
		var eye: VehicleModule = facility.optics.primary(machine)
		lines.append("Arms %d · Legs %d · Primary %s" % [machine.roles.get(&"arm",[]).size(),machine.roles.get(&"leg",[]).size(),WorldEntities.id_for(eye) if eye else "missing"])
		if machine.cluster:
			lines.append("VC-1 forward %d° · OEM %.0f/%.0f W · effort %.0f%%" % [90*machine.cluster.forward_quarters,machine.oem_w,machine.oem_demand,100*machine.oem_scale])
		if machine.owner == "Remote pilot":
			lines.append(facility.optics.pilot.readout())
		elif machine.roles.has(&"leg"):
			if facility.robotics.balancing(machine.cluster):
				lines.append("Powered stance · %.0f%% support duty" % [100*machine.cluster.balance_duty])
			else:
				lines.append("Passive brakes · check load, power, pose and rigging")
			var contact := 0
			var rated := 0.0
			for leg in machine.roles[&"leg"]:
				if not leg.functional() or leg.global_basis.y.y > -.65: continue
				var foot: RigidBody3D = leg.get_meta(&"oem_rig").joints.back()
				rated += leg.rated_capacity_kg
				if foot.get_contact_count(): contact += 1
			lines.append("%d soles touching · %.0f kg rated · %s" % [contact,rated,"Overload or inverted" if rated<machine.mass_kg else "Pilot to test balance"])
		if part.has_meta(&"oem_rig"):
			var rig: Dictionary = part.get_meta(&"oem_rig")
			lines.append("%d contacts · %.1f° target error" % [rig.contacts,rig.error_deg])
	if part.module_kind in OemCatalog.SOCKETS:
		var link: FastenerConnection = facility.robotics.latch(part)
		lines.insert(1,"Latched · "+WorldEntities.id_for(link.b) if link else "Socket empty · no service")
	if part.module_kind==&"fork": lines.insert(1,OemCatalog.Fork.inspect_tine(part))
	if part.module_kind in OemCatalog.ARTICULATED:
		var rating := ""
		if part.rated_capacity_kg > 0.0:
			rating = " · %.1f kg %s" % [part.rated_capacity_kg, "support" if part.module_kind == &"leg" else "payload"]
		lines.insert(1,"Pose %.0f%% · %.0f W%s" % [100*part.oem_pose,part.power_w,rating])
	if part.module_kind in OemCatalog.OPTICAL:
		lines.insert(1,"%s · %s" % [part.oem_label, "Primary" if part.oem_primary else "Onboard"])
	if part.module_kind == &"battery":
		lines.insert(1, "This pack · %.1f / %.0f Wh · %.0f W steady" % [part.charge_wh, part.capacity_wh, part.power_w])
		if part.peak_s > 0.0 and (machine.batteries.size() > 1 or machine.usable_wh <= 0.0):
			lines.insert(2, "%.0f W peak · %.2f / %.0f s reserve · %s" % [part.peak_w, part.peak_s - part.peak_used_s,
				part.peak_s, "contacts live" if MachinePower.limit(part, 1.0 / Engine.physics_ticks_per_second) > 0.0 else "offline"])
	if not part.functional():
		lines.insert(1, "Component offline · %s" % part.definition.condition)
	if is_instance_valid(machine.cluster) and not machine.wheels.is_empty():
		var drive: Dictionary = facility.vehicle_drive.configuration_cached(part)
		lines.append("%s · %d/%d grounded · %.0f N traction" % [drive.operating_state, drive.grounded, machine.wheels.size(), drive.traction_n])
		if machine.casters.size() or machine.seats.size():
			lines.append("Casters %d · Seats %d" % [machine.casters.size(), machine.seats.size()])
	var inspected: VehicleModule = part if part.module_kind == &"cluster" else machine.cluster
	if is_instance_valid(inspected) and assignments.has(inspected):
		var route: Dictionary = assignments[inspected]
		var label := "Follow Otis" if route.mode == "follow" else "Go There"
		if route.has("service_until"): label = "Service crawl"
		lines.append("%s · %s" % [label, route.status if machine.owner == label else "Paused"])
	return "\n".join(lines)

func drive_readout(part: VehicleModule) -> String:
	var config: Dictionary = facility.vehicle_drive.configuration(part)
	var status := String(config.get("status", "Disconnected"))
	var cluster: VehicleModule = config.get("cluster")
	if is_instance_valid(cluster) and assignments.has(cluster):
		var entry: Dictionary = assignments[cluster]
		status += " · %s / %s" % [entry.mode, "Stopped" if entry.paused else entry.status]
	var translation: Vector2 = config.get("translation",Vector2.ZERO)
	var body := config.get("root") as RigidBody3D
	var ground_speed := Vector2(body.linear_velocity.x,body.linear_velocity.z).length() if body != null else 0.0
	var mode := String(config.get("operating_state","Neutral"))
	if actor.vehicle_seated and cluster == controller and keys.has("precision"):
		mode += " · PRECISION"
	var request := "No drive input"
	if not translation.is_zero_approx() or absf(float(config.get("yaw",0))) > 0.01:
		request = "Right %+.1f   Forward %+.1f   Yaw %+.1f" % [translation.x,translation.y,float(config.yaw)]
	return "%s  ·  %s  ·  %.2f m/s\n%s\n%d/%d wheels grounded  ·  %.1f kg  ·  %.0f N traction\n%d pack(s)  ·  %.1f Wh  ·  %.0f / %.0f W%s" % [
		mode,status,ground_speed,request,int(config.get("grounded",0)),config.get("wheels",[]).size(),float(config.get("mass_kg",0)),
		float(config.get("traction_n",0)),config.get("batteries",[]).size(),float(config.get("charge_wh",0)),float(config.get("power_w",0)),
		float(config.get("available_w",0)),"  ·  POWER LIMITED" if config.get("power_limited",false) else ""]

func mount(part: VehicleModule, restoring := false) -> String:
	if facility.optics.pilot.control: return "Exit machine pilot first"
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
	_steering = false
	_free_look = false
	look = Vector2(0,-0.18)
	if assignments.has(cluster): assignments[cluster].paused = true
	facility.vehicle_drive.set_operator(seat, actor.supporting_load_kg())
	_manual_active = false
	seated_neutral = false
	_input_suspended = false
	facility.vehicle_drive.clear_command(cluster)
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
		elif not can_drive(controller, config):
			attach_pose()
			keys.clear()
			_steering = false
			_manual_active = false
			facility.vehicle_drive.clear_command(controller)
		else:
			attach_pose()
			var translation := Vector2(axis("left","right"),axis("back","forward")).limit_length()
			var yaw := axis("yaw_left","yaw_right")
			if yaw != 0 or not actor.placement.mechanical_settings.values.controls.vehicle_mouse_yaw or keys.has("brake"):
				_steering = false
			if _steering:
				var error := angle_difference(_mouse_heading, controller.global_rotation.y)
				if absf(error) < 0.018:
					_steering = false
				else:
					yaw = clampf(error * 1.7, -1, 1)
			if keys.has("precision"):
				translation *= VehicleDrive.PRECISION_FACTOR
				yaw *= VehicleDrive.PRECISION_FACTOR
			var moving := not translation.is_zero_approx() or yaw != 0.0
			if moving or keys.has("brake"):
				_manual_active = true
				seated_neutral = false
			elif _manual_active and not _input_suspended:
				facility.vehicle_drive.set_parking_brake(controller,true)
				_manual_active = false
			facility.vehicle_drive.command(controller, translation, yaw, keys.has("brake") or _input_suspended, "manual")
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
	if is_instance_valid(controller):
		facility.vehicle_drive.clear_command(controller)
		if not forced and not seated_neutral:
			facility.vehicle_drive.set_parking_brake(controller,true)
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
	if _free_look and actor.placement.mechanical_settings.values.controls.vehicle_mouse_yaw:
		look.x = 0.0
	_steering = false
	_free_look = false
	_input_suspended = not seated_neutral
	keys.clear()
	designating = null
	if is_instance_valid(controller):
		facility.vehicle_drive.command(controller,Vector2.ZERO,0.0,_input_suspended,"manual")

func resume_input() -> void:
	if _input_suspended and is_instance_valid(controller):
		facility.vehicle_drive.set_parking_brake(controller,true)
	_manual_active = false
	_input_suspended = false

func steer_mouse(relative: Vector2) -> void:
	var turn: float = -relative.x * actor.mouse_sensitivity
	if _free_look or not actor.placement.mechanical_settings.values.controls.vehicle_mouse_yaw:
		look.x = wrapf(look.x + turn, -PI, PI)
	elif not is_zero_approx(turn) and is_instance_valid(controller):
		var heading := controller.global_rotation.y
		var prior := angle_difference(heading, _mouse_heading) if _steering else 0.0
		_mouse_heading = heading + clampf(prior + turn, -PI * 0.75, PI * 0.75)
		_steering = true
		_input_suspended = false
	look.y = clampf(look.y - relative.y * actor.mouse_sensitivity, -1.15, 0.9)

func route(event: InputEvent) -> bool:
	if actor.vehicle_seated:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			steer_mouse(event.relative)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
			_free_look = event.pressed
			_steering = false
			if not _free_look and actor.placement.mechanical_settings.values.controls.vehicle_mouse_yaw:
				look.x = 0
		elif event is InputEventKey and not event.echo:
			var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
			if KEYS.has(key):
				if event.pressed:
					_input_suspended = false
					keys[KEYS[key]] = true
				else: keys.erase(KEYS[key])
			elif key in [KEY_N,KEY_P] and event.pressed:
				last_status = select_parking(controller,key == KEY_P)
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
	if room == null or (room.room_id != "ENG-02" and not room.has_meta("builder_room")) or not hit.collider is StaticBody3D: return false
	# This controller supports the hall floor. An elevated bench or mezzanine
	# may share the room and normal, but has no floor route from this chassis.
	return absf(room.to_local(hit.position).y) < 0.16

func navigate(cluster: VehicleModule, entry: Dictionary) -> void:
	if entry.paused:
		entry.status = "Stopped"
		return
	if facility.optics.pilot.control == cluster: return
	# Check ownership every tick, including ticks between obstacle scans.
	var config: Dictionary = facility.vehicle_drive.configuration(cluster)
	if not route_valid(cluster, config, entry):
		entry.paused = true
		entry.status = "Stopped"
		facility.vehicle_drive.clear_command(cluster)
		return
	var frame := Engine.get_physics_frames()
	var service := entry.has("service_until")
	if service and (frame >= entry.service_until or not can_service(cluster)):
		select_parking(cluster,true)
		return
	# Re-sample live geometry at 20 Hz; drive commands remain valid for 250 ms.
	if frame < int(entry.get("next_scan",0)):
		return
	entry.next_scan = frame + 3
	var command := Vector2.ZERO
	var state := "Stopped"
	var yaw := 0.0
	if int(config.get("grounded", 0)) > 0:
		var target: Vector3 = actor.global_position if entry.mode == "follow" else entry.target
		var offset := target - cluster.global_position
		offset.y = 0
		var distance := offset.length()
		var clearance := 0.0
		for wheel: VehicleModule in config.wheels:
			clearance = maxf(clearance, Vector2(wheel.global_position.x - cluster.global_position.x, wheel.global_position.z - cluster.global_position.z).length())
		var stop := clearance + 1.1 if entry.mode == "follow" else 0.52
		var root := config.root as RigidBody3D
		var velocity := root.linear_velocity.slide(Vector3.UP)
		var speed := velocity.length()
		# Wheel contact can settle a few millimetres outside the arrival ring.
		var settled_at_target := speed < 0.05 and distance <= stop + 0.005
		var target_room: FacilityRoom = facility.location_at(target + Vector3.UP * 0.08)
		if target_room == null or (target_room.room_id != "ENG-02" and not target_room.has_meta("builder_room")) or absf(target_room.to_local(target).y) > 0.65:
			state = "Target outside accessible hall floor"
		elif distance <= stop or settled_at_target:
			state = "Holding follow distance" if entry.mode == "follow" else "Destination reached"
		else:
			var direction := offset / distance
			var motor_force := 0.0
			for wheel: VehicleModule in config.wheels:
				if config.wheel_loads.get(String(wheel.definition.object_id),0.0) > 1.0:
					motor_force += wheel.motor_force_n * 0.7071
			var force := minf(motor_force,minf(config.traction_n,config.available_w / maxf(speed,0.85)))
			var deceleration := clampf(0.75 * force / maxf(config.mass_kg,1.0),0.05,3.0)
			var stopping := REACTION_SECONDS * speed + speed * speed / (2.0 * deceleration)
			var lookahead := minf(NOSE_MARGIN_M + stopping,SENSING_RANGE_M)
			var path := navigation_path(cluster,entry,direction,velocity,lookahead)
			# During service do not steer around an obstruction or restart
			# unexpectedly after it has cleared. Use the ordinary wheel brakes.
			if service and (path.is_zero_approx() or entry.has("detour_side")):
				select_parking(cluster,true)
				return
			if not path.is_zero_approx():
				var follow_speed := maxf(0.0,actor.velocity.dot(direction)) if entry.mode == "follow" else 0.0
				var goal_speed := minf(approach_speed(deceleration,distance-stop),follow_speed + (distance-stop)*1.50 + 0.15)
				var sensor_speed := approach_speed(deceleration,SENSING_RANGE_M-NOSE_MARGIN_M)
				var demand := minf(0.86,minf(goal_speed,sensor_speed) / VehicleDrive.MAX_SPEED)
				state = "Following" if entry.mode == "follow" else "Driving to destination"
				if service:
					state = "Service crawl"
					demand = minf(demand,SERVICE_MPS / VehicleDrive.MAX_SPEED)
				if entry.has("detour_side"):
					demand = minf(demand,DETOUR_MPS / VehicleDrive.MAX_SPEED)
					state = "Avoiding obstruction"
				var local := cluster.global_basis.inverse() * path
				if not service and distance > stop + 2.0 and not entry.has("detour_side") and demand > 0.12:
					var angle := atan2(local.x, -local.z)
					if absf(angle) > 0.12 and turn_clear(cluster, entry):
						yaw = clampf(angle * 0.55, -0.38, 0.38)
						demand *= lerpf(1.0, 0.86, minf(1, absf(angle)))
				command = Vector2(local.x,-local.z).normalized() * demand
			else: state = "Route obstructed · checking floor"
	else:
		state = String(config.get("status","Drive unavailable"))
	entry.status = state
	if state in ["Holding follow distance","Destination reached"]:
		if service: entry.paused = true
		facility.vehicle_drive.set_parking_brake(cluster,true)
		return
	facility.vehicle_drive.command(cluster, command, yaw, command.is_zero_approx(), "autonomous")

# Reserve clearance for all intermediate orientations around the chassis.
# The envelope includes bolted extensions and an off-center cluster.
func turn_clear(cluster: VehicleModule, entry: Dictionary) -> bool:
	var envelope := entry.envelope as BoxShape3D
	var room: FacilityRoom = facility.location_at(cluster.global_position)
	var extent := Vector2(envelope.size.x, envelope.size.z).length() * 0.5
	extent += Vector2(entry.center.x, entry.center.z).length()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.0 * extent, envelope.size.y, 2.0 * extent)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 19
	query.exclude = entry.exclusions
	query.transform.origin = Vector3(cluster.global_position.x, room.global_position.y + 0.012 + shape.size.y*0.5, cluster.global_position.z)
	return actor.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

# Inverse of reaction distance plus constant-deceleration stopping distance.
func approach_speed(deceleration: float, distance: float) -> float:
	var reaction := deceleration * REACTION_SECONDS
	return sqrt(reaction * reaction + 2.0 * deceleration * maxf(distance,0.0)) - reaction

func navigation_path(cluster: VehicleModule, entry: Dictionary, direct: Vector3, velocity: Vector3, lookahead: float) -> Vector3:
	var root := facility.fastening.physics_root(cluster) as RigidBody3D
	if root == null: return Vector3.ZERO
	if entry.get("revision",-1) != facility.fastening.topology_revision:
		# Compound root colliders include every bolted member, even an extension
		# beyond the wheels. Cache only their local geometry, never scene obstacles.
		var bounds := AABB()
		var first := true
		var inverse := cluster.global_transform.affine_inverse()
		for collider: CollisionShape3D in facility.fastening.active_shapes(root):
			var part := (inverse * collider.global_transform) * collider.shape.get_debug_mesh().get_aabb()
			bounds = part if first else bounds.merge(part)
			first = false
		var envelope := BoxShape3D.new()
		envelope.size = Vector3(bounds.size.x + 0.16,maxf(bounds.size.y,0.18),bounds.size.z + 0.16)
		entry.envelope = envelope
		entry.center = bounds.get_center()
		entry.exclusions = island_rids(cluster)
		# A Follow assignment approaches its subject only up to its separate
		# stand-off radius. Go There must also sense Otis as an obstruction.
		if entry.mode != "follow":
			entry.exclusions.erase(actor.get_rid())
		entry.revision = facility.fastening.topology_revision
	var shape: BoxShape3D = entry.envelope
	var steady_basis := Basis(Vector3.UP,cluster.global_basis.get_euler().y)
	var center: Vector3 = cluster.to_global(entry.center)
	var room: FacilityRoom = facility.location_at(cluster.global_position)
	if room == null or (room.room_id != "ENG-02" and not room.has_meta("builder_room")): return Vector3.ZERO
	# A loose crate on the deck must not be mistaken for the ground under
	# the vehicle. Sample the accepted hall-floor band from below the deck.
	var ground := Vector3(center.x,room.global_position.y,center.z)
	var floor_hit := ray(ground + Vector3.UP * 0.09,ground + Vector3.DOWN * 0.20,entry.exclusions)
	if floor_hit.get("collider") is RigidBody3D:
		# A cart can straddle loose stock with its wheels still on the slab.
		# Confirm an actual floor contact under a grounded wheel in that case.
		var config: Dictionary = facility.vehicle_drive.configuration(cluster)
		for wheel: VehicleModule in config.wheels:
			if config.wheel_loads.get(String(wheel.definition.object_id),0.0) <= 1.0: continue
			var probe := Vector3(wheel.global_position.x,ground.y,wheel.global_position.z)
			floor_hit = ray(probe + Vector3.UP * 0.09,probe + Vector3.DOWN * 0.20,entry.exclusions)
			if not floor_hit.is_empty() and hall_floor(floor_hit): break
	if floor_hit.is_empty() or not hall_floor(floor_hit): return Vector3.ZERO
	# Six millimetres above floor catches even a 12.7 mm bar laid flat.
	center.y = floor_hit.position.y + 0.006 + shape.size.y * 0.5
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(steady_basis,center)
	query.collision_mask = 19
	query.margin = 0.001
	query.exclude = entry.exclusions
	var speed := velocity.length()
	if speed > 0.50 and not corridor_clear(query,velocity / speed,lookahead):
		# Cancel forward demand and brake along the actual momentum before
		# selecting a sideways detour. A source ahead may be moving too.
		return Vector3.ZERO
	if corridor_clear(query,direct,lookahead):
		entry.erase("detour_side")
		entry.erase("detour_start")
		return direct
	if not entry.has("detour_start"): entry.detour_start = cluster.global_position
	if cluster.global_position.distance_to(entry.detour_start) > 4.0:
		# Re-evaluate from here. The old distance guard kept returning zero
		# forever when a second obstruction still covered the direct line.
		entry.detour_start = cluster.global_position
		entry.detour_side = -int(entry.get("detour_side", 1))
	var side := int(entry.get("detour_side",1))
	for sign_value: int in [side,-side]:
		for angle: float in [0.67,1.14,1.55]:
			var candidate := direct.rotated(Vector3.UP, sign_value * angle)
			if corridor_clear(query,candidate,maxf(1.25,lookahead)):
				entry.detour_side = sign_value
				return candidate
	return Vector3.ZERO

func corridor_clear(query: PhysicsShapeQueryParameters3D, direction: Vector3, reach: float) -> bool:
	query.motion = direction * reach
	var sweep := actor.get_world_3d().direct_space_state.cast_motion(query)
	if sweep.size() < 2 or sweep[0] < 0.999: return false
	var shape := query.shape as BoxShape3D
	var right := direction.cross(Vector3.UP)
	var half := shape.size * 0.5
	var axes := query.transform.basis
	var width := absf(right.dot(axes.x))*half.x + absf(right.dot(axes.z))*half.z
	var front := absf(direction.dot(axes.x))*half.x + absf(direction.dot(axes.z))*half.z
	var floor_y := query.transform.origin.y - half.y
	var origin := Vector3(query.transform.origin.x,floor_y,query.transform.origin.z)
	# A sweep ignores shapes overlapping its starting volume. A narrow section
	# at the chassis center also checks the leading edge of the safety margin.
	_low_section.size = Vector3(2.0 * width,0.16,0.014)
	var front_query := PhysicsShapeQueryParameters3D.new()
	front_query.shape = _low_section
	front_query.transform = Transform3D(Basis.looking_at(direction,Vector3.UP),origin + Vector3.UP * 0.08)
	front_query.motion = direction * (front + reach)
	front_query.collision_mask = query.collision_mask
	front_query.exclude = query.exclude
	front_query.margin = 0.001
	var edge_sweep := actor.get_world_3d().direct_space_state.cast_motion(front_query)
	if edge_sweep.size() < 2 or edge_sweep[0] < 0.999: return false
	var steps := maxi(1,ceili(reach / 0.65))
	for step in range(1,steps+1):
		var edge := origin + direction * (front + reach * float(step) / steps)
		for side in [-0.8,0.8]:
			var sample: Vector3 = edge + right * width * side
			var floor_hit := ray(sample + Vector3.UP * 0.10,sample + Vector3.DOWN * 0.18,query.exclude)
			if floor_hit.is_empty() or floor_hit.normal.y < 0.86 or not hall_floor(floor_hit):
				return false
	return true

func save_issue() -> String:
	if not actor.vehicle_seated: return ""
	if not is_instance_valid(seat) or not is_instance_valid(controller): return "Clear the detached operator seat before saving."
	if facility.vehicle_drive.configuration(seat).cluster != controller: return "Clear the detached operator seat before saving."
	if seat.global_basis.y.dot(Vector3.UP) < MIN_SEAT_UP_DOT: return "Right the occupied vehicle before saving."
	var root := facility.fastening.physics_root(seat) as RigidBody3D
	return "" if root != null and stationary(root) else "Stop the occupied vehicle before saving."

func capture() -> Dictionary:
	var entries := []
	for cluster in assignments:
		if not is_instance_valid(cluster): continue
		var entry: Dictionary = assignments[cluster]
		# A service jog is transient. Never restore it as a full-speed route.
		if entry.has("service_until"): continue
		var target: Vector3 = entry.target
		var paused: bool = entry.paused or not route_valid(cluster, facility.vehicle_drive.configuration(cluster), entry)
		entries.append({"cluster":WorldEntities.id_for(cluster),"mode":entry.mode,"paused":paused,"target":[target.x,target.y,target.z]})
	return {"seat":WorldEntities.id_for(seat) if is_instance_valid(seat) else "", "camera":"exterior" if exterior else "first", "seated_neutral":is_instance_valid(seat) and seated_neutral, "assignments":entries}

func restore(data: Dictionary) -> String:
	keys.clear()
	assignments.clear()
	exterior = data.get("camera","exterior") == "exterior"
	for entry: Dictionary in data.get("assignments",[]):
		var cluster := WorldEntities.resolve(facility,entry.cluster) as VehicleModule
		if cluster == null or cluster.module_kind != "cluster": return "Vehicle assignment control cluster is missing."
		var target: Array = entry.target
		var config: Dictionary = facility.vehicle_drive.configuration(cluster)
		var paused: bool = entry.paused or not can_drive(cluster, config)
		assignments[cluster] = {"mode":entry.mode, "paused":paused, "machine_id":config.get("machine_id",""),
			"target":Vector3(target[0],target[1],target[2]), "status":"Restored"}
	if not String(data.get("seat","")).is_empty():
		var issue := mount(WorldEntities.resolve(facility,data.seat) as VehicleModule, true)
		if issue.is_empty(): seated_neutral = data.get("seated_neutral",false)
		return issue
	return ""
