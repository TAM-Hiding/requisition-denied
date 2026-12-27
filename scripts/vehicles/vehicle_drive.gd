class_name VehicleDrive
extends Node
## The fastening island remains the sole Jolt chassis. Wheel contact forces,
## including reactions on loose cargo/supports, are applied at their patches.

const STANDBY_W := MachinePower.STANDBY_W
const MAX_SPEED := 5.7
const ROLLING_DAMP_PER_SECOND := 0.07
const PRECISION_FACTOR := 0.25
const MAX_YAW := 1.05
const TIRE_GRIP := 0.78
const COMMAND_AGE := 0.25
const PARK_LINEAR_LIMIT := 0.16
const PARK_ANGULAR_LIMIT := 0.18
const PARK_FLEX_M := 0.009
const UP_ALIGNMENT := 0.70
var _facility: Node
var _fastening: FasteningSystem
var _revision := -1
var _dirty := true
var _islands := {}
var commissioned_clusters: Array[VehicleModule] = []
var _commands := {}
var _park_after_stop := {}
var _clock := 0.0
var _seated: VehicleModule
var _occupant_kg := 0.0
var _ballast_root: RigidBody3D
var _unlocked_roots := {}
var _rolling_damping := {}
var _operator_cluster: VehicleModule

func configure(facility: Node) -> void:
	_facility = facility
	_fastening = facility.fastening
	get_tree().node_added.connect(_membership_changed)
	get_tree().node_removed.connect(_membership_changed)
	set_physics_process(true)

func _membership_changed(node: Node) -> void:
	if node is MachineComponent:
		_dirty = true

func _exit_tree() -> void:
	_restore_rotation({})
	_remove_ballast()

func refresh() -> void:
	_dirty = true
	_sync()

func _sync() -> void:
	if not is_instance_valid(_fastening):
		return
	if _revision == _fastening.topology_revision and not _dirty:
		# Repairs and failures can change authority without changing joints.
		for cached: Dictionary in _islands.values():
			if cached.installed and cached.clusters.size() == 1:
				var sole: MachineComponent = cached.clusters[0]
				if sole.functional() != is_instance_valid(cached.cluster):
					_dirty = true
					break
		if not _dirty:
			return
	if _revision != _fastening.topology_revision:
		# FasteningSystem.rebuild restored every root's uncombined mass first.
		_ballast_root = null
		# Inputs are transient. A split and rejoin can both happen before
		# the next tick, even when the final member list looks identical.
		_commands.clear()
	var old := _islands
	var live_wheels := {}
	var rolling_roots := {}
	_islands = {}
	commissioned_clusters.clear()
	_revision = _fastening.topology_revision
	_dirty = false
	for assembly: Dictionary in _facility.machines.assemblies():
		# Passive stock and loose packs remain inspectable without a drive.
		if assembly.clusters.is_empty():
			continue
		var root := assembly.root as PhysicsBody3D
		var data := _empty(root)
		data.merge(assembly, true)
		if root is RigidBody3D and not root.freeze and data.installed and not data.wheels.is_empty():
			rolling_roots[root] = true
			if root.lock_rotation:
				_unlocked_roots[root] = true
				root.lock_rotation = false
		if is_instance_valid(data.cluster):
			data.authority_rank = _rank(data)
		for wheel in data.wheels:
			live_wheels[wheel] = true
		if old.has(root) and old[root].cluster == data.cluster:
			for key in ["audio_due","running","low_power","roller_at"]:
				data[key] = old[root][key]
		if is_instance_valid(data.cluster) and data.installed:
			for cell in data.batteries:
				if not old.has(root) or not old[root].batteries.has(cell):
					FacilitySound.play(cell,&"switch",0.34)
		_islands[root] = data
		if data.installed and is_instance_valid(data.cluster) and data.wheels.size() >= 2:
			commissioned_clusters.append(data.cluster)
		if data.cluster and data.installed and not data.wheels.is_empty() and data.cluster.park_on_commission:
			data.cluster.park_on_commission = false
			if data.cluster.parking_brake and not _slow_for_park(data):
				data.cluster.parking_brake = false
				_park_after_stop[data.cluster] = true
		_supply(data, 1.0 / Engine.physics_ticks_per_second)
		_drive_fault(data)
		_status(data)
		_select_state(data,_commands.get(data.cluster,{}))
	_restore_rotation(rolling_roots)
	for data: Dictionary in old.values():
		for wheel in data.wheels:
			if is_instance_valid(wheel) and not live_wheels.has(wheel):
				FacilitySound.loop(wheel,&"vehicle_motor",0.0)
	for cluster in _commands.keys():
		if not is_instance_valid(cluster) or configuration_cached(cluster).cluster != cluster:
			_commands.erase(cluster)
	for cluster in _park_after_stop.keys():
		if not is_instance_valid(cluster) or configuration_cached(cluster).cluster != cluster:
			_park_after_stop.erase(cluster)
	if _occupant_kg > 0.0 and not is_instance_valid(_seated):
		set_operator(null,0.0)
	if is_instance_valid(_seated):
		var seat_config := configuration_cached(_seated)
		if seat_config.cluster == _operator_cluster and is_instance_valid(_operator_cluster):
			_add_ballast(seat_config)
		else:
			set_operator(_seated,0)

