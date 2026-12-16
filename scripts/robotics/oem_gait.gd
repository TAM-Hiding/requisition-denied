class_name OemGait
extends RefCounted
## Contact-limited tread assistance complements the single-axis leg bearings.
## The same stance solver handles opposed, radial and asymmetric layouts.
var status := "Idle"
var supported := 0
var capacity_kg := 0.0
var _phase := 0.0
var _stride := 0.0
var _height := 0.0
var _jump_down := false
var _since_contact := {}
var _jump_wait := 0.
var _order: Array[VehicleModule] = []
var _materials := {}
var _treads := PhysicsMaterial.new()
var _active: Array[VehicleModule] = []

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

## Transfer only recent support geometry. Never transfer stride, jump or
## steering commands to the independent standing controller.
func inherit_contacts(source: OemGait) -> void:
	_since_contact = source._since_contact.duplicate()
	_active.assign(source._active)
	_order.assign(source._order)

func reset() -> void:
	_release_treads()
	for leg in _active:
		if is_instance_valid(leg):
			leg.get_meta(&"oem_rig").targets = []
	_active.clear()
	_order.clear()
	_since_contact.clear()
	_jump_wait = 0.
	_phase = 0
	_stride = 0
	_height = 0
	_jump_down = false
	supported = 0
	capacity_kg = 0
	status = "Idle"

func _floor(foot: RigidBody3D, own: Dictionary) -> Dictionary:
	var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
	if not state: return {}
	for i in state.get_contact_count():
		var other := state.get_contact_collider_object(i) as PhysicsBody3D
		var normal := state.get_contact_local_normal(i)
		if other == null or own.has(other) or normal.y < .75: continue
		return {"body":other,"point":state.get_contact_local_position(i),
			"velocity":state.get_contact_collider_velocity_at_position(i),"normal":normal}
	return {}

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

