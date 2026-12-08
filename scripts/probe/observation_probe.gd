class_name ObservationProbe
extends InteractableObject
## Flight thrust and leg adhesion act on the same free spherical body.
const RADIUS := 0.0375
const STANCE := 0.053
const SPEED := 6.0
const PRECISION := 1.0
const ACCEL := 19.0
const BRAKE := 26.0
const WALK := 0.36
const ACQUIRE := 0.34
var mode := "idle"
var up_normal := Vector3.UP
var command := Vector3.ZERO
var precision := false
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

static func recipe() -> Dictionary:
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	return {"recipe":"op01","title":"OP/01 · Observation Probe","category":"Inspection equipment","icon":"◉",
		"size":Vector3.ONE*RADIUS*2,"mass":0.18,"industrial":true,"shapes":[[sphere,null,Transform3D.IDENTITY]],
		"description":"Remotely piloted inspection probe with four retractable adhesive feet."}

func _ready() -> void:
	super()
	add_child(shell)
	add_to_group(&"observation_probes")
	lock_rotation = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.12
	angular_damp = 2.0

func deployable() -> bool:
	return state == State.WORLD and storage_owner == null and equipment_owner == null and not fastened and not freeze and not is_queued_for_deletion()

func launch() -> bool:
	if not deployable(): return false
	mode = "flight"
	status = ""
	support = null
	command = Vector3.ZERO
	sleeping = false
	_lost_time = 0
	FacilitySound.play(self,&"probe_latch",0.38)
	return true

func detach_surface() -> void:
	launch()

func set_command(direction: Vector3, fine: bool) -> void:
	command = direction.limit_length()
	precision = fine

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
	if not clearance_to(Vector3(hit.position)+Vector3(hit.normal)*STANCE):
		launch()
		status = "Approach obstructed"
		return false
	set_contact(hit)
	if not footprint(hit.position,hit.normal):
		launch()
		status = "Surface too narrow for the feet"
		return false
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
	var vel := Vector3.ZERO
	var solver := support
	if support is InteractableObject: solver = support.assembly_root()
	if solver is RigidBody3D:
		vel = ContactPush.point_velocity(solver,contact)
	var offset := global_position - target
	if mode == "approach" and offset.length()>.014:
		if offset.length() < _approach_best-.002:
			_approach_best = offset.length()
			_approach_stalled = 0
		else:
			_approach_stalled += delta
		if _approach_stalled > .8:
			launch()
			status = "Approach obstructed"
			return Vector3.ZERO
	var still_valid := footprint(contact,up_normal)
	if not still_valid:
		_lost_time += delta
		if _lost_time>.12:
			launch()
			return Vector3.ZERO
	else: _lost_time = 0
	if mode == "approach" and still_valid and offset.length()<.012 and shell.deploy>.85:
		mode = "nested" if _nesting else "surface"
		FacilitySound.play(self,&"probe_latch",0.55)
	if mode == "surface" and not command.is_zero_approx():
		var travel := command.slide(up_normal).limit_length()
		var lead := travel.normalized()
		var ahead := ray(global_position,global_position+lead*.083)
		if eligible(ahead) and ahead.normal.dot(lead)<-.68 and absf(ahead.normal.dot(up_normal))<.65:
			set_contact(ahead)
			_approach_best = INF
			_approach_stalled = 0
			mode = "approach"
			_nesting = false
			return vel
		var next := contact+travel*WALK*delta
		var patch := ray(next+up_normal*.065,next-up_normal*.014)
		if eligible(patch) and patch.normal.dot(up_normal)>.85 and footprint(next,up_normal) and offset.length()<.034:
			set_contact(patch)
			vel += travel*WALK
			_travel += travel.length()*WALK*delta
	return vel - (global_position-(support.to_global(anchor_local)+up_normal*STANCE)).limit_length(.13)*8.5

func _physics_process(delta: float) -> void:
	if not deployable():
		if mode != "idle": FacilitySound.loop(self,&"probe_hover",0.0)
		mode = "idle"
		support = null
		command = Vector3.ZERO
		if shell.deploy>0.0: shell.pose(Vector3.UP,heading,0.0,0.0,delta)
		return
	if mode == "idle": return
	var target := command*(PRECISION if precision else SPEED)
	if mode != "flight": target = step_support(delta)
	var gravity := Vector3.DOWN*float(ProjectSettings.get_setting("physics/3d/default_gravity"))*gravity_scale
	var acceleration := ((target-linear_velocity)*13.0).limit_length(ACCEL if target.dot(linear_velocity) >= linear_velocity.length_squared() else BRAKE)
	apply_central_force(mass*(acceleration-gravity))
	if is_instance_valid(support) and mode in ["surface","nested"]:
		var root_body: PhysicsBody3D = support.assembly_root() if support is InteractableObject else support
		if root_body is RigidBody3D and not root_body.freeze:
			var contact := support.to_global(anchor_local)
			root_body.apply_force(-mass*(acceleration-gravity),contact-root_body.global_position)
	var extending := mode in ["surface","approach","nested"]
	shell.pose(up_normal if extending else Vector3.UP,heading,1.0 if extending else 0.0,_travel,delta)
	# A bounded attitude servo turns the physical chassis. Optical yaw/pitch
	# stay independently stabilized while the legs negotiate a corner.
	var rotation_error := (shell.global_basis*global_basis.inverse()).orthonormalized().get_rotation_quaternion()
	if rotation_error.w<0: rotation_error = -rotation_error
	var angular_request := rotation_error.get_axis()*rotation_error.get_angle()*45.0-angular_velocity*8.0
	apply_torque(angular_request.limit_length(55.0)*(.4*mass*RADIUS*RADIUS))
	if mode == "surface" and shell.step_landed:
		var material := PhysicalContactSound.surface(support)
		var strength := .32 if material==&"fabric" else .49 if material==&"plastic" else .70
		FacilitySound.play(self,&"probe_tick",strength,support.to_global(anchor_local))
	FacilitySound.loop(self,&"probe_hover",.30 if mode=="flight" else 0.0)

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