func can_roll_under_push(body: RigidBody3D) -> bool:
	var data: Dictionary = _islands.get(body,{})
	return int(data.get("grounded",0)) >= 2 and not body.has_meta(CraneRigging.ATTACHED_META)

func saved_rotation_locked(body: RigidBody3D) -> bool:
	return _unlocked_roots.has(body) or body.lock_rotation

func _restore_rotation(rolling_roots: Dictionary) -> void:
	for body in _rolling_damping.keys():
		if not rolling_roots.has(body):
			_restore_damping(body)
	for body in _unlocked_roots.keys():
		if not rolling_roots.has(body):
			if is_instance_valid(body) and not body.has_meta(CraneRigging.ATTACHED_META):
				body.lock_rotation = true
			_unlocked_roots.erase(body)

func _restore_damping(body) -> void:
	if _rolling_damping.has(body):
		if is_instance_valid(body):
			var authored: Dictionary = _rolling_damping[body]
			body.linear_damp = authored.amount
			body.linear_damp_mode = authored.mode
		_rolling_damping.erase(body)

func _rank(data: Dictionary) -> int:
	var cluster: VehicleModule = data.cluster
	var axes: Array[Vector3] = []
	for wheel: VehicleModule in data.wheels:
		var direction := (-wheel.global_basis.z+wheel.global_basis.x*wheel.handedness).normalized()
		var arm := wheel.global_position-cluster.global_position
		var wrench := Vector3(direction.dot(cluster.global_basis.x),direction.dot(-cluster.global_basis.z),
			direction.dot(-cluster.global_basis.y.cross(arm)))
		for axis in axes:
			wrench -= axis*wrench.dot(axis)
		if wrench.length() > 0.035:
			axes.append(wrench.normalized())
		if axes.size() == 3:
			break
	return axes.size()

func _empty(root: PhysicsBody3D) -> Dictionary:
	return {"root":root,"cluster":null,"clusters":[],"wheels":[],"casters":[],"batteries":[],"seats":[],
		"installed":false,"authority_rank":0,"powered":false,"status":"CONTROL CLUSTER OFFLINE","mass_kg":0.0,"occupant_kg":0.0,
		"controlled":false,"demand_w":0.0,"charge_wh":0.0,"capacity_wh":0.0,"power_w":0.0,"available_w":0.0,"traction_n":0.0,
		"applied_n":0.0,"grounded":0,"slip":0.0,"power_limited":false,"mode":"idle","translation":Vector2.ZERO,
		"parking_brake":false,"operating_state":"Neutral","parking_force_n":0.0,"parking_capacity_n":0.0,
		"parking_slip":0.0,"tire_flex":{},"yaw":0.0,"brake":false,"fault":"","audio_due":0.0,"running":false,"low_power":false,"roller_at":0.0,"wheel_loads":{}}

