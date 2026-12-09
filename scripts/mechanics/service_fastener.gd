class_name ServiceFastener
extends RefCounted

enum Condition { INTACT, SEIZED, LOOSE, BROKEN, REMOVED }
const ENGAGEMENT_SECONDS := 1.1
const TRAVEL_SECONDS := 6.2

var condition := Condition.INTACT
var balance := 0.0
var effort := 0.0
var stress := 0.0
var elapsed := 0.0
var drift_phase := 0.0

func retains() -> bool:
	return condition not in [Condition.BROKEN, Condition.REMOVED]

func roll_condition(random: RandomNumberGenerator, seizure_chance: float) -> void:
	condition = Condition.SEIZED if random.randf() < seizure_chance else Condition.INTACT

func resistance() -> float:
	return smoothstep(0.0, 1.0, effort)

func safe_width() -> float:
	return lerpf(0.61, 0.26, resistance())

func turn(delta: float, correction: float) -> void:
	if condition != Condition.SEIZED:
		return
	var previous_time := elapsed
	elapsed += delta
	var difficulty := resistance()
	drift_phase += delta * lerpf(0.85, 3.2, difficulty)
	var drift := lerpf(0.18, 0.36, difficulty) + lerpf(0.10, 0.96, difficulty) * sin(drift_phase)
	balance = clampf(balance + delta * (drift + correction * 1.62), -1, 1)
	# Engagement time belongs to the bolt so releasing the wrench cannot renew it.
	var working_time := maxf(0, elapsed - ENGAGEMENT_SECONDS) - maxf(0, previous_time - ENGAGEMENT_SECONDS)
	if absf(balance) <= safe_width():
		effort = minf(1, effort + working_time / TRAVEL_SECONDS)
	else:
		var overshoot := inverse_lerp(safe_width(), 1, absf(balance))
		stress = minf(1, stress + working_time * lerpf(0.14, 0.42, overshoot))
	if stress >= 1:
		condition = Condition.BROKEN
	elif effort >= 1:
		condition = Condition.LOOSE
