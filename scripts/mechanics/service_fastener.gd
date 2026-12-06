class_name ServiceFastener
extends RefCounted

enum Condition { INTACT, SEIZED, LOOSE, BROKEN, REMOVED }
var condition := Condition.INTACT
var balance := 0.0
var effort := 0.0
var stress := 0.0
var elapsed := 0.0

func retains() -> bool:
	return condition not in [Condition.BROKEN, Condition.REMOVED]

func roll_condition(random: RandomNumberGenerator, seizure_chance: float) -> void:
	condition = Condition.SEIZED if random.randf() < seizure_chance else Condition.INTACT

func turn(delta: float, correction: float) -> void:
	if condition != Condition.SEIZED:
		return
	elapsed += delta
	balance = clampf(balance + delta * (0.57 + sin(elapsed * 3.1) * 0.46 + correction * 1.55), -1, 1)
	if absf(balance) <= 0.38:
		effort += delta / 2.4
	else:
		stress += delta * absf(balance) * 0.8
	if stress >= 1:
		condition = Condition.BROKEN
	elif effort >= 1:
		condition = Condition.LOOSE
