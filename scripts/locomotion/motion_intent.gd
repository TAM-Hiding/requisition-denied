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
