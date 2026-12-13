class_name ObservationProbe
extends InteractableObject
## Flight thrust and leg adhesion act on the same free spherical body.
const RADIUS := 0.0375
const STANCE := 0.053
const SPEED := 9.0
const BOOST_SPEED := 17.0
const PRECISION := 1.0
const ACCEL := 26.0
const BOOST_ACCEL := 50.0
const BRAKE := 36.0
const WALK := 0.90
const FINE_WALK := 0.20
const NOMINAL_MASS := 0.18
const JUMP_IMPULSE := 0.56
const ADHESION_N := 6.6
const MAX_GRAB_SPEED := 2.3
const MAX_GRAB_SPIN := 12.0
const SCRAMBLE_SECONDS := 0.32
const ACQUIRE := 0.34
var mode := "idle"
var up_normal := Vector3.UP
var command := Vector3.ZERO
var precision := false
var boosted := false
var optical_basis := Basis.IDENTITY
var heading := Vector3.FORWARD
var status := ""
var shell := ProbeHousing.new()
var support: PhysicsBody3D
var anchor_local := Vector3.ZERO
var normal_local := Vector3.UP
var _nesting := false
var _lost_time := 0.0
var _approach_best := INF
var _approach_stalled := 0.0
var _travel := 0.0
var _step_direction := Vector3.ZERO
var _scramble_left := 0.0
var _tap_impulse_left := 0.0
var _approach_age := 0.0
var _sweep := PhysicsTestMotionParameters3D.new()
var _impact := PhysicsTestMotionResult3D.new()

static func recipe() -> Dictionary:
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	return {"recipe":"op01","title":"OP/01 · Observation Probe","category":"Inspection equipment","icon":"◉",
		"size":Vector3.ONE*RADIUS*2,"mass":NOMINAL_MASS,"industrial":true,"shapes":[[sphere,null,Transform3D.IDENTITY]],
		"description":"Remotely piloted inspection probe with four retractable adhesive feet."}

func _ready() -> void:
	super()
	add_child(shell)
	add_to_group(&"observation_probes")
	lock_rotation = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.12
	angular_damp = 1.1
	max_contacts_reported = 1
	_sweep.max_collisions = 8
	_sweep.margin = 0.00001

func deployable() -> bool:
	return state == State.WORLD and storage_owner == null and equipment_owner == null and not fastened and not freeze and not is_queued_for_deletion()

func launch() -> bool:
	if not deployable(): return false
	# Ordinary hand drops lock loose equipment upright. Deploying the
	# spherical probe hands all three rotational axes back to Jolt.
	lock_rotation = false
	mode = "flight"
	status = ""
	support = null
	command = Vector3.ZERO
	boosted = false
	_scramble_left = 0.0
	_nesting = false
	sleeping = false
	_lost_time = 0
	FacilitySound.play(self,&"probe_latch",0.38)
	return true

func detach_surface() -> void:
	launch()

func set_optical_basis(look: Basis) -> void:
	optical_basis = look.orthonormalized()
	heading = -optical_basis.z

func jump_from_surface() -> bool:
	if mode != "surface" or not deployable() or not is_instance_valid(support):
		return false
	var at := support.to_global(anchor_local)
	var normal := (support.global_basis*normal_local).normalized()
	if not feet_reach(at,normal):
		return false
	var root_body := solver_body(support)
	var impulse := normal*JUMP_IMPULSE
	# The probe already carries the platform's point velocity from the stance
	# controller. The leg stroke adds a relative normal impulse to that motion.
	if root_body is RigidBody3D and not root_body.freeze:
		root_body.apply_impulse(-impulse,at-root_body.global_position)
	launch()
	apply_central_impulse(impulse)
	return true

func set_command(direction: Vector3, fine: bool, boost := false) -> void:
	command = direction.limit_length()
	precision = fine
	boosted = boost and not fine

