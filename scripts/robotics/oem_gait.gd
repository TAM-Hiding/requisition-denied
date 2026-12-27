class_name OemGait
extends RefCounted
## Contact-limited tread assistance on the actual sole bodies.
## The same stance solver handles opposed, radial and asymmetric layouts.
const Motion := preload("res://scripts/locomotion/motion_intent.gd")
const TUNING := preload("res://data/locomotion/wayfarer_movement.tres")
var _transit := false
var _fast := false
var _braking := false
var _brake_grip := 9.5
var _locked := false
var status := "Idle"
var supported := 0
var capacity_kg := 0.0
var requested_torque := Vector3.ZERO
var last_torque := Vector3.ZERO
var last_contacts: Array[Dictionary] = []
var _drive := Vector2.ZERO
var _steer := 0.
var _pace := 0.
var _filtered_spin := Vector3.ZERO
var _phase := 0.0
var _stride := 0.0
var _height := 0.0
var _jump_down := false
var _since_contact := {}
var _jump_wait := 0.
var _compression := 0.
var _stored := 0.
var _height_rate := 0.
var _notice := 0.
var _landing := 0.
var _airborne_time := 0.
var _stride_rate := 1.
var _order: Array[VehicleModule] = []
var _materials := {}
var _treads := PhysicsMaterial.new()
var _active: Array[VehicleModule] = []

var _rearm := .40
var _catch: VehicleModule
var _elapsed := 0.
var _direction := 0.
var recovering: bool:
	get: return is_instance_valid(_catch)

func _init() -> void:
	# Replace passive sticking with metered tangential traction during steps.
	_treads.friction = .035

func _release_treads() -> void:
	for foot in _materials:
		if is_instance_valid(foot) and foot.physics_material_override == _treads:
			foot.physics_material_override = _materials[foot]
	_materials.clear()

func has_stance() -> bool:
	return not _active.is_empty()

func matches(legs: Array) -> bool:
	return _active == legs

## Transfer recent support geometry and current crouch depth. Never transfer stride, jump or
## steering commands to the independent standing controller.
func inherit_contacts(source: OemGait) -> void:
	_height = source._height
	_filtered_spin = source._filtered_spin
	_since_contact = source._since_contact.duplicate()
	_active.assign(source._active)
	_order.assign(source._order)

func reset() -> void:
	_fast = false
	_braking = false
	_catch = null
	_rearm = .40
	_release_treads()
	for leg in _active:
		if is_instance_valid(leg):
			leg.get_meta(&"oem_rig").targets = []
			OemLimbs.leg_angles(leg,Vector3.ZERO)
	_active.clear()
	_order.clear()
	_since_contact.clear()
	_filtered_spin = Vector3.ZERO
	_drive = Vector2.ZERO
	_steer = 0.
	_pace = 0.
	last_torque = Vector3.ZERO
	requested_torque = Vector3.ZERO
	last_contacts.clear()
	_jump_wait = 0.
	_height_rate = 0.
	_notice = 0.
	_landing = 0.
	_airborne_time = 0.
	_clear_launch()
	_phase = 0
	_stride = 0
	_height = 0
	_jump_down = false
	supported = 0
	capacity_kg = 0
	status = "Idle"

func _clear_launch() -> void:
	_compression = 0.
	_stored = 0.

# Evaluate the manifold rather than projected widths. Staggered or
# offset plates can share a track without touching one another.
func _interference(feet: Array[RigidBody3D]) -> bool:
	for foot in feet:
		if not foot is InteractableObject or not foot.fastened: continue
		var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
		if not state: continue
		for i in state.get_contact_count():
			var other := state.get_contact_collider_object(i) as RigidBody3D
			if other and other in feet: return true
	return false

func _floor(foot: RigidBody3D, own: Dictionary) -> Dictionary:
	var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
	if not state: return {}
	# A single manifold can switch corners between ticks. Average the
	# complete patch on the first load-bearing surface for the reaction.
	var patch: Array[Vector3] = []
	var surface: PhysicsBody3D
	var point := Vector3.ZERO
	var velocity := Vector3.ZERO
	var axis := Vector3.ZERO
	for i in state.get_contact_count():
		var other := state.get_contact_collider_object(i) as PhysicsBody3D
		var normal := state.get_contact_local_normal(i)
		if other == null or own.has(other) or normal.y < .75: continue
		if surface and surface != other: continue
		surface = other
		var at := state.get_contact_local_position(i)
		patch.append(at)
		point += at
		velocity += state.get_contact_collider_velocity_at_position(i)
		axis += normal
	if patch.is_empty(): return {}
	return {"body":surface,"point":point/patch.size(),"patch":patch,
		"velocity":velocity/patch.size(),"normal":axis.normalized()}