func configuration_cached(part: VehicleModule) -> Dictionary:
	var root := _fastening.physics_root(part)
	if _islands.has(root):
		return _islands[root]
	for candidate: Dictionary in _islands.values():
		if part in candidate.members: return candidate
	return _empty(root)

func configuration(part: VehicleModule) -> Dictionary:
	_sync()
	if not is_instance_valid(part):
		return _empty(null)
	var data := configuration_cached(part)
	# Inputs, assignment capture and inspection can run between physics ticks.
	if data.installed:
		_supply(data, 1.0 / Engine.physics_ticks_per_second)
		_drive_fault(data)
		_status(data)
	return data

func command(cluster: VehicleModule, translation: Vector2, yaw: float, brake := false, mode := "manual") -> void:
	var data := configuration(cluster)
	if not is_instance_valid(cluster) or data.cluster != cluster or not translation.is_finite() or not is_finite(yaw):
		return
	if not data.powered:
		_commands.erase(cluster)
		return
	if cluster == _operator_cluster and mode == "autonomous":
		return
	if not brake and (not translation.is_zero_approx() or not is_zero_approx(yaw)):
		if cluster.parking_brake or _park_after_stop.has(cluster):
			set_parking_brake(cluster,false)
	_commands[cluster] = {"translation":translation.limit_length(1.0),"yaw":clampf(yaw,-1,1),
		"brake":brake,"mode":mode,"at":_clock}

func parking_requested(cluster: VehicleModule) -> bool:
	if not _park_after_stop.has(cluster): return false
	var data := configuration(cluster)
	return _park_after_stop.has(cluster) and data.cluster == cluster and data.installed and not data.wheels.is_empty()

func set_parking_brake(cluster: VehicleModule, engaged: bool) -> bool:
	var data := configuration(cluster)
	if not is_instance_valid(cluster) or data.cluster != cluster or not data.installed or data.wheels.is_empty():
		return false
	_commands.erase(cluster)
	if engaged and not cluster.parking_brake and not _slow_for_park(data):
		_park_after_stop[cluster] = true
	else:
		_park_after_stop.erase(cluster)
		cluster.parking_brake = engaged
		if not engaged:
			data.tire_flex.clear()
	_select_state(data,{})
	return true

func _slow_for_park(data: Dictionary) -> bool:
	var body := data.root as RigidBody3D
	return body == null or (body.linear_velocity.length() <= PARK_LINEAR_LIMIT and body.angular_velocity.length() <= PARK_ANGULAR_LIMIT)

func _select_state(data: Dictionary, cmd: Dictionary) -> void:
	var cluster := data.cluster as VehicleModule
	data.translation = cmd.get("translation",Vector2.ZERO)
	data.yaw = cmd.get("yaw",0.0)
	data.brake = cmd.get("brake",false)
	data.mode = cmd.get("mode","idle")
	if cluster and _park_after_stop.has(cluster):
		if not data.installed or data.wheels.is_empty():
			# The braking job belonged to the former drive assembly.
			_park_after_stop.erase(cluster)
		elif _slow_for_park(data):
			cluster.parking_brake = true
			_park_after_stop.erase(cluster)
		else:
			data.brake = true
	data.parking_brake = cluster != null and cluster.parking_brake and data.installed and not data.wheels.is_empty()
	if data.parking_brake or data.brake:
		data.translation = Vector2.ZERO
		data.yaw = 0.0
	if data.parking_brake:
		data.brake = false
		data.operating_state = "Parked"
	elif data.brake:
		data.operating_state = "Braking"
	elif data.powered and (not data.translation.is_zero_approx() or not is_zero_approx(data.yaw)):
		data.operating_state = "Drive"
	else:
		data.operating_state = "Neutral"

func clear_command(cluster: VehicleModule) -> void:
	_commands.erase(cluster)

