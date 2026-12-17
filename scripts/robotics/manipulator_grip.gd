extends RefCounted
## One transient grasp per real cartridge. All attachment coordinates are
## relative to live bodies. Neither endpoint changes physics ownership.
const Tool := preload("res://scripts/robotics/manipulator_tool.gd")
var arm: VehicleModule
var optics: Node
var load_n := 0.
var limit_n := 0.
var force := Vector3.ZERO
var power_w := 0.
var _contact_body: PhysicsBody3D
var _jaw: RigidBody3D
var _attitude := Basis.IDENTITY
var _notice := 0.
var status := ""
var held: PhysicsBody3D
var aim_assist := false
var _aim_body: PhysicsBody3D
var _aim_point := Vector3.ZERO
var _aim_time := 0.0
var _anchor := Vector3.ZERO
var _offset := Vector3.ZERO
var _action := 0
var _reachable := ""

func _init(part: VehicleModule, host: Node) -> void:
	arm = part
	optics = host
	status = "Jaw ready"

func release(note := "Released") -> void:
	status = note
	_action = 0
	_contact_body = null
	_jaw = null
	load_n = 0.
	limit_n = 0.
	power_w = 0.
	force = Vector3.ZERO
	_notice = 0.
	_reachable = ""
	held = null
	_aim_body = null
	_aim_time = 0.
	_anchor = Vector3.ZERO
	_offset = Vector3.ZERO

func disconnect_arm() -> void:
	release("Arm disconnected")
	if is_instance_valid(arm) and arm.has_meta(&"oem_rig"):
		arm.get_meta(&"oem_rig").targets.clear()
	aim_assist = false

func request(key: Key) -> void:
	if key == KEY_F:
		aim_assist = not aim_assist
		_aim_body = null
		_aim_time = 0.
		_action = 0
		status = "Aim reach" if aim_assist else "Manual joints"
	elif key == KEY_G and (is_instance_valid(held) or _action):
		release()
	elif not is_instance_valid(held) or held is FasteningTool:
		_action = key

func active() -> bool:
	return is_instance_valid(held) or _action != 0

func readout() -> String:
	if is_instance_valid(held):
		if held is FasteningTool: return status + " · E Uni-Bolt · G Release"
		if held is RigidBody3D: return status + " · %.1f kg · G Release" % held.mass
		return status + " · Surface · G Release"
	return status + (" · At jaw · " + _reachable if _reachable else "")

func tick(machine: Dictionary,scale: float,delta: float,jog: Vector3,selected: bool) -> void:
	if not is_instance_valid(held) and not is_same(held,null):
		release("Target lost")
	power_w = arm.power_w * scale if active() or not jog.is_zero_approx() else 0.
	if scale <= .001 or not arm.functional():
		release("Insufficient arm power")
		return
	if not selected and not active(): return
	_notice = maxf(0.,_notice-delta)
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	for i in 3:
		var drive := jog[i]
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
		if not held:
			status = "Joint %d · %.0f°" % [i+1,rig.targets[i]]
			if rig.targets[i] in [limits.x,limits.y]: status += " limit"
	var palm := rig.datum as Marker3D
	var jaw := optics.world.fastening.physics_root(rig.joints.back()) as RigidBody3D
	if not jaw:
		release("Jaw unavailable")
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
	if is_instance_valid(held):
		_pull(machine,palm,jaw,scale,delta)
		if _action == KEY_E and held is FasteningTool:
			status = Tool.use(held,palm,jaw,_anchor,_offset,machine)
			_notice = 1.5
		_action = 0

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
	# The joint axes are parallel to the cartridge Y axis. Reject
	# destinations far outside that slab before commanding any motion.
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	var root := OemLimbs.anchor(arm.stage,true,0).origin
	var displacement: Vector3 = arm.to_local(hit.position)-root
	var radius := .084 if arm.stage == 3 else .052
	var reach := radius*3.2
	for length in rig.chain.lengths: reach += length
	if absf(displacement.y) > radius*.5:
		status = "Out of plane · reposition chassis"
		_action = 0
		return
	if displacement.length() > reach:
		status = "Out of reach · move closer"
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
		if item in machine.members or hit.collider in machine.roots: _reachable = "Own frame"
		elif item is LockerDoor: _reachable = "Door · E"
		elif item is InteractableObject and item.definition: _reachable = item.definition.display_name
		return false
	if item in machine.members or hit.collider in machine.roots:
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
	if item is LockerDoor or hit.collider is AnimatableBody3D:
		status = "Moving surface · no grip"
		return false
	if hit.collider is StaticBody3D and not _edge_available(hit,palm,jaw):
		status = "No edge for jaw"
		return false
	var target := hit.collider as RigidBody3D
	if not hit.collider is StaticBody3D and (not target or not item is InteractableObject or item.state != InteractableObject.State.WORLD or not _available(target)):
		status = "Target fixed or busy"
		return false
	held = hit.collider
	_anchor = held.to_local(hit.position)
	_offset = palm.to_local(hit.position)
	_contact_body = item
	_jaw = jaw
	_attitude = palm.global_basis.inverse()*held.global_basis
	return true

