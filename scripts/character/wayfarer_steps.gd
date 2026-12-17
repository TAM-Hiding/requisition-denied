extends RefCounted
## Visual-only upright steps. A foot advances through stance at the exact
## speed the capsule travels over the floor. The return stroke clears the
## floor and prepositions the foot for the next contact.
const SOLE_HEIGHT := .0895
var _cycle := 0.
var _phase := 0.
var _direction := Vector3.ZERO
var _last_speed := 0.
var weight := 0.
var shift := 0.
var twist := 0.
var anchors := [Vector3.ZERO, Vector3.ZERO]
var ground := [Vector3.UP, Vector3.UP]
var toe_pitch := [0.,0.]
var reach := [0., 0.]

func reset() -> void:
	_cycle = 0.
	weight = 0.
	_phase = 0.

func advance(actor: OtisController, delta: float) -> bool:
	var speed := actor.velocity.slide(Vector3.UP).length()
	if speed > .05 and actor.locomotion.stride_length > 0.:
		_cycle = actor.locomotion.stride_length
		_phase = actor.locomotion.step_phase
		_last_speed = speed
		var heading := actor.global_basis.inverse() * actor.velocity.slide(Vector3.UP).normalized()
		_direction = heading if weight == 0. else _direction.lerp(heading, 1. - exp(-22. * delta))
	if _cycle == 0.: return false
	weight = move_toward(weight, 1. if speed > .05 else 0., delta * 7.)
	if weight == 0.:
		reset()
		return false
	var lateral := absf(_direction.x)
	var pace := smoothstep(0., 4., _last_speed)
	var run := smoothstep(4., 6.4, _last_speed)
	# Shorter steps to the side keep the two feet in separate lanes.
	var stance := lerpf(.39, .54, pace) * (1. - .45 * lateral)
	var duty := stance / _cycle
	shift = -cos(TAU * (_phase - duty * .5)) * weight
	for i in 2:
		var side := -1. if i == 0 else 1.
		var phase := fposmod(_phase + i * .5, 1.)
		var stroke := (.5 - phase / duty) * stance
		var lift := 0.
		toe_pitch[i] = 0.
		if phase > duty:
			var swing := (phase - duty) / (1. - duty)
			# Brief follow-through on lift-off and a heel lead on landing.
			var edge := minf(swing,1.-swing)
			var follow := sin(TAU*swing) * exp(-pow(edge/.125,2.)) / TAU
			stroke = stance * (smoothstep(0.,1.,swing) - .5) - (_cycle-stance) * follow
			lift = (.075 + pace*.05 + run*.055) * pow(sin(PI*swing), 1.6)
			toe_pitch[i] = .165 * _direction.z * sin(TAU*swing) * smoothstep(0.,.25,edge) * weight
		var offset := _direction * stroke * weight
		offset.x += side * (.132 + .114 * lateral * weight)
		var point := actor.to_global(offset)
		var hit := actor.locomotion.ray(point + Vector3.UP*.16, point + Vector3.DOWN*.16)
		var normal := Vector3.UP
		if not hit.is_empty() and hit.normal.y >= .75:
			normal = hit.normal
			point.y = hit.position.y
		ground[i] = normal
		anchors[i] = point + normal * (SOLE_HEIGHT + .002) + Vector3.UP * (lift * weight)
		reach[i] = -offset.z / .30
	twist = (reach[0] - reach[1]) * .5
	return true

func place(rig: Node3D, core: Node3D, limbs: Array[Dictionary]) -> void:
	# Limit pelvis height by both actual leg lengths. A planted heel at
	# full extension cannot remain on the ground at the idle hip height.
	for i in 2:
		var limb := limbs[i]
		var span: float = limb.shin.get_parent().position.length() + limb.foot.get_parent().position.length()
		var target: Vector3 = anchors[i] - limb.thigh.global_position
		var max_height := sqrt(maxf(0., (span - .001) ** 2 - target.x ** 2 - target.z ** 2))
		core.position.y -= clampf(-target.y - max_height, 0., maxf(0.,core.position.y-.825))
	for i in 2:
		var limb := limbs[i]
		var thigh: Node3D = limb.thigh
		var shin: Node3D = limb.shin
		var foot: Node3D = limb.foot
		var upper: float = shin.get_parent().position.length()
		var lower: float = foot.get_parent().position.length()
		var target: Vector3 = rig.global_basis.inverse() * (anchors[i] - thigh.global_position)
		var radius := clampf(target.length(), absf(upper-lower)+.001, upper+lower-.001)
		var bend := acos(clampf((radius*radius-upper*upper-lower*lower)/(2.*upper*lower),-1.,1.))
		var roll := atan2(target.x,-target.y)
		var pitch := atan2(-target.z, Vector2(target.x,target.y).length()) + atan2(lower*sin(bend),upper+lower*cos(bend))
		thigh.global_basis = rig.global_basis * Basis(Vector3.BACK,roll) * Basis(Vector3.RIGHT,pitch)
		shin.rotation = Vector3(-bend,0,0)
		var up: Vector3 = ground[i]
		foot.global_basis = Basis.looking_at((-rig.global_basis.z).slide(up),up) * Basis(Vector3.RIGHT,toe_pitch[i])
