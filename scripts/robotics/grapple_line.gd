extends RefCounted
## One straight, unilateral line. This solver has no input, battery, arm or
## crane dependencies. Submit current solver roots and physical endpoints.
const LIMIT_M := 8.0
const STOP_M := .23
const SPEED := .75
const RATING_N := 2200.0
const SLIP_M := .065
const EFFICIENCY := .825
var target: PhysicsBody3D
var upper := false
var local: Vector3
var paid: float
var motor := 0 # -1 wind, +1 pay out, 0 spring brake
var unloading := false
var slipping := false
var tension := 0.
var speed := 0.
var visual: MeshInstance3D

func brake() -> void:
	motor = 0
	unloading = false
	speed = 0.

func _end(root: PhysicsBody3D,point: Vector3,axis: Vector3) -> Vector2:
	if root is RigidBody3D and not root.freeze:
		var state := PhysicsServer3D.body_get_direct_state(root.get_rid())
		if state:
			var lever := point-root.global_position-state.center_of_mass
			var torque := lever.cross(axis)
			var inverse := state.inverse_mass + torque.dot(state.inverse_inertia_tensor*torque)
			return Vector2(axis.dot(state.linear_velocity + state.angular_velocity.cross(lever)),inverse)
	if root is StaticBody3D:
		var v: Vector3 = root.constant_linear_velocity + root.constant_angular_velocity.cross(point-root.global_position)
		return Vector2(axis.dot(v),0.)
	return Vector2.ZERO

## Project only outward relative velocity at the cable limit. The effective
## inverse mass includes both lever arms. Slack is never a pushing spring.
## A slipping clutch prevents storing meters of error against a blocked drum.
func solve(a: PhysicsBody3D,b: PhysicsBody3D,from: Vector3,to: Vector3,watts: float,dt: float) -> bool:
	var span := from.distance_to(to)
	if span > LIMIT_M+SLIP_M or span < .005: return false
	var axis := from.direction_to(to)
	var start := _end(a,from,axis)
	var end := _end(b,to,axis)
	var inverse := start.y+end.y
	var limit := minf(SPEED,watts*EFFICIENCY/RATING_N)
	var previous := paid
	paid = clampf(paid + motor*limit*dt,STOP_M,LIMIT_M)
	speed = (paid-previous)/dt
	var stretch := span-paid
	# Dissipate residual extension gradually. Never convert an overload to
	# a snap on the next tick, even when a snag suddenly comes free.
	var closure := minf(stretch/dt, -speed + clampf((span-previous)*22.,0.,.75))
	var impulse := maxf(0.,end.x-start.x+closure)/inverse if inverse>.000001 else (INF if closure>0. else 0.)
	slipping = impulse > RATING_N*dt or stretch>SLIP_M
	if slipping:
		paid = maxf(paid,minf(span,LIMIT_M))
		if motor<0: brake()
	tension = minf(impulse/dt,RATING_N)
	if tension > 0.:
		var pull := axis*(tension*dt)
		if a is RigidBody3D and not a.freeze: a.apply_impulse(pull,from-a.global_position)
		if b is RigidBody3D and not b.freeze: b.apply_impulse(-pull,to-b.global_position)
	if (motor<0 and paid<=STOP_M) or (motor>0 and paid>=LIMIT_M): brake()
	return true

func detach() -> void:
	if is_instance_valid(visual): visual.queue_free()
	brake()

func display(parent: Node3D,from: Vector3,to: Vector3,drop: float) -> void:
	if not is_instance_valid(visual):
		visual = MeshInstance3D.new()
		visual.name = "RecoveryLine"
		visual.top_level = true
		visual.mesh = ImmediateMesh.new()
		visual.material_override = FacilityPalette.get_surface("yellow")
		parent.add_child(visual)
	visual.global_position = from
	var mesh := visual.mesh as ImmediateMesh
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var span := to-from
	var normal := span.cross(Vector3.UP).normalized()
	if normal.is_zero_approx(): normal = Vector3.RIGHT
	var previous := Vector3.ZERO
	for i in range(1,9):
		var t := i/8.
		var current := span*t+Vector3.DOWN*(drop*4.*t*(1.-t))
		var binormal := previous.direction_to(current).cross(normal)
		for j in 6:
			var r0 := normal*cos(j*TAU/6.)+binormal*sin(j*TAU/6.)
			var r1 := normal*cos((j+1)*TAU/6.)+binormal*sin((j+1)*TAU/6.)
			for corner: int in [0,2,1,2,3,1]:
				var outward := r0 if corner%2==0 else r1
				mesh.surface_set_normal(outward)
				mesh.surface_add_vertex((previous if corner<2 else current)+outward*.007)
		previous = current
	mesh.surface_end()