func set_operator(seat: VehicleModule, mass_kg: float) -> void:
	if mass_kg <= 0.0 or not is_finite(mass_kg) or not is_instance_valid(seat):
		_remove_ballast()
		if is_instance_valid(_seated):
			_seated.occupant_kg = 0.0
		_seated = null
		_operator_cluster = null
		_occupant_kg = 0.0
		return
	var data := configuration(seat)
	if not data.seats.has(seat) or not is_instance_valid(data.cluster) or not data.root is RigidBody3D:
		return
	if _seated == seat and is_equal_approx(mass_kg,_occupant_kg) and _ballast_root == data.root:
		return
	_remove_ballast()
	if is_instance_valid(_seated):
		_seated.occupant_kg = 0.0
	_seated = seat
	seat.occupant_kg = mass_kg
	_operator_cluster = data.cluster
	_occupant_kg = mass_kg
	_add_ballast(data)

func _add_ballast(data: Dictionary) -> void:
	if is_instance_valid(_ballast_root) or not data.root is RigidBody3D or data.root.freeze:
		return
	_ballast_root = data.root
	_ballast_root.mass += _occupant_kg
	_ballast_root.sleeping = false

func _remove_ballast() -> void:
	if is_instance_valid(_ballast_root) and _revision == _fastening.topology_revision:
		_ballast_root.mass = maxf(0.1,_ballast_root.mass-_occupant_kg)
	_ballast_root = null

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_fastening) or ("world_ready" in _facility and not _facility.world_ready):
		return
	_clock += delta
	_sync()
	_facility.robotics.begin_balance(_islands)
	for data: Dictionary in _islands.values():
		if is_instance_valid(data.root) and not data.root.is_queued_for_deletion():
			_step(data,delta)

func _supply(data: Dictionary, delta: float) -> void:
	MachinePower.sample(data, delta)
	data.occupant_kg = _occupant_kg if data.root == _ballast_root else 0.0
	data.mass_kg = 0.0
	for island in data.get("roots",[data.root]):
		if island is RigidBody3D: data.mass_kg += island.mass

## Extend the generic snapshot only for this capability. Contact and rank
## affect practical performance without promising movement on every surface.
func describe_drive(snapshot: Dictionary) -> void:
	var data := configuration(snapshot.cluster)
	if data.cluster != snapshot.cluster:
		return
	snapshot.power_w = data.power_w
	snapshot.demand_w = data.demand_w
	if not snapshot.controlled or snapshot.wheels.is_empty():
		return
	snapshot.grounded = data.grounded
	snapshot.authority_rank = data.authority_rank
	snapshot.status = data.status
	if data.powered:
		snapshot.capabilities.append("Ground locomotion")

func _drive_fault(data: Dictionary) -> void:
	data.fault = ""
	if is_instance_valid(data.cluster):
		for wheel: VehicleModule in data.wheels:
			if _fastening.physics_root(wheel) != data.root:
				data.fault = "FIT WHEELS TO CONTROLLER CHASSIS"
				return
			if not wheel.functional():
				data.fault = "DRIVE MODULE OFFLINE"
				return
			if wheel.global_basis.y.dot(data.cluster.global_basis.y) < UP_ALIGNMENT:
				data.fault = "DRIVE MODULE ORIENTATION INVALID"
				return

func _status(data: Dictionary) -> void:
	var status := "READY"
	if data.clusters.size() > 1:
		status = "CONFLICTING CONTROL CLUSTERS"
	elif not data.installed or not data.cluster or data.cluster.definition.condition.to_lower() == "broken":
		status = "CONTROL CLUSTER OFFLINE"
	elif _fastening.structural_anchor(data.cluster) != null or not data.root is RigidBody3D or data.root.freeze:
		status = "VEHICLE STRUCTURALLY ANCHORED"
	elif data.batteries.is_empty():
		status = "NO POWER SOURCE"
	elif not data.controlled:
		status = "BATTERY DEPLETED" if data.charge_wh <= 0.0 else (
			"CHECK PACK OR CONTACTS" if data.usable_wh <= 0.0 else "INSUFFICIENT POWER")
	elif data.wheels.is_empty():
		status = "NO DRIVE MODULES"
	elif data.fault != "":
		status = data.fault
	data.powered = status == "READY"
	if data.powered and data.grounded == 0:
		status = "INSUFFICIENT TRACTION"
	elif data.powered and data.authority_rank < 3:
		status = "LIMITED DRIVE AUTHORITY"
	data.status = status

