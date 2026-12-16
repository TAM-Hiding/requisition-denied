class_name OemPilot
extends RefCounted
## One Development operator owns a VC, independently of the optical feed.
## All key and grip state disappears with the live session.
const PAIRS := [[KEY_J,KEY_L],[KEY_I,KEY_K],[KEY_U,KEY_O]]
var optics: Node
var control: VehicleModule
var arm: VehicleModule
var move := Vector2.ZERO
var yaw := 0.0
var boost := false
var crouch := false
var jump := false
var status := ""
var held: PhysicsBody3D
var aim_assist := false
var _aim_body: PhysicsBody3D
var _aim_point := Vector3.ZERO
var _aim_time := 0.0
var _anchor := Vector3.ZERO
var _offset := Vector3.ZERO
var _keys := {}
var _steering := 0.0
var _action := 0
var _arms: Array[VehicleModule] = []
var _revision := 0
var _has_legs := false
var _reachable := ""

func _init(host: Node) -> void:
	optics = host

func start(part: VehicleModule) -> String:
	if not (OS.is_debug_build() or String(ProjectSettings.get_setting("application/config/version","")).ends_with("-dev")):
		return "Development controls unavailable"
	if optics.active() or not is_instance_valid(part): return "Finish the current operation"
	var machine: Dictionary = optics.world.machines.describe(part)
	if not machine.controlled or not machine.oem_powered: return "Fit one healthy controller and a charged pack"
	if machine.owner != "Idle": return "Stop the current operator or route first"
	var primary: VehicleModule = optics.primary(machine)
	if not primary: return "Install an optical package"
	var issue: String = optics.start(primary)
	if not issue.is_empty(): return issue
	control = machine.cluster
	_refresh(machine)
	return ""

func _refresh(machine: Dictionary) -> void:
	_arms.clear()
	_has_legs = machine.roles.has(&"leg")
	for part: VehicleModule in machine.roles.get(&"arm",[]):
		if part.functional(): _arms.append(part)
	_arms.sort_custom(func(a,b): return WorldEntities.id_for(a).naturalnocasecmp_to(WorldEntities.id_for(b)) < 0)
	if arm not in _arms: _select(0)

func _select(index: int) -> void:
	_release()
	# A newly selected wrist never inherits a held jog command.
	for pair in PAIRS:
		for key in pair: _keys.erase(key)
	_action = 0
	arm = null if _arms.is_empty() else _arms[index%_arms.size()]
	status = "Jaw ready" if arm else "No powered arm"

func _release() -> void:
	_reachable = ""
	held = null
	_aim_body = null
	_aim_time = 0.
	_anchor = Vector3.ZERO
	_offset = Vector3.ZERO

func clear() -> void:
	if is_instance_valid(control):
		optics.world.vehicle_drive.clear_command(control)
		optics.world.vehicle_drive.set_parking_brake(control,true)
	control = null
	_arms.clear()
	_select(0)
	_keys.clear()
	move = Vector2.ZERO
	yaw = 0
	_steering = 0
	boost = false
	crouch = false
	jump = false
	status = ""
	aim_assist = false

func _axis(negative: int,positive: int) -> float:
	return float(_keys.has(positive))-float(_keys.has(negative))