# A fixed wall cannot be pulled like a rail. Look for an opening near
# the acquired point along either tangent of the surface.
func _edge_available(hit: Dictionary,palm: Marker3D,jaw: RigidBody3D) -> bool:
	var normal: Vector3 = hit.normal
	if normal.is_zero_approx(): return false
	var tangent := normal.cross(palm.global_basis.x)
	if tangent.length_squared() < .01: tangent = normal.cross(palm.global_basis.z)
	tangent = tangent.normalized()
	var across := normal.cross(tangent)
	var span := .105 if arm.stage==3 else .068
	var space := jaw.get_world_3d().direct_space_state
	for axis: Vector3 in [tangent,-tangent,across,-across]:
		var end: Vector3 = hit.position + axis*span
		var ray := PhysicsRayQueryParameters3D.create(end+normal*.012,end-normal*.025,1|2,[jaw.get_rid()])
		ray.hit_from_inside = true
		if space.intersect_ray(ray).is_empty(): return true
	return false

func _available(target: RigidBody3D) -> bool:
	var graph: FasteningSystem = optics.world.fastening
	return graph.usable_body(target) and not target.freeze and not graph.anchored(target) \
		and graph.assembly_available(target) and not target.has_meta(CraneRigging.ATTACHED_META)


func _pull(machine: Dictionary,palm: Marker3D,jaw: RigidBody3D,scale: float,delta: float) -> void:
	var graph: FasteningSystem = optics.world.fastening
	# Revalidate the actual anchors. An unrelated rebuild, including
	# installing a bolt with the other hand, cannot drop this grasp.
	if (not graph.usable_body(_contact_body) or not graph.usable_body(held) or jaw != _jaw
			or graph.physics_root(_contact_body) != held or held in machine.roots or _contact_body in machine.members
			or held.collision_layer == 0 or (held is RigidBody3D and not _available(held))):
		release("Grip interrupted")
		return
	var point := held.to_global(_anchor)
	var goal := palm.to_global(_offset)
	var error := goal-point
	if error.length() > .01 and not graph.cast(goal,point,[jaw.get_rid(),held.get_rid()],true,1|2).is_empty():
		release("Grip blocked")
		return
	if error.length() > .125:
		release("Grip slipped")
		return
	var relative := ContactPush.point_velocity(jaw,goal)
	var reduced := jaw.mass
	if held is RigidBody3D:
		relative -= ContactPush.point_velocity(held,point)
		reduced = jaw.mass*held.mass/(jaw.mass+held.mass)
	# Stiffen against a substantial support, keeping the discrete
	# spring-damper inside its stability region at slower physics rates.
	var support := reduced > jaw.mass*.88
	var frequency := minf(65.,1.1/maxf(delta,.001)) if support else minf(30.,.6/maxf(delta,.001))
	var demand := (error*frequency+relative*(1.0 if support else 1.6))*frequency*reduced
	limit_n = arm.rated_capacity_kg*9.81*scale
	force = -demand.limit_length(minf(limit_n,power_w/maxf(.1,relative.length())))
	load_n = force.length()
	if held is RigidBody3D: held.apply_force(-force,point-held.global_position)
	jaw.apply_force(force,goal-jaw.global_position)
	if held is FasteningTool:
		_steady_tool(jaw,palm,point,delta)
	if _notice <= 0.:
		status = "Grip · %.0f N / %.0f N" % [load_n,limit_n]
		if error.length()>.08: status += " · Slipping"

func _steady_tool(jaw: RigidBody3D,palm: Marker3D,point: Vector3,delta: float) -> void:
	var tool := held as RigidBody3D
	var state := PhysicsServer3D.body_get_direct_state(tool.get_rid())
	if not state or tool.lock_rotation: return
	var error := (palm.global_basis*_attitude*tool.global_basis.inverse()).orthonormalized().get_rotation_quaternion()
	if error.w < 0.: error = -error
	var frequency := minf(24.,.45/maxf(delta,.001))
	var desired := error.get_axis()*error.get_angle()*frequency if error.get_angle()>.0001 else Vector3.ZERO
	var motion := jaw.angular_velocity-tool.angular_velocity
	var inverse := state.inverse_inertia_tensor
	var wrist := jaw.get_inverse_inertia_tensor()
	for i in 3: inverse[i] += wrist[i]
	if absf(inverse.determinant()) < 1e-8: return
	var offset := point - state.transform * state.center_of_mass_local
	var torque := inverse.inverse() * ((desired+motion*1.4)*frequency) + offset.cross(force)
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	rig.tool_w = arm.power_w*.1
	var allowance := power_w*.1
	torque = torque.limit_length(minf(limit_n*.02,allowance/maxf(.1,motion.length())))
	tool.apply_torque(torque)
	jaw.apply_torque(-torque)