func _step(data: Dictionary, delta: float) -> void:
	_supply(data,delta)
	_facility.robotics.balance(data,delta)
	var cluster := data.cluster as VehicleModule
	var root := data.root as RigidBody3D
	_drive_fault(data)
	_status(data)
	if not data.powered:
		_commands.erase(cluster)
	var cmd: Dictionary = _commands.get(cluster,{})
	if not cmd.is_empty() and _clock-float(cmd.at) > COMMAND_AGE:
		if cmd.mode in ["manual","autonomous","stop"] and not cluster.parking_brake and (cmd.brake or not cmd.translation.is_zero_approx() or not is_zero_approx(cmd.yaw)):
			_park_after_stop[cluster] = true
		_commands.erase(cluster)
		cmd = {}
	_select_state(data,cmd)
	data.parking_force_n = 0.0
	data.parking_capacity_n = 0.0
	data.parking_slip = 0.0
	data.traction_n = 0.0
	data.applied_n = 0.0
	data.grounded = 0
	data.slip = 0.0
	data.wheel_loads.clear()
	data.power_w = 0.0
	data.demand_w = 0.0
	data.power_limited = data.controlled and data.oem_demand > data.oem_w + .001
	if not is_instance_valid(root) or root.freeze:
		if cluster:
			data.demand_w = STANDBY_W + data.oem_demand
			MachinePower.draw(data, STANDBY_W + data.oem_w, delta)
		_audio(data,false)
		return
	var state := PhysicsServer3D.body_get_direct_state(root.get_rid())
	if state == null:
		return
	var center := root.global_transform*state.center_of_mass_local
	if root == _ballast_root and is_instance_valid(_seated) and not root.has_meta(CraneRigging.ATTACHED_META):
		# Additional mass is already in Jolt. Move only its gravity moment
		# from the combined body's center to the rider's seat.
		root.apply_torque((_seated.to_global(_seated.rider_center())-center).cross(state.total_gravity*_occupant_kg))
	var patches := []
	var contacts: int = data.wheels.size()+data.casters.size()
	for wheel: VehicleModule in data.wheels+data.casters:
		# A wheel on a moving link cannot transmit its suspension force
		# directly to the controller island.
		if _fastening.physics_root(wheel) != root: continue
		var patch := _contact(root,state,wheel,contacts,delta)
		data.wheel_loads[String(wheel.definition.object_id)] = patch.normal_n
		if wheel.module_kind == "wheel":
			patches.append(patch)
			if patch.normal_n > 1.0:
				data.grounded += 1
				data.traction_n += patch.normal_n*patch.grip
	if data.grounded > 0 and not root.has_meta(CraneRigging.ATTACHED_META):
		# Loose shop stock uses heavy linear damping. Tire-supported rolling
		# has its own resistance; retain the authored setting for release.
		if not _rolling_damping.has(root):
			_rolling_damping[root] = {"amount":root.linear_damp,"mode":root.linear_damp_mode}
			# Tire losses are applied at each patch. Use the measured rolling
			# coefficient in place of the default airborne/world damping.
			root.linear_damp = minf(state.total_linear_damp,ROLLING_DAMP_PER_SECOND)
			root.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	else:
		_restore_damping(root)
	_status(data)
	for controller: VehicleModule in data.clusters:
		if is_instance_valid(controller.indicator):
			var lit := &"teal" if data.powered else &"red"
			controller.indicator.material_override = FacilityPalette.get_surface(lit)
	var request := Vector3.ZERO
	var spin := Vector3.ZERO
	if data.powered:
		request = (cluster.global_basis.x*data.translation.x-cluster.global_basis.z*data.translation.y)*MAX_SPEED
		spin = -cluster.global_basis.y*float(data.yaw)*MAX_YAW
	var driving: bool = data.powered and (not request.is_zero_approx() or not spin.is_zero_approx())
	if driving or (data.powered and data.brake):
		_allocate(patches,cluster,state,center,request,spin)
	var mechanical_w := 0.0
	var copper_w := 0.0
	var idle_w := 0.0
	for patch: Dictionary in patches:
		var wheel := patch.wheel as VehicleModule
		var desired := (request+spin.cross(wheel.global_position-center)).dot(patch.axis)
		var motor: float = patch.get("motor",0.0)
		var limit := minf(wheel.motor_force_n,wheel.power_w/maxf(0.25,absf(patch.speed)))
		motor = clampf(motor,-limit,limit)
		var grip_n: float = patch.normal_n*patch.grip
		var force := clampf(motor,-grip_n,grip_n)
		patch.force = force
		var slip := absf(motor-force)/maxf(1.0,wheel.motor_force_n)
		data.slip = maxf(data.slip,slip)
		patch.rolling_speed = lerpf(patch.speed,desired,slip) if driving else float(patch.speed)
		# Motor copper losses persist at stall; free-spinning wheels use only
		# bearing/gear loss. Mechanical work is measured at the contact speed.
		# Opposing torque dissipates chassis energy through the motor
		# brake. No regenerated energy is credited to a battery.
		mechanical_w += maxf(0.0,force*patch.speed)/0.80
		copper_w += wheel.power_w*0.38*pow(force/maxf(wheel.motor_force_n,1.0),2.0)
		if driving:
			idle_w += 4.0+slip*6.0
	var controller_w: float = STANDBY_W + data.oem_w if is_instance_valid(cluster) and cluster.functional() else 0.0
	# Report requested motor power before the electronics limit effort.
	var requested_w: float = STANDBY_W + data.oem_demand if cluster else 0.0
	data.demand_w = requested_w + idle_w + mechanical_w + copper_w
	var standby := minf(controller_w, data.available_w)
	idle_w = minf(idle_w,maxf(0.0,data.available_w-standby))
	var budget := maxf(0.0,data.available_w-standby-idle_w)
	var scale := 1.0
	if mechanical_w+copper_w > budget:
		# Motor work scales with force, winding loss with current squared.
		# Solve the positive root for the common torque fraction under load.
		scale = 2.0*budget/maxf(0.000001,mechanical_w+sqrt(mechanical_w*mechanical_w+4.0*copper_w*budget))
	data.power_limited = data.power_limited or scale < 0.995
	MachinePower.draw(data, standby + idle_w + mechanical_w*scale + copper_w*scale*scale, delta)
	for patch: Dictionary in patches:
		var wheel := patch.wheel as VehicleModule
		var applied: float = patch.force*scale
		var resistance := clampf(-float(patch.speed)*2.0,-patch.normal_n*0.018,patch.normal_n*0.018)
		if data.parking_brake:
			_park_contact(root,patch,data,delta)
			patch.rolling_speed = 0.0
		else:
			_pair(root,patch,patch.axis*(applied+resistance))
		data.applied_n += absf(applied)
		wheel.animate_wheel(-patch.rolling_speed/maxf(wheel.wheel_radius*0.7071,0.01),delta)
	_audio(data,driving)