func tick(world: Node,machine: Dictionary,move: Vector2,yaw: float,boost: bool,crouch: bool,jump: bool,scale: float,delta: float,idle := false) -> void:
	var root := machine.root as RigidBody3D
	var legs: Array[VehicleModule] = []
	var supports: Array[Dictionary] = []
	var planted := {}
	var contact_planes := {}
	var feet: Array[RigidBody3D] = []
	var center := Vector3.ZERO
	var upright := Vector3.ZERO
	var own := {}
	var com := Vector3.ZERO
	var watts := 0.0
	var rating := 0.
	var reach := 0.
	var m: float = machine.mass_kg
	if root == null or root.freeze or m <= 0.0 or scale <= 0.0 or not machine.controlled:
		reset()
		status = "Need a powered free frame"
		return
	for island in machine.roots:
		own[island] = true
		if island is RigidBody3D:
			var state := PhysicsServer3D.body_get_direct_state(island.get_rid())
			if state: com += island.to_global(state.center_of_mass_local)*island.mass
	com /= m
	capacity_kg = 0.
	for leg: VehicleModule in machine.roles.get(&"leg",[]):
		if not leg.functional() or leg.global_basis.y.y > -.65: continue
		var rig: Dictionary = leg.get_meta(&"oem_rig")
		var foot := world.fastening.physics_root(rig.joints.back()) as RigidBody3D
		if not foot or foot.freeze or foot == root or foot in feet: continue
		var load := leg.rated_capacity_kg
		var at: Vector3 = rig.datum.global_position
		var ground := _floor(foot,own)
		if not ground.is_empty():
			supports.append(ground)
			planted[leg] = true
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
	if legs.size()<2 or m > rating:
		status = "Need two downward legs" if legs.size()<2 else "Overload · %.0f kg leg rating" % rating
		_release_treads()
		return
	center /= legs.size()
	reach /= legs.size()
	upright = upright.normalized()
	var forward: Vector3 = machine.forward.slide(Vector3.UP).normalized()
	var right := forward.cross(Vector3.UP)
	var footprint := PackedVector2Array()
	var radius := 0.
	for leg in legs:
		var rig: Dictionary = leg.get_meta(&"oem_rig")
		var offset: Vector3 = rig.datum.global_position-center
		radius = maxf(radius,offset.slide(Vector3.UP).length())
		# A swinging foot contributes to the stance envelope for part of
		# a step, but a leg hanging off a ledge cannot support it indefinitely.
		_since_contact[leg] = 0. if planted.has(leg) else _since_contact.get(leg,INF)+delta
		if _since_contact[leg] > .35: continue
		var extent: Vector2 = [Vector2(.032,.032),Vector2(.068,.1225),Vector2(.139,.205)][leg.stage-1]
		var sole: Basis = rig.datum.global_basis
		for x: int in [-1,1]:
			for z: int in [-1,1]:
				var edge := offset+sole.x*x*extent.x+sole.z*z*extent.y
				footprint.append(Vector2(edge.x,edge.z))
		# Fabricated shoes enlarge the stance only on an actual contact
		# plane. A high-mounted counterweight is not a foot.
		if planted.has(leg):
			var foot: RigidBody3D = feet[legs.find(leg)]
			for member in world.fastening.connected_members(foot):
				if member == foot or not member is InteractableObject: continue
				var bounds := ContainerPacking.local_bounds(member)
				if not bounds.has_volume(): continue
				var corners: Array[Vector3] = []
				for corner in 8: corners.append(member.to_global(bounds.get_endpoint(corner)))
				var bottom: float = corners.map(func(p): return p.y).min()
				if absf(bottom-float(contact_planes[leg])) > .045: continue
				for point in corners:
					if point.y-bottom > .035: continue
					var edge := point-center
					footprint.append(Vector2(edge.x,edge.z))
					radius = maxf(radius,edge.slide(Vector3.UP).length())
	var error := com-center
	var balanced := not footprint.is_empty() and Geometry2D.is_point_in_polygon(Vector2(error.x,error.z),Geometry2D.convex_hull(footprint))
	var step := maxf(move.length(),absf(yaw))
	var grounded := supported*2>=legs.size()
	var ready := grounded and balanced and radius>.06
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
		scale = machine.oem_scale
		if scale < .05:
			machine.cluster.balance_duty = 0.
			MachinePower.sample(machine,delta)
			return
	var supply := clampf(scale,0,1)
	var reserve := minf(1.,capacity_kg/m)*supply
	var efficiency := minf(clampf(watts*supply/(m*3.),0.,1.),.50*rating/m)
	_stride = move_toward(_stride,step if ready else 0.,delta*4)
	_height = move_toward(_height,.80 if crouch and ready else 0.,delta*1.4)
	_phase = fmod(_phase+delta*TAU*(1.25 if boost else .87)*efficiency,TAU)
	var desired := (forward*move.y+right*move.x).limit_length(1.)
	for i in legs.size():
		var leg := _order[i]
		var phase := _phase+PI*(i%2)
		# Spend longer folding the knee than extending it. Each limb
		# retains its own phase shift and measured mechanical stops.
		if leg.stage > 1: phase -= .33*cos(phase)
		var turn := (leg.global_position-center).cross(Vector3.UP).normalized()*yaw
		var stroke := clampf((desired+turn).dot(leg.global_basis.z),-1.,1.)
		var lift := sin(phase)*_stride
		# On a nearly horizontal LR-1 upper link, hip rotation produces
		# clearance. On upright limbs the knee must fold instead.
		# Long LS-2 steps need a clear fore-aft support lane. Keep
		# the short gait for pivots, side travel and bent-knee work.
		var extension := absf(move.y)*(1.-absf(yaw))*(1.-_height) if leg.stage==2 else 0.
		var excursion: float = [2.,19.+10.*extension,12.][leg.stage-1]
		var flex: float = [.10,1.60,.55][leg.stage-1]
		var sweep := -cos(phase)*stroke*_stride*excursion
		if leg.stage==1: sweep += 10.*lift
		# Lead the LD-3 hock into swing, counter-rotating its ankle so
		# the toe can clear the floor before the knee finishes folding.
		var hock := 6.*maxf(0.,sin(phase+.75))*_stride if leg.stage==3 else 0.
		_pose(leg,_height+flex*lift,sweep,hock,extension)
	if _stride>.01:
		# More purchase during biped strides. Single-axis bearings
		# still need lateral slip to turn and sidestep.
		var friction := .035 + .125*absf(move.y) if legs.size()==2 else .035
		if _treads.friction != friction: _treads.friction = friction
		for foot in feet:
			if not _materials.has(foot):
				_materials[foot] = foot.physics_material_override
				foot.physics_material_override = _treads
	else:
		_release_treads()
	_jump_wait = maxf(0.,_jump_wait-delta)
	var fire := jump and not _jump_down and _jump_wait == 0.
	_jump_down = jump
	if not ready:
		status = "Insufficient ground contact" if not grounded else "Balance load over feet"
		return
	_assist(root,supports,m,reach,radius,upright,desired,yaw,efficiency,reserve,watts*supply,boost,crouch,idle or step < .01)
	status = "%d/%d feet · %.0f kg support" % [supported,legs.size(),capacity_kg]
	if fire:
		var dv := minf(sqrt(.55*watts*supply/m),maxf(0.,capacity_kg/m-1.)*1.4)
		if dv<.55 or supported!=legs.size():
			status = "Jump needs all feet and spare thrust"
		else:
			_jump_wait = .55
			# Distribute the ground impulse across the articulated mass.
			# A single impulse at the cluster would stretch light links.
			for island in machine.roots:
				if island is RigidBody3D and not island.freeze:
					island.apply_central_impulse(Vector3.UP*island.mass*dv)
			for point in supports:
				var other := point.body as RigidBody3D
				if other and not other.freeze:
					other.apply_central_impulse(Vector3.DOWN*m*dv/supported)

