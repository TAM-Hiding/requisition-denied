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