## Each column of A gives a wheel's lateral force, forward force and yaw
## moment about the actual Jolt center. The regularized three-axis solve
## projects the request onto the available directions on incomplete rigs.
func _allocate(patches: Array, cluster: VehicleModule, state: PhysicsDirectBodyState3D,
		center: Vector3, requested: Vector3, spin: Vector3) -> void:
	var up := cluster.global_basis.y
	var right := cluster.global_basis.x
	var forward := -cluster.global_basis.z
	var span := 0.12
	for patch: Dictionary in patches:
		span = maxf(span,((patch.wheel as VehicleModule).global_position-center).slide(up).length())
	var gram := Basis.IDENTITY.scaled(Vector3.ONE*0.15)
	var capacity := 0.0
	for patch: Dictionary in patches:
		var wheel := patch.wheel as VehicleModule
		var axis: Vector3 = patch.axis
		var arm: Vector3 = patch.point-center
		var wrench := Vector3(axis.dot(right),axis.dot(forward),-up.dot(arm.cross(axis))/span)
		patch.wrench = wrench
		if patch.normal_n <= 1.0:
			continue
		capacity += wheel.motor_force_n
		gram.x += wrench*wrench.x*wheel.motor_force_n
		gram.y += wrench*wrench.y*wheel.motor_force_n
		gram.z += wrench*wrench.z*wheel.motor_force_n
	var velocity_error := (requested-state.linear_velocity).slide(up)/0.64
	velocity_error = velocity_error.limit_length(1.0)
	var yaw_error := clampf((state.angular_velocity-spin).dot(up)/0.60,-1.0,1.0)
	var demand := Vector3(velocity_error.dot(right),velocity_error.dot(forward),yaw_error)
	var solution := gram.inverse() * (demand*capacity*0.7071)
	var largest := 1.0
	for patch: Dictionary in patches:
		var fraction: float = patch.wrench.dot(solution)
		largest = maxf(largest,absf(fraction))
		patch.motor = fraction*(patch.wheel as VehicleModule).motor_force_n
	for patch: Dictionary in patches:
		patch.motor /= largest

