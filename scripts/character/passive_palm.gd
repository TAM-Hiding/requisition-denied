extends RefCounted
## A stationary visual rest. No grip, constraint, or motion command is created.
var target := Vector3.ZERO
var wrist := Transform3D.IDENTITY
var index := 1
var reason := "idle"
var weight := 0.
var probes := 0
var _surface: PhysicsBody3D
var _refresh := 0.
var _dwell := 0.
var _heading := Vector3.ZERO
var _pitch := 0.

func _ray(actor: OtisController,a: Vector3,b: Vector3) -> Dictionary:
	probes += 1
	return actor.locomotion.ray(a,b)

func _sample(actor: OtisController,limb: Dictionary,forward: Vector3) -> bool:
	# First find a vertical face. If there is no face at chest level, probe
	# downward to the near worktop. Never plant on a mobile piece of stock.
	var shoulder: Vector3 = limb.shoulder.global_position
	var start := actor.global_position + actor.global_basis.x * .204 + Vector3.UP*1.31
	var hit := _ray(actor,start,start+forward*.595)
	var wall := not hit.is_empty()
	if not wall:
		start += forward*.448
		hit = _ray(actor,start,start+Vector3.DOWN*.43)
	if hit.is_empty():
		reason = "no surface"
		return false
	var body: Object = hit.collider
	if not body is StaticBody3D or body is AnimatableBody3D:
		reason = "moving surface"
		return false
	var normal: Vector3 = hit.normal
	var point: Vector3 = hit.position
	if wall:
		if absf(normal.y)>.12 or normal.dot(forward)>-.90 or actor.camera.rotation.x<(-.64 if weight>0. else -.49):
			reason = "face direction"
			return false
	elif normal.y<.97 or actor.camera.rotation.x>(-.31 if weight>0. else -.47):
		reason = "look down"
		return false
	# Local -Y runs to the fingertips, -Z faces into the surface.
	var y := (Vector3.DOWN if wall else -forward).slide(normal).normalized()
	var frame := Basis(y.cross(normal),y,normal)
	var origin := point + normal*.038 + y*.075
	var span: float = limb.forearm.get_parent().position.length()+limb.hand.get_parent().position.length()
	if not preload("res://scripts/character/limb_requests.gd").reachable(shoulder,origin,span-.003) or shoulder.distance_to(origin)<.24:
		reason = "out of reach"
		return false
	if not _ray(actor,shoulder,origin).is_empty() or not _ray(actor,origin,origin-y*.15).is_empty():
		reason = "obstructed"
		return false
	if body!=_surface or target.distance_to(point)>.045:
		_dwell = 0.
	_surface = body
	target = point
	wrist = Transform3D(frame,origin)
	reason = "wall" if wall else "bench"
	return true

func update(actor: OtisController,limb: Dictionary,free: bool,delta: float) -> void:
	var forward := -actor.global_basis.z
	var eligible := free and actor.controls_enabled and actor.is_on_floor() and not actor.probe_piloting \
		and actor.velocity.length() < (.21 if weight>0. else .065) \
		and _heading.dot(forward)>.994
	_heading = forward
	if absf(actor.camera.rotation.x-_pitch)>.12: _refresh = 0.
	_pitch = actor.camera.rotation.x
	_refresh -= delta
	if not eligible:
		_surface = null
		reason = "occupied or moving"
		_refresh = 0.
	elif _refresh<=0.:
		_refresh = .10
		if not _sample(actor,limb,forward): _surface = null
	if is_instance_valid(_surface) and _surface.is_inside_tree():
		_dwell += delta
	else:
		_surface = null
		_dwell = 0.
	weight = move_toward(weight,1. if _dwell>.30 else 0.,delta*(3.6 if _dwell>.30 else 7.5))

var _tool_clearance := 0.
var _clear_goal := 0.
var _clear_tick := 0.

func clear_worktop(actor: OtisController,holding: bool,delta: float) -> float:
	# Keep an un-aimed ready tool clear of a static worktop. The real bore
	# and use path remain subject to the normal equipment clearance checks.
	_clear_tick -= delta
	if not holding:
		_clear_goal = 0.
		_clear_tick = 0.
	elif _clear_tick<=0.:
		_clear_tick = .12
		_clear_goal = 0.
		var start := actor.to_global(Vector3(.24,1.35,-.47))
		var hit := _ray(actor,start,start+Vector3.DOWN*.46)
		if not hit.is_empty() and hit.collider is StaticBody3D and hit.normal.y>.97:
			var height := actor.to_local(hit.position).y
			_clear_goal = clampf((height-.89)*1.8,0.,.43)
	_tool_clearance = move_toward(_tool_clearance,_clear_goal,delta*2.)
	return _tool_clearance
