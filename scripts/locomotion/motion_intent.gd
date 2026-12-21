extends RefCounted
## Dimensionless request, +X right and +Y forward. Each backend remains
## responsible for eligibility, speed, acceleration, support and actuation.
var move := Vector2.ZERO
var turn := 0.0
var boost := false
var crouch := false
var jump := false

func sample(axis: Vector2, steering: float, fast: bool, low: bool, leap: bool) -> void:
	move = axis.limit_length()
	turn = clampf(steering,-1.,1.)
	boost = fast
	crouch = low
	jump = leap

func stop() -> void:
	sample(Vector2.ZERO,0.,false,false,false)

func local_direction() -> Vector3:
	return Vector3(move.x,0.,-move.y)

static func approach(current: Vector2,target: Vector2,delta_speed: float) -> Vector2:
	return Vector2(move_toward(current.x,target.x,delta_speed),move_toward(current.y,target.y,delta_speed))

static func advance_step(phase: float,travel: float,stride: float) -> float:
	return fposmod(phase+travel/stride,1.) if stride>0. else phase

static func speed(tuning: LocomotionTuning,base: float,sprinting: bool,low: bool,walk_load := 1.,sprint_load := 1.) -> float:
	var multiplier := tuning.sprint_multiplier*sprint_load if sprinting else walk_load
	return base * multiplier * (tuning.crouch_multiplier if low else 1.)

static func stride_length(speed_mps: float,lateral: float) -> float:
	return (lerpf(.82,1.88,smoothstep(0.,4.,speed_mps)) + .34*smoothstep(4.,6.4,speed_mps)) * (1.-.25*lateral)

static func planar(velocity: Vector3,direction: Vector3,target_speed: float,change: float) -> Vector2:
	return approach(Vector2(velocity.x,velocity.z),Vector2(direction.x,direction.z)*target_speed,change)