func _contact(root: RigidBody3D, state: PhysicsDirectBodyState3D, wheel: VehicleModule, count: int, delta: float) -> Dictionary:
	var up := wheel.global_basis.y.normalized()
	var forward := -wheel.global_basis.z.normalized()
	var axle := wheel.global_basis.x.normalized()
	var patch := {"wheel":wheel,"axis":(forward+wheel.handedness*axle).normalized(),"normal_n":0.0,
		"speed":0.0,"point":wheel.global_position,"other":null,"grip":TIRE_GRIP}
	var ray := PhysicsRayQueryParameters3D.create(wheel.global_position+up*0.005,
		wheel.global_position-up*(wheel.wheel_radius+0.001),1,[root.get_rid()])
	var hit := root.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.dot(up) < 0.55:
		return patch
	var normal: Vector3 = hit.normal
	var point: Vector3 = hit.position
	var other := hit.collider as RigidBody3D
	var velocity := state.linear_velocity+state.angular_velocity.cross(point-root.global_transform*state.center_of_mass_local)
	if is_instance_valid(other):
		velocity -= ContactPush.point_velocity(other,point)
	var compression := maxf(0.0,wheel.wheel_radius-(wheel.global_position-point).dot(up))
	var supported_mass := root.mass/maxi(1,count)
	if is_instance_valid(other) and not other.freeze:
		var opposing_mass := ContactPush.effective_mass(other,point,normal)
		supported_mass = 1.0/(1.0/supported_mass+1.0/opposing_mass)
	var stiffness := 130000.0*(wheel.wheel_radius/0.17)
	var damping := 1.6*sqrt(stiffness*supported_mass)
	var vn := velocity.dot(normal)
	var divisor := 1.0 + delta*(damping+delta*stiffness)/supported_mass
	var load_n := maxf(0.0,(compression*stiffness-(damping+delta*stiffness)*(vn+state.total_gravity.dot(normal)*delta))/divisor)
	# The finite deflection band ends at a solid collision tread for severe overloads.
	load_n = minf(load_n,stiffness*0.032)
	patch.normal_n = load_n
	patch.surface = hit.collider
	patch.normal = normal
	patch.velocity = velocity
	patch.other = other
	patch.point = point
	patch.axis = (forward+wheel.handedness*axle).slide(normal).normalized()
	patch.speed = velocity.dot(patch.axis)
	var surface: Object = hit.collider
	if surface is PhysicsBody3D and "physics_material_override" in surface and surface.physics_material_override != null:
		patch.grip *= clampf(surface.physics_material_override.friction,0.0,1.0)
	_pair(root,patch,normal*load_n)
	return patch

