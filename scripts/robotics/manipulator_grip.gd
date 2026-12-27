extends RefCounted
## One transient grasp per real cartridge. All attachment coordinates are
## relative to live bodies. Neither endpoint changes physics ownership.
const Ability := preload("res://scripts/robotics/arm_capability.gd")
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
var _fold := false
var _approach := Vector3.ZERO
var _aim_time := 0.0
var _anchor := Vector3.ZERO
var _offset := Vector3.ZERO
var _action := 0
var _reachable := ""
var precision := false
var _carry := preload("res://scripts/robotics/jaw_placement.gd").new()

func _normal() -> bool:
	return not optics.pilot.engineering

func movable() -> bool:
	# Structural grips brace the carrier. Looking around must not pull
	# the machine off a rail, nor tug against a second anchored jaw.
	if not is_instance_valid(arm) or not is_instance_valid(held) or not held is RigidBody3D or held.mass > arm.rated_capacity_kg:
		return false
	for other in optics.pilot.grips.values():
		if other != self and other.held == held: return false
	return true

func look(relative: Vector2) -> void:
	if movable(): _carry.look(self,relative)

func scroll(steps: float) -> void:
	if movable(): _carry.scroll(self,steps*(.3 if Ability.family(arm)=="PA-1" else 1.))

func rotate(relative: Vector2) -> void:
	if movable() and precision: _carry.rotate(self,relative)

func align(key: Key) -> void:
	if movable() and precision: _carry.align(self,key)

func reach_mount(point: Vector3,scale: float,delta: float) -> bool:
	_carry.reset()
	if scale <= .001 or not arm.functional(): return false
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	var palm: Marker3D = rig.datum
	var gap := palm.to_local(point)
	var radius := .084 if arm.stage==3 else .052
	if gap.y >= -.004 and gap.y<=radius*.45+.008 and absf(gap.x)<=radius*.65 and absf(gap.z)<=radius*.42:
		return true
	_reach_pose(rig,point,scale,delta,Vector3.UP*radius*.38)
	return false

## Called only after exposing the actual article at its mount. A normal
## jaw ray must strike this exact body before any grip can be established.
func at_jaw(machine: Dictionary, body: PhysicsBody3D, point: Vector3) -> bool:
	if not Ability.jaw(arm): return false
	if active() or not is_instance_valid(body) or not arm.functional() or not machine.oem_powered or machine.owner != "Remote pilot" or arm not in machine.members: return false
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	var jaw := optics.world.fastening.physics_root(rig.joints.back()) as RigidBody3D
	if not jaw: return false
	_action = KEY_G
	_aim_point = body.to_local(point)
	precision = false
	_contact(machine,rig.datum,jaw,body)
	_action = 0
	return held == body

func _init(part: VehicleModule, host: Node) -> void:
	arm = part
	optics = host
	status = "Jaw ready"

func release(note := "Released") -> void:
	status = note
	precision = false
	_carry.reset()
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

func request(key: Key,precise := false) -> void:
	if not Ability.jaw(arm) and not (Ability.family(arm)=="MA-1" and key==KEY_G):
		status = "No hand fitted"
		return
	if key == KEY_F:
		aim_assist = not aim_assist
		_aim_body = null
		_aim_time = 0.
		_action = 0
		status = "Aim reach" if aim_assist else "Manual joints"
	elif key == KEY_G and (is_instance_valid(held) or _action):
		release()
	elif not is_instance_valid(held) or held is FasteningTool:
		if _normal() and _action:
			status = "Finish reach or cancel with G"
			return
		_action = key
		if key == KEY_G: precision = precise or Ability.family(arm)=="PA-1"

func active() -> bool:
	return is_instance_valid(held) or _action != 0