func route(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if optics.external:
			optics.orbit_motion(event.relative)
			return
		optics.tilt(event.relative.y)
		_steering = clampf(_steering+event.relative.x*.015,-1,1)
		return
	if not event is InputEventKey or event.echo: return
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if event.pressed:
		if event.ctrl_pressed or event.meta_pressed: return
		_keys[key] = true
		match key:
			KEY_TAB:
				if _arms.size(): _select(_arms.find(arm)+1)
			KEY_SPACE: jump = true
			KEY_F:
				aim_assist = not aim_assist
				_aim_body = null
				_aim_time = 0.
				_action = 0
				status = "Aim reach" if aim_assist else "Manual joints"
			KEY_G,KEY_E:
				if is_instance_valid(held):
					if key != KEY_G: return
					_release()
					status = "Released"
				elif arm:
					_action = key
	else:
		_keys.erase(key)
	move = Vector2(_axis(KEY_A,KEY_D),_axis(KEY_S,KEY_W)).limit_length()
	crouch = _keys.has(KEY_ALT)
	boost = _keys.has(KEY_SHIFT)

func working() -> bool:
	if not is_instance_valid(arm): return false
	if is_instance_valid(held) or _action: return true
	for pair in PAIRS:
		if _axis(pair[0],pair[1]) != 0: return true
	return false

func readout() -> String:
	var text := status
	if is_instance_valid(arm):
		text = "Arm %d/%d · %s · %s" % [_arms.find(arm)+1,_arms.size(),WorldEntities.id_for(arm),status]
		if held is RigidBody3D: text += "\n%.1f kg · G Release" % held.mass
		elif is_instance_valid(held): text += "\nSurface grip · G Release"
		elif _reachable: text += "\nAt jaw · "+_reachable
	if _has_legs: text += "\n"+optics.world.robotics.gait.status
	return text

func tick(machine: Dictionary,scale: float,delta: float) -> void:
	if not is_instance_valid(control) or machine.cluster != control or machine.owner != "Remote pilot" or not machine.controlled or not machine.oem_powered:
		optics.finish()
		return
	yaw = clampf(_axis(KEY_Q,KEY_R)+_steering,-1,1)
	_steering = move_toward(_steering,0,delta*5)
	_refresh(machine)
	if not is_instance_valid(arm): return
	if scale <= .001 or not arm.functional():
		_release()
		_action = 0
		status = "Insufficient arm power"
		return
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	for i in PAIRS.size():
		var drive := _axis(PAIRS[i][0],PAIRS[i][1])
		if drive == 0: continue
		_aim_body = null
		_aim_time = 0.
		_action = 0
		if rig.targets.is_empty():
			for j in rig.angles.size():
				var span := OemLimbs.limits(arm.stage,true,j)
				rig.targets.append(clampf(rig.angles[j],span.x,span.y))
		var limits := OemLimbs.limits(arm.stage,true,i)
		rig.targets[i] = clampf(rig.targets[i]+drive*scale*delta*55,limits.x,limits.y)
		if not held: status = "Joint %d · %.0f°" % [i+1,rig.targets[i]]
	var palm := rig.datum as Marker3D
	var jaw := optics.world.fastening.physics_root(rig.joints.back()) as RigidBody3D
	if not jaw:
		_release()
		_action = 0
		return
	if not is_instance_valid(held):
		if aim_assist and _action:
			if not is_instance_valid(_aim_body):
				if _aim_time > 0.:
					status = "Aim target lost"
					_aim_time = 0.
					_action = 0
				else: _begin_reach(machine)
			if is_instance_valid(_aim_body):
				_aim_time -= delta
				var target := _aim_body.to_global(_aim_point)
				# The real jaw must still contact the requested object.
				_reach_pose(rig,target,scale,delta)
				if not _contact(machine,palm,jaw,_aim_body):
					if _aim_time > 0.: return
					status = "Reach blocked or outside joint envelope"
				_aim_body = null
				_aim_time = 0.
		else:
			_contact(machine,palm,jaw)
		_action = 0
	if is_instance_valid(held): _pull(palm,jaw,scale,delta)

func _begin_reach(machine: Dictionary) -> void:
	var view: Camera3D = optics.camera
	var exclude: Array[RID] = []
	for body in machine.roots: exclude.append(body.get_rid())
	var query := PhysicsRayQueryParameters3D.create(view.global_position,view.global_position-view.global_basis.z*8.,1|2,exclude)
	var hit := view.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or not hit.collider is PhysicsBody3D:
		status = "No aim target"
		_action = 0
		return
	_aim_body = hit.collider
	_aim_point = _aim_body.to_local(hit.position)
	_aim_time = 2.5
	status = "Reaching · physical joint limits"

## Planar CCD uses the real mounting transforms and mechanical travel.
## No body is moved directly; only rate-limited servo setpoints are issued.
func _reach_pose(rig: Dictionary, target: Vector3, scale: float, delta: float) -> void:
	var angles: Array = rig.angles.duplicate()
	var axis := Vector3.FORWARD*float(rig.hand)
	var local_target := arm.to_local(target)
	var tip: Vector3 = rig.datum.position + Vector3.UP*.015
	for iteration in 9:
		for i in range(angles.size()-1,-1,-1):
			var pose := Transform3D.IDENTITY
			var pivot := Transform3D.IDENTITY
			for j in angles.size():
				pose *= OemLimbs.anchor(arm.stage,true,j)
				if i == j: pivot = pose
				pose.basis *= Basis(axis,deg_to_rad(angles[j]))
			var hinge_axis := pivot.basis*axis
			var a := (pose*tip-pivot.origin).slide(hinge_axis)
			var b := (local_target-pivot.origin).slide(hinge_axis)
			if a.length_squared()<.000001 or b.length_squared()<.000001: continue
			var limits := OemLimbs.limits(arm.stage,true,i)
			angles[i] = clampf(angles[i]+rad_to_deg(a.signed_angle_to(b,hinge_axis)),limits.x,limits.y)
	if rig.targets.is_empty(): rig.targets = rig.angles.duplicate()
	for i in angles.size():
		rig.targets[i] = move_toward(rig.targets[i],angles[i],scale*delta*75.)

func _contact(machine: Dictionary,palm: Marker3D,jaw: RigidBody3D,expected: PhysicsBody3D = null) -> bool:
	# Project only across the opening, along local tool approach. A
	# nearer wall or part blocks a reach even when the camera sees past it.
	var reach := .45*(.084 if arm.stage==3 else .052) + .008
	var origin := palm.global_position
	var query := PhysicsRayQueryParameters3D.create(origin,origin+palm.global_basis.y*reach,1|2,[jaw.get_rid()])
	query.hit_from_inside = true
	var hit := jaw.get_world_3d().direct_space_state.intersect_ray(query)
	# The parallel jaw has an opening, not a zero-width laser. An assisted
	# target slightly off centre can be captured only within that opening,
	# with a second physical ray that still respects intervening material.
	if is_instance_valid(expected) and (hit.is_empty() or hit.collider != expected):
		var offset := expected.to_global(_aim_point)-origin
		var local := palm.global_basis.inverse()*offset
		var radius := .084 if arm.stage == 3 else .052
		if local.y >= -.004 and local.y <= reach and absf(local.x) <= radius*.65 and absf(local.z) <= radius*.42:
			query.to = origin+offset.normalized()*(offset.length()+.004)
			hit = jaw.get_world_3d().direct_space_state.intersect_ray(query)
	_reachable = ""
	if hit.is_empty() or (is_instance_valid(expected) and hit.collider != expected):
		if _action and not expected: status = "No contact · approach the fingertips"
		return false
	var item := FasteningSystem.logical_body(hit.collider,hit.shape)
	if not _action:
		if status.begins_with("No contact"): status = "Jaw ready"
		if item in machine.members: _reachable = "Own frame"
		elif item is LockerDoor: _reachable = "Door · E"
		elif item is InteractableObject and item.definition: _reachable = item.definition.display_name
		return false
	if item in machine.members:
		status = "Own frame blocks jaw"
		return false
	if _action == KEY_E:
		if item is LockerDoor:
			item.toggle()
			status = "Hinge operated"
		elif item is VehicleModule and optics.world.robotics.latch(item):
			status = optics.world.robotics.act(item,&"release_latch")
		elif item is InteractableObject and item.definition and hit.collider is RigidBody3D:
			status = "%s · %.1f kg" % [item.definition.display_name,hit.collider.mass]
		else: status = "No service action"
		return true
	var target := hit.collider as RigidBody3D
	if not hit.collider is StaticBody3D and (not target or not item is InteractableObject or item.state != InteractableObject.State.WORLD or not _available(target)):
		status = "Target fixed or busy"
		return false
	held = hit.collider
	_anchor = held.to_local(hit.position)
	_offset = palm.to_local(hit.position)
	_revision = optics.world.fastening.topology_revision
	return true

func _available(target: RigidBody3D) -> bool:
	var graph: FasteningSystem = optics.world.fastening
	return graph.usable_body(target) and not target.freeze and not graph.anchored(target) \
		and graph.assembly_available(target) and not target.has_meta(CraneRigging.ATTACHED_META)

func _velocity(body: RigidBody3D,point: Vector3) -> Vector3:
	var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
	var center := state.center_of_mass_local if state else body.center_of_mass
	return body.linear_velocity+body.angular_velocity.cross(point-body.to_global(center))

func _pull(palm: Marker3D,jaw: RigidBody3D,scale: float,delta: float) -> void:
	if _revision != optics.world.fastening.topology_revision or not is_instance_valid(held) or (held is RigidBody3D and not _available(held)):
		_release()
		status = "Grip interrupted"
		return
	var point := held.to_global(_anchor)
	var goal := palm.to_global(_offset)
	var error := goal-point
	if error.length() > .125:
		_release()
		status = "Grip slipped"
		return
	# A compliant point grip with a bounded reaction at the actual wrist.
	var relative := _velocity(jaw,goal)
	var reduced := jaw.mass
	if held is RigidBody3D:
		relative -= _velocity(held,point)
		reduced = jaw.mass*held.mass/(jaw.mass+held.mass)
	var frequency := minf(30,.6/maxf(delta,.001))
	var demand := (error*frequency+relative*1.6)*frequency*reduced
	var limit := (110.0 if arm.stage==3 else 25.0)*9.81*scale
	var force := demand.limit_length(minf(limit,arm.power_w*scale/maxf(.1,relative.length())))
	if held is RigidBody3D: held.apply_force(force,point-held.global_position)
	jaw.apply_force(-force,goal-jaw.global_position)
	status = "Grip · %.0f N / %.0f N" % [force.length(),limit]