func _assist(root: RigidBody3D,supports: Array[Dictionary],m: float,reach: float,radius: float,
		upright: Vector3,desired: Vector3,yaw: float,efficiency: float,reserve: float,
		watts: float,boost: bool,crouch: bool,standing: bool) -> void:
	var ground_speed := Vector3.ZERO
	for point in supports: ground_speed += point.velocity
	ground_speed /= supported
	var target := desired*(.98 if boost else .69)*efficiency*(.6 if crouch else 1.)
	var speed := (root.linear_velocity-ground_speed).slide(Vector3.UP)
	var thrust := ((target-speed)*6. + target*1.5)*m
	var traction := minf(m*6.5*reserve, watts/maxf(.4,speed.length()))
	thrust = thrust.limit_length(traction)
	var spin := -yaw*efficiency*(1.4 if boost else 1.)
	var yaw_moment := clampf((spin-root.angular_velocity.y)*m*radius*maxf(radius,.32)*7.,-traction*radius,traction*radius)
	var lever := clampf(reach*.49,.12,.52)
	var tilt := upright.cross(Vector3.UP)
	var damping := root.angular_velocity.slide(Vector3.UP)
	# Use the original recovery authority during a stumble or mid-step
	# release. A quiet stance instead uses a softer, more dissipative loop.
	var quiet := standing and upright.y > .985 and speed.length() < .12 and damping.length() < .4
	var torque := ((tilt*(42. if quiet else 74.)-damping*(19. if quiet else 11.))*m*reach).limit_length(m*9.81*lever*reserve)
	torque += Vector3.UP*yaw_moment
	# No vertical drive except a supported, energy-limited takeoff.
	for point in supports:
		var normal: Vector3 = point.normal
		var force := thrust.slide(normal)/supported
		force.y = minf(0.,force.y)
		root.apply_central_force(force)
		var other := point.body as RigidBody3D
		if other and not other.freeze:
			other.apply_force(-force,point.point-other.global_position)
			other.apply_torque(-torque/supported)
	root.apply_torque(torque)