func readout() -> String:
	if is_instance_valid(held):
		if held is FasteningTool and not _normal(): return status + " · E Uni-Bolt · G Release"
		if _normal() and not _carry.message.is_empty(): return status+" · "+_carry.message
		if precision: return status+" · Precision · MMB rotate · B square · J mate · G place"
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
	if not _normal() or (not selected and not is_instance_valid(_carry.backing)): _carry.reset()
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
				var span := OemLimbs.span(rig,arm.stage,j)
				rig.targets.append(clampf(rig.angles[j],span.x,span.y))
		var limits := OemLimbs.span(rig,arm.stage,i)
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
		if (aim_assist or _normal()) and _action:
			if not is_instance_valid(_aim_body):
				if _aim_time > 0.:
					status = "Aim target lost"
					_aim_time = 0.
					_action = 0
				elif _normal(): _target(machine,palm,jaw)
				else: _begin_reach(machine)
			if is_instance_valid(_aim_body):
				_aim_time -= delta
				var target := _aim_body.to_global(_aim_point)
				# The real jaw must still contact the requested object.
				if _normal() and _aim_body in machine.roots:
					release("Target joined own frame")
					return
				if not _normal(): _reach_pose(rig,target,scale,delta)
				if not _contact(machine,palm,jaw,_aim_body):
					if _normal(): _approach_surface(rig,target,scale,delta)
					if _aim_time > 0.: return
					status = "Reach blocked or outside joint envelope"
				_aim_body = null
				_aim_time = 0.
		else:
			_contact(machine,palm,jaw)
		_action = 0
	if is_instance_valid(held):
		_pull(machine,palm,jaw,scale,delta)
		if _normal() and precision and movable() and is_instance_valid(_carry.backing):
			_carry.measure_face(self)
		if _normal() and selected and movable():
			if _carry.moving:
				_reach_pose(rig,arm.to_global(_carry.goal),scale*(.5 if precision else 1.),delta,_offset)
			if absf(_carry.turn)>.0001:
				if rig.targets.is_empty(): rig.targets = rig.angles.duplicate()
				var step := clampf(_carry.turn,-scale*delta,scale*delta)
				var limits := OemLimbs.span(rig,arm.stage,2)
				var next: float = rig.targets[2]+rad_to_deg(step)
				rig.targets[2] = clampf(next,limits.x,limits.y)
				_carry.turn -= step
				if next != rig.targets[2]:
					_carry.turn = 0.
					_carry.message = "Wrist at limit"
		if _action == KEY_E and held is FasteningTool and not _normal():
			status = Tool.use(held,palm,jaw,_anchor,_offset,machine)
			_notice = 1.5
		_action = 0

func _target(machine: Dictionary,palm: Marker3D,jaw: RigidBody3D) -> void:
	var hit: Dictionary = optics.aim_hit(8.)
	if hit.is_empty() or not hit.collider is PhysicsBody3D or hit.collider in machine.roots:
		# A blocked lens must not cast through the obstruction. A jaw that
		# is already touching stock can still close in place.
		if _action != KEY_G or not _contact(machine,palm,jaw):
			status = "Aim at exposed stock or bring jaw into contact"
		_action = 0
		return
	var item := FasteningSystem.logical_body(hit.collider,hit.shape)
	if _action == KEY_E and not InteractionService.is_control(item) and not (item is VehicleModule and optics.world.robotics.latch(item)):
		var title: String = item.definition.display_name if item is InteractableObject and item.definition else str(item.name)
		status = title+(" · %.2f kg" % hit.collider.mass if hit.collider is RigidBody3D else " · Fixed")
		_action = 0
		return
	if hit.collider is FasteningTool:
		hit.position = Tool.handle_point(hit.collider,palm.global_position)
	elif _action == KEY_G and hit.collider is RigidBody3D:
		var probe := hit.duplicate()
		probe.solver_body = hit.collider
		probe.collider = item
		var grip: PhysicalGrip = optics.actor.physical_grip
		if not grip.suitable(probe,grip.shape_from(probe)):
			status = "Item unavailable"
			_action = 0
			return
	_plan(hit)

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
	_plan(hit)

func _plan(hit: Dictionary) -> void:
	# Check the entire reach sphere before attempting any joint motion.
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	var root := OemLimbs.anchor(arm.stage,true,0).origin
	var displacement: Vector3 = arm.to_local(hit.position)-root
	var radius := .084 if arm.stage == 3 else .052
	var reach := radius*3.2
	for length in rig.chain.lengths: reach += length
	if displacement.length() > reach:
		status = "Out of reach · move closer"
		_action = 0
		return
	_aim_body = hit.collider
	_aim_point = _aim_body.to_local(hit.position)
	_approach = _aim_body.global_basis.inverse()*-hit.normal
	# Side-mounted hands lift past the near edge of a bench before
	# extending across it. Fold the elbow and lead with the fingertips.
	_fold = arm.has_meta(&"wayfarer_arm") and absf(arm.global_basis.x.y)>.75 and hit.position.y-rig.datum.global_position.y>.20
	_aim_time = 3. if _fold else 2.5
	status = "Reaching · physical joint limits"