func ray(a: Vector3, b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a,b,1,[get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)

func eligible(hit: Dictionary) -> bool:
	var body := hit.get("collider") as PhysicsBody3D
	return is_instance_valid(body) and not body is CharacterBody3D and not body is AuroraProbe and not body is ObservationProbe and (not body is InteractableObject or body.state == State.WORLD)

func seek(preferred: Vector3) -> Dictionary:
	if not preferred.is_zero_approx():
		var hit := ray(global_position,global_position+preferred.normalized()*ACQUIRE)
		if eligible(hit): return hit
	var best := {}
	var nearest := ACQUIRE
	for d: Vector3 in [Vector3.DOWN,heading,Vector3.LEFT,Vector3.RIGHT,Vector3.BACK,Vector3.FORWARD,Vector3.UP]:
		var hit := ray(global_position,global_position+d.normalized()*ACQUIRE)
		if eligible(hit):
			var distance := global_position.distance_to(hit.position)
			if distance < nearest:
				nearest = distance
				best = hit
	return best

func attach_surface(preferred := Vector3.ZERO) -> bool:
	return approach(preferred,false)

func nest(preferred := Vector3.ZERO) -> bool:
	if mode == "surface" and is_instance_valid(support):
		var at := support.to_global(anchor_local)
		if feet_reach(at,up_normal) and stable_contact(support,at):
			_nesting = true
			mode = "nested"
			command = Vector3.ZERO
			FacilitySound.play(self,&"probe_latch",0.65)
			return true
	return approach(preferred,true)

func approach(preferred: Vector3, nesting: bool) -> bool:
	if not deployable(): return false
	var hit := seek(preferred)
	if hit.is_empty():
		if mode != "flight": launch()
		status = "No supporting surface in reach"
		return false
	if not stable_contact(hit.collider,hit.position):
		return missed_contact("Too fast for the feet to grip")
	if not clearance_to(Vector3(hit.position)+Vector3(hit.normal)*STANCE):
		return missed_contact("Approach obstructed")
	set_contact(hit)
	if not footprint(hit.position,hit.normal):
		return missed_contact("Surface too narrow for the feet")
	_scramble_left = 0.0
	_approach_age = 0.0
	status = ""
	_nesting = nesting
	mode = "approach"
	_approach_best = INF
	_approach_stalled = 0
	command = Vector3.ZERO
	_lost_time = 0
	sleeping = false
	FacilitySound.play(self,&"probe_latch",0.50)
	return true

func solver_body(member: PhysicsBody3D) -> PhysicsBody3D:
	return member.assembly_root() if member is InteractableObject else member

func support_velocity(member: PhysicsBody3D, point: Vector3) -> Vector3:
	var body := solver_body(member)
	if body is RigidBody3D:
		return ContactPush.point_velocity(body,point)
	if body is StaticBody3D:
		return body.constant_linear_velocity + body.constant_angular_velocity.cross(point-body.global_position)
	return Vector3.ZERO

func stable_contact(member: PhysicsBody3D, point: Vector3) -> bool:
	var body := solver_body(member)
	var spin := angular_velocity
	if body is RigidBody3D:
		spin -= body.angular_velocity
	return (linear_velocity-support_velocity(member,point)).length() <= MAX_GRAB_SPEED and spin.length() <= MAX_GRAB_SPIN

func missed_contact(reason: String) -> bool:
	mode = "flight"
	status = reason
	support = null
	_nesting = false
	if _scramble_left <= 0:
		_scramble_left = SCRAMBLE_SECONDS
		_tap_impulse_left = 0.018
		FacilitySound.play(self,&"probe_latch",0.40)
	return false

func clearance_to(destination: Vector3) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ($CollisionShape3D as CollisionShape3D).shape
	query.transform = global_transform
	query.motion = destination-global_position
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	var sweep := get_world_3d().direct_space_state.cast_motion(query)
	return sweep.size()==2 and sweep[0]>=.999

func set_contact(hit: Dictionary) -> void:
	support = FasteningSystem.logical_body(hit.collider,hit.shape)
	up_normal = hit.normal
	normal_local = (support.global_basis.inverse()*up_normal).normalized()
	anchor_local = support.to_local(hit.position)

func supported(hit: Dictionary) -> bool:
	return eligible(hit) and FasteningSystem.logical_body(hit.collider,hit.shape) == support

func feet_reach(at: Vector3, normal: Vector3) -> bool:
	var offset := global_position-(at+normal*STANCE)
	return offset.length()<0.034 and global_basis.y.dot(normal)>0.70 and footprint(at,normal)

func footprint(at: Vector3, n: Vector3) -> bool:
	var side := n.cross(Vector3.RIGHT if absf(n.x)<.8 else Vector3.BACK).normalized()
	var tangent := n.cross(side)
	var count := 0
	for i in 4:
		var corner := at+(side*(1 if i%2==0 else -1)+tangent*(1 if i<2 else -1))*.023
		var hit := ray(corner+n*.065,corner-n*.014)
		if not eligible(hit): continue
		var fixed_seam := support is StaticBody3D and not support is AnimatableBody3D and hit.collider is StaticBody3D and not hit.collider is AnimatableBody3D and absf((Vector3(hit.position)-at).dot(n))<.003
		if (supported(hit) or fixed_seam) and hit.normal.dot(n)>.82:
			count += 1
	return count >= 3

func step_support(delta: float) -> Vector3:
	if not is_instance_valid(support) or support.is_queued_for_deletion() or not support.is_inside_tree() or (support is InteractableObject and support.state != State.WORLD):
		launch()
		return Vector3.ZERO
	up_normal = (support.global_basis * normal_local).normalized()
	var contact := support.to_global(anchor_local)
	var target := contact + up_normal*STANCE
	if global_position.distance_to(target)>ACQUIRE+.08:
		launch()
		return Vector3.ZERO
	var vel := support_velocity(support,contact)
	if mode == "approach":
		_approach_age += delta
		if not stable_contact(support,contact) or _approach_age > 2.0:
			missed_contact("Feet lost purchase")
			return Vector3.ZERO
	var offset := global_position - target
	if mode == "approach" and offset.length()>.014:
		if offset.length() < _approach_best-.002:
			_approach_best = offset.length()
			_approach_stalled = 0
		else:
			_approach_stalled += delta
		if _approach_stalled > .8:
			missed_contact("Approach obstructed")
			return Vector3.ZERO
	var still_valid := footprint(contact,up_normal)
	if not still_valid:
		_lost_time += delta
		if _lost_time>.12:
			missed_contact("Feet lost purchase")
			return Vector3.ZERO
	else: _lost_time = 0
	if mode == "approach" and still_valid and offset.length()<.012 and shell.deploy>.85 and global_basis.y.dot(up_normal)>.72 and (linear_velocity-vel).length()<0.95:
		mode = "nested" if _nesting else "surface"
		FacilitySound.play(self,&"probe_latch",0.55)
	_step_direction = Vector3.ZERO
	if mode == "surface" and not command.is_zero_approx():
		var actual := (linear_velocity-vel).slide(up_normal)
		if actual.length_squared() > 0.0001:
			_step_direction = actual.normalized()
			_travel += actual.length()*delta
		var speed := FINE_WALK if precision else WALK
		var travel := command.slide(up_normal).limit_length()
		var lead := travel.normalized()
		var ahead := ray(global_position,global_position+lead*.083)
		if eligible(ahead) and ahead.normal.dot(lead)<-.68 and absf(ahead.normal.dot(up_normal))<.65:
			set_contact(ahead)
			_approach_age = 0.0
			_approach_best = INF
			_approach_stalled = 0
			mode = "approach"
			_nesting = false
			return vel
		var next := contact+travel*speed*delta
		var patch := ray(next+up_normal*.065,next-up_normal*.014)
		if eligible(patch) and patch.normal.dot(up_normal)>.85 and footprint(next,up_normal) and offset.length()<.034:
			set_contact(patch)
			vel += travel*speed
	return vel - (global_position-(support.to_global(anchor_local)+up_normal*STANCE)).limit_length(.13)*8.5

func _physics_process(delta: float) -> void:
	if not deployable():
		if mode != "idle": FacilitySound.loop(self,&"probe_hover",0.0)
		mode = "idle"
		support = null
		command = Vector3.ZERO
		_scramble_left = 0
		if shell.deploy>0.0: shell.pose(0,0,Vector3.ZERO,0,delta)
		return
	if mode == "idle": return
	var target := Vector3.ZERO
	if mode != "flight":
		target = step_support(delta)
	if mode == "flight":
		target = command*(PRECISION if precision else BOOST_SPEED if boosted else SPEED)
	var gravity := Vector3.DOWN*float(ProjectSettings.get_setting("physics/3d/default_gravity"))*gravity_scale
	var drive_accel := BOOST_ACCEL if boosted and mode=="flight" else ACCEL
	var limit := drive_accel if target.dot(linear_velocity) >= linear_velocity.length_squared() else maxf(BRAKE,drive_accel)
	var acceleration := ((target-linear_velocity)*13.0).limit_length(limit)
	var force_limit := NOMINAL_MASS*(limit+9.8)
	var on_feet := mode in ["surface","nested"]
	var thrust := (mass*(acceleration-gravity)).limit_length(ADHESION_N if on_feet else force_limit)
	if mode == "flight":
		limit_wedged_step(linear_velocity+(thrust/mass+gravity)*delta,delta)
	apply_central_force(thrust)
	if is_instance_valid(support) and on_feet:
		var root_body := solver_body(support)
		if root_body is RigidBody3D and not root_body.freeze:
			var contact := support.to_global(anchor_local)
			root_body.apply_force(-thrust,contact-root_body.global_position)
	var extending := on_feet or mode=="approach"
	_scramble_left = maxf(0,_scramble_left-delta)
	var scramble := 1.0-_scramble_left/SCRAMBLE_SECONDS if _scramble_left>0 else 0.0
	var extension := 1.0 if extending or _scramble_left>0.08 else 0.0
	shell.pose(extension,_travel,global_basis.inverse()*_step_direction if on_feet else Vector3.ZERO,scramble,delta)
	if _scramble_left>0 and _tap_impulse_left>0:
		touch_scrambling_feet(delta)
	var attitude := optical_basis
	if extending:
		var forward := heading.slide(up_normal)
		if forward.length_squared()<.001: forward = optical_basis.y.slide(up_normal)
		if forward.length_squared()<.001: forward = optical_basis.x.slide(up_normal)
		attitude = Basis.looking_at(forward.normalized(),up_normal)
	var rotation_error := (attitude*global_basis.inverse()).orthonormalized().get_rotation_quaternion()
	if rotation_error.w<0: rotation_error = -rotation_error
	var angular_request := rotation_error.get_axis()*rotation_error.get_angle()*42.0-angular_velocity*7.5
	# Contact friction can roll the physical shell through the inspection view.
	var steering := 55.0
	if mode=="flight" and (get_contact_count()>0 or _scramble_left>0):
		steering = 8.0
	apply_torque(angular_request.limit_length(steering)*(.4*mass*RADIUS*RADIUS))
	if mode == "surface" and shell.step_landed:
		var material := PhysicalContactSound.surface(support)
		var strength := .32 if material==&"fabric" else .49 if material==&"plastic" else .70
		FacilitySound.play(self,&"probe_tick",strength,support.to_global(anchor_local))
	FacilitySound.loop(self,&"probe_hover",.30 if mode=="flight" else 0.0)

## A sphere may strike both lips of a narrow opening in one boost tick.
## Resolve simultaneous opposing normal impulses at the swept time of impact.
## Keep tangential speed and spin for the ordinary Jolt contact response.
func limit_wedged_step(predicted_velocity: Vector3, delta: float) -> void:
	if predicted_velocity.length_squared()*delta*delta < RADIUS*RADIUS:
		return
	_sweep.from = global_transform
	_sweep.motion = predicted_velocity*delta
	if not PhysicsServer3D.body_test_motion(get_rid(),_sweep,_impact):
		return
	var first := sweep_contact(0)
	var fraction := _impact.get_collision_safe_fraction()
	for i in range(1,_impact.get_collision_count()):
		if resolve_wedge(first,sweep_contact(i),predicted_velocity,fraction):
			return
	# Off-center entries strike one lip first. Sweep the remaining, sliding
	# portion of this same tick to find a second contact before passing it.
	var normal: Vector3 = first.normal
	if absf(normal.dot(predicted_velocity.normalized()))>0.93: return
	_sweep.from.origin += _sweep.motion*fraction+normal*0.00015
	_sweep.motion = _sweep.motion.slide(normal)*(1.0-fraction)
	if _sweep.motion.length_squared()<0.000001: return
	if PhysicsServer3D.body_test_motion(get_rid(),_sweep,_impact):
		for i in _impact.get_collision_count():
			if resolve_wedge(first,sweep_contact(i),predicted_velocity,fraction):
				return

func sweep_contact(index: int) -> Dictionary:
	var body := _impact.get_collider(index) as RigidBody3D
	var point := _impact.get_collision_point(index)
	var normal := _impact.get_collision_normal(index)
	var inverse_mass := 0.0
	var velocity := Vector3.ZERO
	if body and not body.freeze:
		inverse_mass = 1.0/ContactPush.effective_mass(body,point,normal)
		velocity = ContactPush.point_velocity(body,point)
	return {"body":body,"point":point,"normal":normal,"inverse_mass":inverse_mass,"velocity":velocity}

func resolve_wedge(a: Dictionary, b: Dictionary, velocity: Vector3, fraction: float) -> bool:
	var n1: Vector3 = a.normal
	var n2: Vector3 = b.normal
	var cosine := n1.dot(n2)
	var travel_axis := velocity.normalized()
	# Offset entries can hit two bevels whose uphill normals form an acute
	# angle. Their lateral components still oppose across the aperture.
	var lateral1 := n1.slide(travel_axis)
	var lateral2 := n2.slide(travel_axis)
	if lateral1.dot(lateral2) >= -0.025 or cosine < -0.9999: return false
	var v1 := n1.dot(velocity-Vector3(a.velocity))
	var v2 := n2.dot(velocity-Vector3(b.velocity))
	if v1>=0 or v2>=0: return false
	var inv1: float = 1.0/mass+a.inverse_mass
	var inv2: float = 1.0/mass+b.inverse_mass
	var coupling := cosine/mass
	# For two faces on the same movable assembly, its reaction at the
	# first point also changes the relative velocity of the second point.
	if a.body and a.body==b.body and not a.body.freeze:
		var state := PhysicsServer3D.body_get_direct_state(a.body.get_rid())
		if state:
			var center := state.transform*state.center_of_mass_local
			coupling += cosine*state.inverse_mass + (Vector3(a.point)-center).cross(n1).dot(state.inverse_inertia_tensor*((Vector3(b.point)-center).cross(n2)))
	var determinant := inv1*inv2-coupling*coupling
	if determinant<0.000001: return false
	var j1 := (-v1*inv2+v2*coupling)/determinant*(1.0-fraction)
	var j2 := (-v2*inv1+v1*coupling)/determinant*(1.0-fraction)
	if j1<=0 or j2<=0: return false
	apply_central_impulse(n1*j1+n2*j2)
	if a.body and not a.body.freeze: a.body.apply_impulse(-n1*j1,a.point-a.body.global_position)
	if b.body and not b.body.freeze: b.body.apply_impulse(-n2*j2,b.point-b.body.global_position)
	return true

func touch_scrambling_feet(delta: float) -> void:
	for foot in shell.feet:
		var hit := ray(global_position,foot.global_position)
		if not eligible(hit):
			continue
		var normal: Vector3 = hit.normal
		var depth := normal.dot(Vector3(hit.position)-foot.global_position)
		var relative := ContactPush.point_velocity(self,hit.position)-support_velocity(hit.collider,hit.position)
		var impulse := minf(_tap_impulse_left,clampf(depth*160.0-relative.dot(normal)*0.15,0.0,0.42)*delta)
		if impulse<=0: continue
		apply_impulse(normal*impulse,hit.position-global_position)
		var other := solver_body(hit.collider)
		if other is RigidBody3D and not other.freeze:
			other.apply_impulse(-normal*impulse,hit.position-other.global_position)
		_tap_impulse_left -= impulse

func capture_state() -> Dictionary:
	var result := {"mode":mode if deployable() else "idle","heading":InventoryItem.vector_array(heading)}
	if result.mode in ["approach","nested","surface"]:
		if not is_instance_valid(support) or support.is_queued_for_deletion():
			result.mode = "flight"
			return result
		result.nesting = _nesting
		result.support = WorldEntities.id_for(support)
		result.anchor = InventoryItem.vector_array(anchor_local)
		result.normal = InventoryItem.vector_array(normal_local)
	return result

func restore_state(world: Node, data: Dictionary) -> void:
	if not deployable() or data.mode == "idle": return
	launch()
	heading = WorldEntities.vector(data.heading).normalized()
	optical_basis = Basis.looking_at(heading,Vector3.UP if absf(heading.y)<0.98 else Vector3.BACK)
	if data.mode == "flight": return
	support = WorldEntities.resolve(world,data.get("support","")) as PhysicsBody3D
	if not is_instance_valid(support): return
	anchor_local = WorldEntities.vector(data.anchor)
	normal_local = WorldEntities.vector(data.normal).normalized()
	up_normal = (support.global_basis*normal_local).normalized()
	if global_position.distance_to(support.to_global(anchor_local))>ACQUIRE+.08:
		support = null
		return
	mode = data.mode
	_nesting = mode == "nested" or (mode=="approach" and data.get("nesting",false))
