extends RefCounted
## One simulation update, keyed by actual limb. No node ownership or timers.
## The physical grip constraint survives even when a manual motor jog wins.
const PRIORITY := {
	&"idle": 0, &"swing": 1, &"contact": 2, &"crawl": 3, &"reach": 4,
	&"equipment": 5, &"draw": 6, &"grip": 7, &"climb": 8, &"manual": 9
}
var _choices := {}
var _targets := {}

func begin() -> void:
	_choices.clear()
	_targets.clear()

func request(limb: Node, action: StringName, point := Vector3.ZERO) -> bool:
	if not is_instance_valid(limb) or not point.is_finite() or not PRIORITY.has(action): return false
	var current := owner(limb)
	if current != &"" and PRIORITY[current] > PRIORITY[action]: return false
	var id := limb.get_instance_id()
	_choices[id] = action
	_targets[id] = point
	return true

func owner(limb: Node) -> StringName:
	return _choices.get(limb.get_instance_id(), &"") if is_instance_valid(limb) else &""

func target(limb: Node) -> Vector3:
	return _targets.get(limb.get_instance_id(), Vector3.ZERO) if is_instance_valid(limb) else Vector3.ZERO

## Reject unreachable world points before submitting a new contact. Existing
## load-bearing constraints use their own force/extension checks instead.
static func reachable(origin: Vector3, point: Vector3, radius: float) -> bool:
	return radius > 0. and point.is_finite() and origin.distance_squared_to(point) <= radius*radius