## Pick an approach close to the surface normal. All MA cartridges have
## two spars and a wrist. For a sampled jaw angle the spar endpoint is
## known, giving a two-link solve with a single permitted elbow branch.
func _approach_surface(rig: Dictionary,target: Vector3,scale: float,delta: float) -> void:
	if _fold:
		if _aim_time>2.1 and rig.datum.global_position.y<target.y+.025:
			rig.targets = [-51.,81.,51.]
			rig.swing = Vector3.ZERO
			return
		_fold = false
	var goal := arm.to_local(target)-OemLimbs.anchor(arm.stage,true,0).origin
	if absf(goal.y)>.01 or rig.has("swing"):
		var approach: Vector3 = _aim_body.global_basis*_approach
		var separation: Vector3 = target-rig.datum.global_position
		var miss := separation.slide(approach)
		var stand_off := clampf(miss.length()-.015,0.,.05)

		_spatial_reach(rig,target-approach*stand_off,Vector3.UP*(.037 if arm.stage==3 else .026),approach)
		return
	var preferred := arm.global_basis.inverse()*(_aim_body.global_basis*_approach)
	var hit := Vector2(goal.z,goal.x*rig.hand)
	var approach := Vector2(preferred.z,preferred.x*rig.hand).angle()
	var upper: float = rig.chain.lengths[0]
	var lower: float = rig.chain.lengths[1]
	var tip: float = rig.datum.position.y+(.037 if arm.stage==3 else .026)
	var shoulder := OemLimbs.span(rig,arm.stage,0)
	var elbow := OemLimbs.span(rig,arm.stage,1)
	var wrist := OemLimbs.span(rig,arm.stage,2)
	var best := INF
	var solution := Vector3.ZERO
	var limits := shoulder+elbow+wrist
	for degrees in range(floori(limits.x),ceili(limits.y)+1,2):
		var angle := deg_to_rad(degrees)
		var end := hit - Vector2.from_angle(angle)*tip
		var flex := acos(clampf((end.length_squared()-upper*upper-lower*lower)/(2.*upper*lower),-1.,1.))
		var base := end.angle()-atan2(lower*sin(flex),upper+lower*cos(flex))
		var a := clampf(rad_to_deg(base),shoulder.x,shoulder.y)
		var b := clampf(rad_to_deg(flex),elbow.x,elbow.y)
		var c := clampf(degrees-a-b,wrist.x,wrist.y)
		var axis := deg_to_rad(a+b+c)
		var point := Vector2.from_angle(deg_to_rad(a))*upper + Vector2.from_angle(deg_to_rad(a+b))*lower + Vector2.from_angle(axis)*tip
		var cost := point.distance_to(hit)+.026*absf(angle_difference(axis,approach))
		if cost<best:
			best = cost
			solution = Vector3(a,b,c)
	if rig.targets.is_empty(): rig.targets = rig.angles.duplicate()
	var change := solution-Vector3(rig.targets[0],rig.targets[1],rig.targets[2])
	var step := change.limit_length(scale*delta*75.)
	for i in 3: rig.targets[i] += step[i]

## Planar CCD uses the real mounting transforms and mechanical travel.
## No body is moved directly; only rate-limited servo setpoints are issued.
func _reach_pose(rig: Dictionary, target: Vector3, scale: float, delta: float, contact := Vector3.UP*.015) -> void:
	if rig.has("swing") or absf(arm.to_local(target).y-OemLimbs.anchor(arm.stage,true,0).origin.y)>.01:
		_spatial_reach(rig,target,contact,rig.datum.global_basis.y)
		return
	var angles: Array = rig.angles.duplicate()
	var axis := Vector3.FORWARD*float(rig.hand)
	var local_target := arm.to_local(target)
	var tip: Vector3 = rig.datum.position + contact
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
			var limits := OemLimbs.span(rig,arm.stage,i)
			angles[i] = clampf(angles[i]+rad_to_deg(a.signed_angle_to(b,hinge_axis)),limits.x,limits.y)
	if rig.targets.is_empty(): rig.targets = rig.angles.duplicate()
	for i in angles.size():
		rig.targets[i] = move_toward(rig.targets[i],angles[i],scale*delta*75.)