## An engaged wheel can flex at its contact patch before its traction limit.
## Measure patch movement relative to the struck body, including displacement
## from external contact impulses. Losing contact clears elastic deformation.
func _park_contact(root: RigidBody3D, patch: Dictionary, data: Dictionary, delta: float) -> void:
	var wheel := patch.wheel as VehicleModule
	var limit := minf(patch.normal_n*patch.grip,3.7*wheel.motor_force_n)
	if limit <= 0.01:
		data.tire_flex.erase(wheel)
		return
	var forward := (-wheel.global_basis.z).slide(patch.normal).normalized()
	var side := forward.cross(patch.normal).normalized()
	var velocity := Vector2(patch.velocity.dot(forward),patch.velocity.dot(side))
	var memory: Dictionary = data.tire_flex.get(wheel,{})
	var support := patch.surface as PhysicsBody3D
	var travel := velocity*delta
	if memory.get("surface") == support.get_rid():
		var shift: Vector3 = patch.point-support.to_global(memory.point)
		travel = memory.travel+Vector2(shift.dot(forward),shift.dot(side))
	travel = travel.limit_length(PARK_FLEX_M)
	var stiffness := limit/PARK_FLEX_M
	var mass_share := root.mass/maxi(data.wheels.size()+data.casters.size(),1)
	var damping := minf(1.3*sqrt(stiffness*mass_share),0.55*mass_share/delta)
	var force := -stiffness*travel-damping*velocity
	# The locked shaft resists the driven diagonal. Its independent roller
	# still yields along the other diagonal and during lateral scrub.
	var driven := Vector2(1.0,wheel.handedness).normalized()
	var roller := driven.orthogonal()
	var use := Vector2(force.dot(driven)/limit,force.dot(roller)/(0.64*limit)).length()
	use = maxf(use,absf(force.y)/(0.52*limit))
	if use > 1.0:
		force /= use
		data.parking_slip = maxf(data.parking_slip,1.0-1.0/use)
	data.parking_force_n += force.length()
	data.parking_capacity_n += limit
	data.tire_flex[wheel] = {"surface":support.get_rid(),"point":support.to_local(patch.point),"travel":travel}
	_pair(root,patch,forward*force.x+side*force.y)

func _pair(root: RigidBody3D, patch: Dictionary, force: Vector3) -> void:
	if force.is_zero_approx():
		return
	root.apply_force(force,patch.point-root.global_position)
	var other := patch.other as RigidBody3D
	if is_instance_valid(other) and not other.freeze:
		other.apply_force(-force,patch.point-other.global_position)

func _audio(data: Dictionary, driving: bool) -> void:
	if driving != data.running and is_instance_valid(data.cluster):
		FacilitySound.play(data.cluster,&"motor_start" if driving else &"motor_stop",0.42)
		if not driving and data.brake:
			FacilitySound.play(data.cluster,&"brake",0.37)
	if driving and data.grounded > 0 and data.slip > 0.38 and _clock >= float(data.roller_at):
		FacilitySound.play(data.wheels.front(),&"roller_contact",0.22+0.22*data.slip)
		data.roller_at = _clock+0.55
	data.running = driving
	if data.power_limited and not data.low_power and is_instance_valid(data.cluster):
		FacilitySound.play(data.cluster,&"latch",0.18)
	data.low_power = data.power_limited
	if _clock < float(data.audio_due):
		return
	data.audio_due = _clock+0.13
	for wheel: VehicleModule in data.wheels:
		var amount := clampf(0.20+float(data.applied_n)/maxf(1.0,data.wheels.size()*wheel.motor_force_n)*0.7,0.0,1.0) if driving else 0.0
		FacilitySound.loop(wheel,&"vehicle_motor",amount)