# Extrapolate the real floor plane only where a ray still finds it.
# This prevents a sole overhanging a ledge from counting its full width.
func _floor_near(space: PhysicsDirectSpaceState3D, point: Vector3, ignore: Array[RID]) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*.06, point-Vector3.UP*.06, 1, ignore)
	var hit := space.intersect_ray(ray)
	return not hit.is_empty() and hit.normal.y >= .75

# Sweep the real trunk and its bolted hardware upward before unbending.
# Do not let ordinary foot contacts, or a tool in a jaw, veto standing.
func _overhead(world: Node,root: RigidBody3D,ignore: Array[RID],rise: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.exclude = ignore
	query.collision_mask = 3
	query.motion = Vector3.UP*rise
	var space := root.get_world_3d().direct_space_state
	for collider: CollisionShape3D in world.fastening.active_shapes(root):
		if collider.disabled or not collider.shape: continue
		query.shape = collider.shape
		query.transform = collider.global_transform
		if space.cast_motion(query)[0]<.999: return true
	return false

func _pose(leg: VehicleModule, angle: float, sweep: float, hock := 0., extension := 0.) -> void:
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	var chain: Dictionary = rig.chain
	var targets: Array = []
	for i in chain.neutral.size():
		var desired := float(chain.neutral[i])+float(chain.travel[i])*angle
		if i == 0: desired += sweep
		if i == 2: desired += hock
		if i == chain.neutral.size()-1: desired -= sweep+hock
		var span := absf(chain.travel[i])
		var stops := Vector2(chain.neutral[i]-span,chain.neutral[i]+span)
		if extension > 0.: stops = stops.lerp(rig.joints[i].range_deg,extension)
		targets.append(clampf(desired,stops.x,stops.y))
	rig.targets = targets

# An idle LW-2 can place one unloaded foot under a short longitudinal
# disturbance. No chassis force, yaw command or friction change. The same
# servo limits apply as for an ordinary planted step.
func _catch_step(world: Node,machine: Dictionary,allowed: bool,planted: Dictionary,
		ignore: Array[RID],delta: float) -> void:
	_rearm = move_toward(_rearm,0.,delta)
	if not allowed or _active.size()!=2:
		_rearm = .40
		_catch = null
		return
	if _rearm>0.: return
	if not recovering:
		if planted.size()!=2: return
		var delta_v: Vector3 = machine.root.linear_velocity-planted[_order[0]].velocity
		if delta_v.slide(Vector3.UP).length_squared()<.38: return
	var pilot = world.optics.pilot
	if pilot.control==machine.cluster:
		if pilot.steering_constrained() or machine.roles.get(&"arm",[]).any(func(a): return pilot.working(a)):
			_catch = null
			_rearm = .4
			return
	if recovering:
		_elapsed += delta
		if _elapsed>=.76 or not planted.has(_order[1]):
			_rearm = .8
			_catch = null
		return
	var leg := _order[0]
	var velocity: Vector3 = (machine.root.linear_velocity-planted[leg].velocity).slide(Vector3.UP)
	for part in _active:
		if part.get_meta(&"oem_rig").family!="LW-2" or part.rated_capacity_kg<machine.mass_kg: return
		if planted[part].normal.y<.97 or planted[part].foot.fastened: return
	var pitch := velocity.dot(leg.global_basis.z)
	if absf(pitch)<.85*velocity.length(): return
	# Probe the bounded target before requesting clearance. Abort rather
	# than transferring to missing floor or projecting past a ledge.
	var sole: Vector3 = leg.get_meta(&"oem_rig").datum.global_position
	var step := leg.global_basis.z.slide(Vector3.UP)*signf(pitch)*.135
	var space := leg.get_world_3d().direct_space_state
	for along in [0.,.10,-.10]:
		var target: Vector3 = sole+step+leg.global_basis.z.slide(Vector3.UP)*along
		if not _floor_near(space,target,ignore): return
	_elapsed = 0.
	_catch = leg
	_direction = signf(pitch)

func tick(world: Node,machine: Dictionary,move: Vector2,yaw: float,boost: bool,crouch: bool,jump: bool,scale: float,delta: float,idle := false) -> void:
	last_torque = Vector3.ZERO
	requested_torque = Vector3.ZERO
	last_contacts.clear()
	var root := machine.root as RigidBody3D
	var legs: Array[VehicleModule] = []
	var supports: Array[Dictionary] = []
	var planted := {}
	var contact_planes := {}
	var feet: Array[RigidBody3D] = []
	var center := Vector3.ZERO
	var upright := Vector3.ZERO
	var own := {}
	var ignore: Array[RID] = []
	var com := Vector3.ZERO
	var watts := 0.0
	var rating := 0.
	var reach := 0.
	var m: float = machine.mass_kg
	var cadence_scale := INF
	if root == null or root.freeze or m <= 0.0 or scale <= 0.0 or not machine.controlled:
		reset()
		status = "Need a powered free frame"
		return
	for island in machine.roots:
		own[island] = true
		ignore.append(island.get_rid())
		if island is RigidBody3D:
			var state := PhysicsServer3D.body_get_direct_state(island.get_rid())
			if state: com += island.to_global(state.center_of_mass_local)*island.mass
	com /= m
	capacity_kg = 0.
	for leg: VehicleModule in machine.roles.get(&"leg",[]):
		if not leg.functional() or leg.global_basis.y.y > -.65: continue
		var rig: Dictionary = leg.get_meta(&"oem_rig")
		if rig.family == "LW-2H":
			rig.precision_walk = not idle and world.optics.pilot.control==machine.cluster and world.optics.precision_walk
		var foot := world.fastening.physics_root(rig.joints.back()) as RigidBody3D
		if not foot or foot.freeze or foot == root or foot in feet: continue
		cadence_scale = minf(cadence_scale,clampf(rig.speed_rad/3.,.80,1.18))
		var load := leg.rated_capacity_kg
		var at: Vector3 = rig.datum.global_position
		var ground := _floor(foot,own)
		rig.load_fraction = 0. if ground.is_empty() else 1.
		if not ground.is_empty():
			ground.foot = foot
			supports.append(ground)
			planted[leg] = ground
			contact_planes[leg] = ground.point.y
			capacity_kg += load
		legs.append(leg)
		feet.append(foot)
		rating += load
		center += at
		upright -= leg.global_basis.y
		reach += leg.global_position.distance_to(at)
		watts += leg.power_w
	if legs != _active or _materials.keys().any(func(foot): return foot not in feet):
		var available := capacity_kg
		reset()
		capacity_kg = available
		_active.assign(legs)
		_order.assign(legs)
		var forward: Vector3 = machine.forward
		var right := forward.cross(Vector3.UP)
		var origin := center/maxi(1,legs.size())
		# Order mounts around the support centre. Alternating sets swing in
		# opposition. Project each stride on that leg's actual pitch plane.
		_order.sort_custom(func(a,b):
			var p: Vector3 = a.global_position-origin
			var q: Vector3 = b.global_position-origin
			return atan2(p.dot(right),p.dot(forward)) < atan2(q.dot(right),q.dot(forward)))
	supported = supports.size()
	last_contacts.assign(supports)
	if legs.size()<2 or m > rating:
		_clear_launch()
		status = "Need two downward legs" if legs.size()<2 else "Overload · %.0f kg leg rating" % rating
		_release_treads()
		return
	center /= legs.size()
	reach /= legs.size()
	upright = upright.normalized()
	_stride_rate = cadence_scale
	var forward: Vector3 = machine.forward.slide(Vector3.UP).normalized()
	var right := forward.cross(Vector3.UP)
	var footprint := PackedVector2Array()
	var radius := 0.
	for leg in legs:
		var rig: Dictionary = leg.get_meta(&"oem_rig")
		var offset: Vector3 = rig.datum.global_position-center
		radius = maxf(radius,offset.slide(Vector3.UP).length())
		# Recent ground is a planning horizon for the next plant, never
		# a force source. A swinging foot cannot extend the hull over air.
		var space := root.get_world_3d().direct_space_state
		_since_contact[leg] = 0. if planted.has(leg) else _since_contact.get(leg,INF)+delta
		# A released walker may still have to bring its swing foot down
		# from peak extension. Allow one braking interval for that plant.
		var horizon := clampf(.26 + reach*.18,.35,.55) + (.25 if idle else 0.)
		if _since_contact[leg] > horizon: continue
		var patch: Array[Vector3] = []
		if not supported: continue
		var plane_y: float = contact_planes.get(leg,supports[0].point.y)
		# Predict where this sole can rock flat or finish its swing.
		# Contact counts and force budgets still use the live manifold.
		var extent: Vector2 = rig.sole*.5
		var sole: Basis = rig.datum.global_basis
		# A riser under the shoe can put even the lowest stock corner
		# above the ground. In that case use only the actual patch and
		# fabrication, and suppress the stock projection on lift-off.
		var drop := absf(sole.x.y)*extent.x + absf(sole.z.y)*extent.y
		# Contacts describe the previous integration interval. Account for
		# the rise since that contact when checking a departing shoe.
		var rise := maxf(0.,feet[legs.find(leg)].linear_velocity.y)*delta
		if planted.has(leg) and center.y+offset.y-drop-rise > plane_y+.035:
			_since_contact[leg] = INF
		else:
			for x: int in [-1,1]:
				for z: int in [-1,1]:
					var corner := center + offset + sole.x*x*extent.x + sole.z*z*extent.y
					corner.y = plane_y
					if _floor_near(space,corner,ignore):
						patch.append(corner)
		if planted.has(leg):
			patch.append_array(planted[leg].patch)
			# Test the actual compound shape owners. A high-mounted
			# counterweight or empty space between rails is not a shoe.
			var foot: RigidBody3D = feet[legs.find(leg)]
			if foot is InteractableObject and foot.fastened:
				for part: CollisionShape3D in world.fastening.active_shapes(foot):
					if not part.shape is BoxShape3D: continue
					var half: Vector3 = part.shape.size*.5
					var bounds := AABB(-half,half*2.)
					for i in 8:
						var corner := part.to_global(bounds.get_endpoint(i))
						if absf(corner.y-float(contact_planes[leg])) <= .035 and _floor_near(space,corner,ignore):
							patch.append(corner)
		for point in patch:
			var edge := point-center
			footprint.append(Vector2(edge.x,edge.z))
			radius = maxf(radius,edge.slide(Vector3.UP).length())
	var error := com-center
	var balanced := not footprint.is_empty() and Geometry2D.is_point_in_polygon(Vector2(error.x,error.z),Geometry2D.convex_hull(footprint))
	# Ground ahead of at least half of the feet must be within reach.
	# Stop advancing at a missing floor; never command a landing in air.
	var heading := (forward*move.y+right*move.x).limit_length(1.)
	var blocked := false
	if not heading.is_zero_approx() and supported:
		var possible := 0
		for leg in legs:
			var rig: Dictionary = leg.get_meta(&"oem_rig")
			var point: Vector3 = rig.datum.global_position + heading*clampf(reach*.32,.13,.45)
			point.y = supports[0].point.y
			if _floor_near(root.get_world_3d().direct_space_state,point,ignore): possible += 1
		blocked = possible*2 < legs.size()
	var clash := _interference(feet)
	if clash:
		move = Vector2.ZERO
		yaw = 0.
		jump = false
		crouch = false
		_clear_launch()
	# The matched pair has two active hip planes and a compatible
	# gear range. Other cartridges retain their own footwork.
	var family: String = legs[0].get_meta(&"oem_rig").family
	# Keep the short release interval in high gear so the feet can brake
	# the load before the standing controller takes over.
	var slowing := _fast and _stride>.01
	_transit = not idle and legs.size()==2 and scale>=.85 and not world.optics.precision_walk \
		and not world.optics.pilot.steering_constrained() and family in ["LW-2", "LW-2H"] \
		and (not move.is_zero_approx() or not is_zero_approx(yaw) or slowing)
	if _transit:
		for leg in legs:
			if leg.get_meta(&"oem_rig").family!=family or leg.rated_capacity_kg<m \
					or absf(forward.dot(leg.global_basis.z))<.85:
				_transit = false
				break
	_fast = _transit and family=="LW-2H"
	_locked = _transit and world.optics.steering.is_locked() and is_zero_approx(world.optics.pilot.yaw)
	var release := _fast and move.is_zero_approx() and _stride>.01
	if release and not _braking:
		# A short tap can end before the first transfer of weight. A hard
		# stop on the extended shoe would push the knee past its support.
		var platform: Vector3 = supports[0].velocity if supported else Vector3.ZERO
		var approach := (root.linear_velocity-platform).slide(Vector3.UP).length()
		_brake_grip = lerpf(4.5,9.5,smoothstep(1.5,3.,approach)) if is_zero_approx(yaw) else 9.5
	_braking = release
	var step := maxf(move.length() if not blocked else 0.,absf(yaw))
	var grounded := supported*2>=legs.size()
	var ready := grounded and balanced and radius>.06
	if supported==0:
		_airborne_time += delta
	elif _airborne_time>0.:
		if _airborne_time>.075: _landing = .23
		_airborne_time = 0.
	_landing = move_toward(_landing,0.,delta)
	# Both knees must have the long spring stroke. A mixed pair uses
	# the normal range and can never borrow the other leg's preload.
	var spring: bool = legs.size()==2 and family=="LD-2" and legs[1].get_meta(&"oem_rig").family=="LD-2"
	var launch_rate := 2.40 if spring else 1.40
	var ceiling := false
	var launching := jump or _compression>0.
	if ready and (launching or (not crouch and _height>.015)):
		ceiling = _overhead(world,root,ignore,maxf(.04,reach*_height*.20)+((.58 if spring else .16) if launching else 0.))
	if idle:
		if not ready or upright.y < .84: return
		# Hold current load at reduced electrical duty. Increase reserve for
		# deceleration, tilt and corrective joint travel, bounded by nameplate.
		var correction := root.angular_velocity.length()*.22 + root.linear_velocity.length()*.32
		for leg in legs:
			var rig: Dictionary = leg.get_meta(&"oem_rig")
			correction = maxf(correction,rig.error_deg/40.)
		machine.cluster.balance_duty = clampf(.08+.24*m/rating+correction,0.,1.)
		MachinePower.sample(machine,delta)
		watts *= machine.cluster.balance_duty
		scale = machine.oem_scale
		if scale < .05:
			machine.cluster.balance_duty = 0.
			MachinePower.sample(machine,delta)
			return
	var supply := clampf(scale,0,1)
	var reserve := minf(1.,capacity_kg/m)*supply
	var efficiency := minf(clampf(watts*supply/(m*3.),0.,1.),.50*rating/m)
	_jump_wait = maxf(0.,_jump_wait-delta)
	_notice = maxf(0.,_notice-delta)
	# Accept one supported edge. Delay takeoff while the loaded legs
	# gather under the body. Losing the ground cancels the request.
	if not ready or ceiling: _clear_launch()
	if jump and not _jump_down and _jump_wait==0. and _compression==0.:
		if ready and not ceiling and (rating/m-1.)*launch_rate>=.55 and watts*supply/m>=1.:
			_compression = .46 if spring else .25
		else:
			_notice = .6
	_jump_down = jump
	var winding := _compression>0.
	if winding:
		step = 0.
		move = Vector2.ZERO
		yaw = 0.
		_stride = move_toward(_stride,0.,delta*6.)
	else:
		_stride = move_toward(_stride,step if ready else 0.,delta*4)
	var low := .80 if crouch else ((.34 if spring else .18) if winding else 0.)
	# Bounded joint-target acceleration at either end of crouch travel.
	if not ready: low = 0.
	elif ceiling:
		low = maxf(low,_height)
		_height_rate = maxf(0.,_height_rate)
	else: low = maxf(low,_landing*.88)
	var rate := clampf((low-_height)*7.,-1.9,1.9)
	_height_rate = move_toward(_height_rate,rate,delta*14.)
	_height = clampf(_height+_height_rate*delta,0.,.80)
	if _braking: _drive = Vector2.ZERO
	_drive = Motion.approach(_drive,move if ready and not blocked else Vector2.ZERO,delta*6.).limit_length()
	_steer = move_toward(_steer,yaw if ready else 0.,delta*7.)
	if _locked: _steer = yaw if ready else 0.
	move = _drive
	yaw = _steer
	var desired := (forward*move.y+right*move.x).limit_length(1.)
	# Use measured progress to slow cycling against an obstruction.
	# Long limbs have a longer loaded swing. Freeze phase at rest.
	var progress: float = (root.linear_velocity-supports[0].velocity).dot(desired) if supported else 0.
	var advancing := clampf(progress/maxf(.05,efficiency*.62),0.,1.)
	_pace = move_toward(_pace, maxf(advancing,absf(yaw)), delta*5.)
	var cadence := (1.25 if boost else .87)*efficiency*_stride_rate*lerpf(.78,1.,_pace)
	if reach > 1.: cadence *= .98
	if reach < .55: cadence *= .60
	# Sideways steps need extra time to replant under the hip without
	# crossing soles. Rate-limited loaded knees drive the interval.
	if legs.size()==2 and legs[0].stage==2:
		cadence *= lerpf(1.,.62,maxf(smoothstep(.4,1.,absf(move.x)),absf(yaw)))
	if _stride > .01 and grounded:
		# Blend ground-relative travel with a motor-clock floor. A walker
		# needs a lead step from rest, and pivots advance without translation.
		var stride := (.98 if boost else .61)*efficiency/maxf(.01,cadence)
		var travel := absf(progress)*delta
		var clock := delta*cadence*stride
		var advance := lerpf(clock,minf(travel,clock*1.15),.24*absf(move.y))
		if _transit and not desired.is_zero_approx():
			var speed: float = (root.linear_velocity-supports[0].velocity).slide(Vector3.UP).length()
			stride = Motion.stride_length(speed,absf(move.x))
			advance = clampf(speed*delta,cadence*1.1*stride*delta,cadence*1.35*stride*delta)
			# The loaded high-range linkage cycles at 2.3 Hz. Advance on
			# measured travel as soon as that exceeds the lead-step rate.
			if _fast: advance = maxf(speed*delta,stride*delta*2.3)
		_phase = TAU*Motion.advance_step(_phase/TAU,advance,stride)
	_catch_step(world,machine,ready and not clash and not crouch and not jump and not winding
		and _stride<.01 and _height<.01 and _landing==0. and supply>.85,planted,ignore,delta)
	# A radial walker needs half its legs to carry the whole frame
	# during a full yaw sweep. Heavier rigs keep a short shuffle.
	var radial_swing := reach < .55 and rating >= m*2.
	for i in legs.size():
		var leg := _order[i]
		var phase := _phase+PI*(i%2)
		# Spend longer folding the knee than extending it. Each limb
		# retains its own phase shift and measured mechanical stops.
		if leg.stage > 1: phase -= .33*cos(phase)
		var turn := (leg.global_position-center).slide(Vector3.UP).cross(Vector3.UP).normalized()*yaw
		var stroke := clampf((desired+turn).dot(leg.global_basis.z),-1.,1.)
		var lift := sin(phase)*_stride
		# Free the trailing leg as soon as the opposite foot accepts
		# contact. A free knee can trade stall torque for swing speed.
		var rig: Dictionary = leg.get_meta(&"oem_rig")
		if planted.size()>=2 and planted.has(leg):
			var unload := sin(phase+.20)
			rig.load_fraction = 1.-(.57 if _fast else (.68 if leg.stage==1 else .48))*_stride*smoothstep(.0,.36,unload)
		# On a nearly horizontal LR-1 upper link, hip rotation produces
		# clearance. On upright limbs the knee must fold instead.
		# Long LS-2 steps need a clear fore-aft support lane. Keep
		# the short gait for pivots, side travel and bent-knee work.
		var extension := absf(move.y)*(1.-absf(yaw))*(1.-_height) if leg.stage==2 else 0.
		var excursion: float = [4. if radial_swing else 2.,19.+6.*extension,12.][leg.stage-1]
		var flex: float = [.15 if radial_swing else .10,1.60,.55][leg.stage-1]
		if spring:
			flex = 1.92
			extension = maxf(extension,.68)
		if _fast:
			excursion = 15.
			flex = 1.13
		var sweep := -cos(phase)*stroke*_stride*excursion
		if leg.stage==1: sweep += (12. if radial_swing else 10.)*lift
		# Lead the LD-3 hock into swing, counter-rotating its ankle so
		# the toe can clear the floor before the knee finishes folding.
		var hock := 6.*maxf(0.,sin(phase+.75))*_stride if leg.stage==3 else 0.
		# On digitigrade links the old symmetric negative half wave
		# extended a planted knee into the floor, lifting the chassis.
		# Use a shorter stance extension as soon as a real contact forms.
		if leg.stage==3 and planted.has(leg) and lift<0.:
			lift *= .60
		if leg==_catch:
			var clear := sin(PI*clampf(_elapsed/.44,0.,1.))
			var plant := smoothstep(.05,.33,_elapsed)*(1.-smoothstep(.49,.76,_elapsed))
			rig.load_fraction *= 1.-.80*smoothstep(.02,.45,clear)
			_pose(leg,clear*1.25,_direction*plant*11.,0.,1.)
		else:
			_pose(leg,_height+flex*lift,sweep,hock,extension)
		# Represent the desired footprint in each cartridge frame. Lateral
		# reach is asymmetric so opposing shoes do not sweep through one
		# another. Yaw leads the turn, returning during stance.
		var lateral := clampf((desired+turn).dot(leg.global_basis.x),-1.,1.)
		if absf(lateral)<.05 or (absf(move.x)<.40 and absf(yaw)<.05 and absf(forward.dot(leg.global_basis.z))>.86): lateral = 0.
		var wave := cos(phase)*_stride
		var roll := lateral*wave*(6. if leg.stage==1 else 8.)
		if leg.stage==1 and radial_swing: roll = lateral*wave*5.
		var side := (leg.global_position-center).dot(leg.global_basis.x)
		if leg.stage==3 and legs.size()==2:
			var midpoint := (legs[0].global_position+legs[1].global_position)*.5
			side = (leg.global_position-midpoint).dot(leg.global_basis.x)
			# The long heel and hock on a digitigrade leg swing across
			# the centreline when pivoting. Open the stance before yaw.
			var open := 8.*absf(yaw)
			if rig.has("leg_angles") and (clash or winding or _jump_wait>0.):
				open = maxf(open,2.5)
			roll -= signf(side)*open
		if roll*side>0. and legs.size()==2:
			var margin := .008 + (.03*absf(yaw) if leg.stage==3 else 0.)
			var lane := maxf(0.,absf(side)-rig.sole.x*.5-margin)
			roll = signf(roll)*minf(absf(roll),rad_to_deg(atan2(lane,maxf(.08,reach))))
		var swivel := -yaw*wave*(2. if leg.stage==3 else (5. if leg.stage==1 else 10.))
		rig.radial_swing = leg.stage==1 and radial_swing
		if rig.radial_swing: swivel -= lateral*cos(phase+.1)*_stride*28.
		# Level the sole in the support plane at touchdown.
		var floor_axis: Vector3 = planted[leg].normal if planted.has(leg) else Vector3.UP
		var bank := rad_to_deg(asin(clampf(leg.global_basis.x.dot(floor_axis),-.14,.14)))
		if absf(bank)<1.5 or floor_axis.y>.9999 or absf(lateral)<.05: bank = 0.
		OemLimbs.leg_angles(leg,Vector3(roll,swivel,bank-roll))
	if _stride>.01:
		# Meter tangential purchase at the sole during loaded travel.
		var purchase := lerpf(.30,.18,smoothstep(1.,1.35,reach))
		var friction := .035 + purchase*absf(move.y) if legs.size()==2 else .035
		if _transit: friction = .035 + .28*absf(move.y)
		if _fast: friction = .135 if _braking else .06
		if radial_swing: friction = .06
		if _treads.friction != friction: _treads.friction = friction
		for foot in feet:
			if not _materials.has(foot):
				_materials[foot] = foot.physics_material_override
				foot.physics_material_override = _treads
	else:
		_release_treads()
	if not ready:
		status = "Insufficient ground contact" if not grounded else "Balance load over feet"
		return
	# The charge comes from the current leg allocation. Reserve the
	# remaining watts for stance work during this interval.
	var charge := 0.
	if winding:
		# The spring's longer winding pass loses energy in its cam and
		# return damper. Rated power can bank at most 398 J in the pair.
		charge = (.60 if spring else .85)*watts*supply
		_stored += charge*minf(delta,_compression)
		_compression = maxf(0.,_compression-delta)
	_assist(root,supports,m,reach,radius,upright,desired,yaw,efficiency,reserve,watts*supply-charge,boost,crouch,idle or step < .01,error,delta)
	status = "No safe landing" if blocked else "%d/%d feet · %.0f kg support" % [supported,legs.size(),capacity_kg]
	if recovering: status = "Recovery step"
	if _notice>0.: status = "Jump needs ground and spare thrust"
	if ceiling: status = "Ceiling blocks standing or jumping"
	if clash: status = "Feet touching · offset shoes outward or use narrower plates"
	if not winding: return
	status = "Gathering feet"
	if _compression>0.: return
	# Account for recoil on loose support bodies. Impulse is split by
	# actual solver mass to avoid stretching the hinge chain.
	var reactions := {}
	for point in supports:
		var other := point.body as RigidBody3D
		if other and not other.freeze:
			reactions[other] = reactions.get(other,0.)+1./supported
	var inverse := 1./m
	for other in reactions: inverse += reactions[other]*reactions[other]/other.mass
	var impulse := minf(sqrt(2.*_stored/inverse),maxf(0.,capacity_kg-m)*launch_rate)
	if spring: impulse = minf(impulse,3.2*m)
	_clear_launch()
	if impulse/m<.55 or supported!=legs.size():
		_notice = .6
		return
	_jump_wait = .55
	for island in machine.roots:
		if island is RigidBody3D and not island.freeze:
			island.apply_central_impulse(Vector3.UP*island.mass*impulse/m)
	for other in reactions:
		other.apply_central_impulse(Vector3.DOWN*impulse*reactions[other])

func _assist(root: RigidBody3D,supports: Array[Dictionary],m: float,reach: float,radius: float,
		upright: Vector3,desired: Vector3,yaw: float,efficiency: float,reserve: float,
		watts: float,boost: bool,crouch: bool,standing: bool,error: Vector3,delta: float) -> void:
	var ground_speed := Vector3.ZERO
	for point in supports: ground_speed += point.velocity
	ground_speed /= supported
	var target := desired*(.98 if boost else .61)*efficiency*_stride_rate*(.6 if crouch else 1.)
	if _active[0].get_meta(&"oem_rig").get("radial_swing",false): target *= .65
	var speed := (root.linear_velocity-ground_speed).slide(Vector3.UP)
	var thrust := ((target-speed)*6. + target*1.5)*m
	if _transit:
		# The reach and slowest installed gearbox cap the stock request.
		# A larger stroke under prolonged load collapsed the loaded knee.
		var running := boost and _drive.y>.1 and not crouch
		var base_speed: float = AndroidChassis.NOMINAL[AndroidChassis.Attribute.WALK_MPS]
		var walk := Motion.speed(TUNING,base_speed,running,crouch)
		var ceiling := reach*_stride_rate*(.95 if running else .85)
		var travel := minf(walk,ceiling*(TUNING.crouch_multiplier if crouch else 1.))
		# Keep headroom for loaded knee travel and touchdown corrections.
		if _fast: travel = walk*.92
		target = desired*travel*efficiency
		var change: float = AndroidChassis.NOMINAL[AndroidChassis.Attribute.ACCELERATION_MPS2]*delta
		var command := Motion.planar(speed,desired,travel*efficiency,change)
		var velocity_error := Vector3(command.x,0.,command.y)-speed
		thrust = ((velocity_error/delta if _fast else velocity_error*10.) + target*1.5)*m
	var grip := 6.5
	if _fast: grip = _brake_grip if _braking else 8.55
	var traction := minf(m*grip*reserve, watts/maxf(.4,speed.length()))
	# Guard against demanding a lateral impulse the hip gearbox cannot
	# sustain through the full vertical lever of a single stance leg.
	if _active.size()==2:
		var hip := _active[0]
		var side := hip.global_basis.x.slide(Vector3.UP).normalized()
		var lateral := side.dot(thrust)
		var limit := traction if _fast else m*(1.4 if _transit else 1.15)*reserve
		thrust += side*(clampf(lateral,-limit,limit)-lateral)
	# A swinging hip contributes neither traction nor a stabilizing
	# couple. Budget each loaded drive at its installed torque rating.
	var moment := 0.
	if _fast:
		for part in _active:
			var rig: Dictionary = part.get_meta(&"oem_rig")
			if rig.load_fraction>0.: moment += rig.torque_nm
		traction = minf(traction,moment/maxf(reach,.9)*reserve)
	thrust = thrust.limit_length(traction)
	var spin := -yaw*efficiency*(1.4 if boost else 1.)
	if _locked: spin = -yaw*4.*efficiency
	if reach>1. and supported:
		for point in supports:
			if point.foot is InteractableObject and point.foot.fastened:
				spin *= .63
				break
	var requested_yaw := (spin-root.angular_velocity.y)*m*radius*maxf(radius,.32)*7.
	if _locked:
		requested_yaw *= 2.2
	var yaw_moment := clampf(requested_yaw,-traction*radius,traction*radius)
	var lever := clampf(reach*.49,.12,.52)
	if _fast: lever = moment/(m*9.81)
	var tilt := upright.cross(Vector3.UP)
	# Contact and hinge reactions can alternate sign every solver tick.
	# Filter the derivative only at rest, retaining fast stumble recovery.
	var spin_rate := root.angular_velocity.slide(Vector3.UP)
	_filtered_spin = _filtered_spin.lerp(spin_rate,1.-exp(-24.*delta)) if standing else spin_rate
	var damping := _filtered_spin
	# Continuous blending prevents repeated gain switching near rest.
	# Load eccentricity slightly biases the neutral attitude back toward
	# the support centroid. No integral term to wind up at saturation.
	var quiet := 0.
	if standing:
		quiet = 1.-smoothstep(.08,.45,maxf(tilt.length()*2.,maxf(speed.length(),damping.length())))
	var bias := Vector3.UP.cross(-error.slide(Vector3.UP)).limit_length(.06)*quiet
	var acceleration := (tilt+bias*.20)*lerpf(74.,38.,quiet)-damping*lerpf(11.,17.,quiet)
	requested_torque = acceleration*m*reach
	var torque := requested_torque.limit_length(m*9.81*lever*reserve)
	requested_torque += Vector3.UP*requested_yaw
	torque += Vector3.UP*yaw_moment
	# Shared positive mechanical work limit on stance assistance.
	var demand := maxf(0.,thrust.dot(speed))+maxf(0.,torque.dot(root.angular_velocity))
	if demand > watts:
		thrust *= watts/demand
		torque *= watts/demand
	# No vertical drive except a supported, energy-limited takeoff.
	var root_com := root.to_global(PhysicsServer3D.body_get_direct_state(root.get_rid()).center_of_mass_local)
	# Pitch/roll balance counters the moment from the actual traction
	# lever. The soles receive traction and steering. The frame gets
	# only a bounded restoring couple (including traction-induced yaw).
	var reaction := Vector3.ZERO
	for point in supports:
		var normal: Vector3 = point.normal
		var force := thrust.slide(normal)/supported
		force.y = minf(0.,force.y)
		var foot: RigidBody3D = point.foot
		foot.apply_force(force,point.point-foot.global_position)
		foot.apply_torque(Vector3.UP*torque.y/supported)
		reaction += (point.point-root_com).cross(force)
		var other := point.body as RigidBody3D
		if other and not other.freeze:
			other.apply_force(-force,point.point-other.global_position)

	last_torque = (torque-reaction).limit_length(m*9.81*lever*reserve)
	root.apply_torque(last_torque-Vector3.UP*torque.y)
	# React the post-limit couple, including the steering component.
	for point in supports:
		var other := point.body as RigidBody3D
		if other and not other.freeze: other.apply_torque(-last_torque/supported)