# Search the arc between the surface approach and radial extension.
# Score contact error first. No rays are extended to force a capture.
func _spatial_reach(rig: Dictionary,target: Vector3,contact: Vector3,approach: Vector3) -> void:
	var start: Basis = rig.datum.global_basis
	# A moving wrist is not a roll reference. Start each approach from the
	# installed palm frame so a long reach cannot wind up the forearm.
	if arm.has_meta(&"wayfarer_arm"): start = OemLimbs.neutral(arm).basis
	var prior: Array = rig.angles.duplicate()
	var swing: Vector3 = rig.get("actual_swing",Vector3.ZERO)
	var radial := (target-arm.to_global(OemLimbs.anchor(arm.stage,true,0).origin)).normalized()
	var best := INF
	var chosen := Transform3D.IDENTITY
	for i in 9:
		var blend := i/8.
		if arm.has_meta(&"wayfarer_arm"): blend *= 1.8
		var direction := approach.lerp(radial,blend).normalized()
		if direction.is_zero_approx(): continue
		var basis := Basis(Quaternion(start.y.normalized(),direction))*start
		var goal := Transform3D(basis,target-basis*contact)
		var cost := OemLimbs.direct(arm,goal)+.002*i
		if arm.has_meta(&"wayfarer_arm"): cost += absf(rig.swing.x)*.0015
		if cost<best:
			best = cost
			chosen = goal
	if not is_finite(best): return
	OemLimbs.direct(arm,chosen)
	# Keep the tip behind the face until it is aligned. Limit lead on
	# every axis together so the elbow cannot outrun a loaded shoulder.
	var lead: float = (rig.swing-swing).length()
	for i in 3: lead = maxf(lead,absf(rig.targets[i]-prior[i]))
	var lead_limit := 16. if arm.has_meta(&"wayfarer_arm") else 4.
	var fraction := minf(1.,lead_limit/maxf(.001,lead))
	for i in 3: rig.targets[i] = lerpf(prior[i],rig.targets[i],fraction)
	rig.swing = swing.lerp(rig.swing,fraction).clamp(-OemLimbs.EXTRA_STOPS,OemLimbs.EXTRA_STOPS)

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
		# Catch the near edge of a broad face before the off-axis
		# fingertip knocks the workpiece over. Never extend the reach
		# past the lip, and keep each ray rooted in the same jaw.
		if _normal() and hit.is_empty():
			for side in [-.65,.65]:
				query.to = palm.to_global(Vector3(radius*side,reach,0.))
				var edge := jaw.get_world_3d().direct_space_state.intersect_ray(query)
				if not edge.is_empty() and edge.collider==expected:
					hit = edge
					break
		# The Wayfarer fingertips wrap around a side edge. Only accept the
		# selected body in actual Jolt contact with the distal finger pads.
		if arm.has_meta(&"wayfarer_arm") and precision and _action==KEY_G and expected is RigidBody3D:
			var state := PhysicsServer3D.body_get_direct_state(jaw.get_rid())
			for i in state.get_contact_count():
				if state.get_contact_collider_object(i)!=expected: continue
				var point := state.get_contact_local_position(i)
				if palm.to_local(point).y<-.04 or point.distance_to(expected.to_global(_aim_point))>.105: continue
				hit = {"collider":expected,"position":point,"shape":state.get_contact_collider_shape(i)}
				break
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
	if _action==KEY_G:
		var reason := Ability.refusal(arm,item,hit.collider)
		if reason:
			status = reason
			return false
	elif not Ability.jaw(arm): return false
	if _action == KEY_E:
		if _normal() and expected and hit.position.distance_to(expected.to_global(_aim_point))>.08:
			status = "Bring jaw to the selected control"
			return false
		if InteractionService.is_control(item):
			status = InteractionService.operate_control(item,optics.world.get_node("InteractionUI").report_storage_opened)
			if status.is_empty(): status = "Hinge operated"
		elif item is VehicleModule and optics.world.robotics.latch(item):
			status = optics.world.robotics.act(item,&"release_latch")
		elif item is InteractableObject and item.definition and hit.collider is RigidBody3D:
			status = "%s · %.1f kg" % [item.definition.display_name,hit.collider.mass]
		else: status = "No service action"
		return true
	if InteractionService.is_control(item) or hit.collider is AnimatableBody3D:
		status = "Moving surface · no grip"
		return false
	if hit.collider is StaticBody3D and not _edge_available(hit,palm,jaw):
		status = "No edge for jaw"
		return false
	var target := hit.collider as RigidBody3D
	if not hit.collider is StaticBody3D and (not target or not item is InteractableObject or item.state != InteractableObject.State.WORLD or not _available(target)):
		status = "Target fixed or busy"
		return false
	if _normal() and hit.collider is FasteningTool and not Tool.can_grip(hit.collider,hit.collider.to_local(hit.position)):
		status = "Approach tool handle"
		return false
	held = hit.collider
	if _normal() and _aim_body:
		# Close at first contact. Don't keep pushing toward the face
		# once the physical payload is secured.
		var rig: Dictionary = arm.get_meta(&"oem_rig")
		rig.targets = rig.angles.duplicate()
		if rig.has("swing"):
			rig.swing = rig.actual_swing.clamp(-OemLimbs.EXTRA_STOPS,OemLimbs.EXTRA_STOPS)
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
	return not target.has_meta(&"equipped_arm") and graph.usable_body(target) and not target.freeze and not graph.anchored(target) \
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
	var reason := Ability.refusal(arm,_contact_body,held)
	if reason:
		release(reason)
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
	if Tool.steady(held) or (precision and held is RigidBody3D):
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
	var lever := .052 if precision and arm.has_meta(&"wayfarer_arm") else .02
	torque = torque.limit_length(minf(limit_n*lever,allowance/maxf(.1,motion.length())))
	tool.apply_torque(torque)
	jaw.apply_torque(-torque)
