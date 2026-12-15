class_name AndroidChassis
extends RefCounted
## Session-owned manufacturing values plus additive contributions from installed hardware.
enum Attribute { LIFT_KG, WALK_MPS, ACCELERATION_MPS2, MANIPULATION_NEWTONS, MASS_KG, STABILITY }
const STANDARD_REVISION := 2
const BUILD_REVISION := 3
# Otis carries 3.4 kg out of the box. The lightest new actuator still
# leaves 75.1 kg for a centered grip. Other chassis keep the standard spec.
const OTIS_LIFT_KG := 79.5
const OTIS_SPREAD_KG := 1.0
var build_revision := STANDARD_REVISION
const NOMINAL := [75.0, 4.0, 18.0, 1450.0, 80.0, 1.0]
const TOLERANCE := [0.05, 0.05, 0.08, 0.0, 0.05, 0.0]
var _base := PackedFloat64Array(NOMINAL)
var _contributions: Dictionary = {}

static func generate(seed_value: int, starting_otis := false) -> AndroidChassis:
	var chassis := AndroidChassis.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	if starting_otis:
		chassis.build_revision = BUILD_REVISION
	for index in NOMINAL.size():
		if starting_otis and index == Attribute.LIFT_KG:
			chassis._base[index] = OTIS_LIFT_KG + rng.randf_range(-OTIS_SPREAD_KG, OTIS_SPREAD_KG)
		else:
			chassis._base[index] = NOMINAL[index] * (1.0 + rng.randf_range(-TOLERANCE[index], TOLERANCE[index]))
	return chassis

func base(attribute: Attribute) -> float:
	return _base[attribute]

func effective(attribute: Attribute) -> float:
	var value := base(attribute)
	for contribution: Dictionary in _contributions.values():
		value += contribution.get(attribute, 0.0)
	return maxf(value, 0.0)

func set_contribution(component_id: StringName, adjustments: Dictionary) -> bool:
	if component_id.is_empty():
		return false
	for attribute: Variant in adjustments:
		var amount: Variant = adjustments[attribute]
		if typeof(attribute) != TYPE_INT or attribute < 0 or attribute >= NOMINAL.size():
			return false
		if typeof(amount) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(amount)):
			return false
	if adjustments.is_empty():
		_contributions.erase(component_id)
	else:
		_contributions[component_id] = adjustments.duplicate()
	return true

## Decode released manufacturing specifications without rerolling the chassis.
## Untagged released v1 builds used a 40 kg actuator with +/-10% tolerance.
static func decode_build(raw: Variant, revision: Variant) -> PackedFloat64Array:
	if typeof(revision) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(revision)) or float(revision) != floorf(float(revision)):
		return PackedFloat64Array()
	if int(revision) not in [1, STANDARD_REVISION, BUILD_REVISION] or not raw is Array or raw.size() != NOMINAL.size():
		return PackedFloat64Array()
	var converted := PackedFloat64Array()
	for i in raw.size():
		if typeof(raw[i]) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(raw[i]):
			return PackedFloat64Array()
		var nominal: float = NOMINAL[i]
		var tolerance: float = TOLERANCE[i]
		if int(revision) == 1:
			if i == Attribute.LIFT_KG:
				nominal = 40.0
				tolerance = 0.10
			elif i == Attribute.MANIPULATION_NEWTONS:
				nominal = 400.0
		elif int(revision) == BUILD_REVISION and i == Attribute.LIFT_KG:
			nominal = OTIS_LIFT_KG
			tolerance = OTIS_SPREAD_KG / OTIS_LIFT_KG
		if absf(raw[i] - nominal) > nominal * tolerance + 0.00001:
			return PackedFloat64Array()
		var value: float = raw[i]
		if int(revision) == 1 and i == Attribute.LIFT_KG:
			value = NOMINAL[i] * (1.0 + (value / nominal - 1.0) * TOLERANCE[i] / tolerance)
		elif int(revision) == 1 and i == Attribute.MANIPULATION_NEWTONS:
			value = NOMINAL[i]
		converted.append(value)
	return converted

## Close two-handed grips distribute torque. Holding long stock by its end
## costs lift margin in proportion to horizontal offset from its physical COM.
func available_lift(gear_kg: float, offset_m := 0.0) -> float:
	var leverage := 1.0 + 0.42 * maxf(0.0, offset_m - 0.35)
	return maxf(0.0, effective(Attribute.LIFT_KG) - gear_kg) / leverage

func floor_force(gear_kg: float) -> float:
	return effective(Attribute.MANIPULATION_NEWTONS) * clampf(available_lift(gear_kg) / maxf(effective(Attribute.LIFT_KG), 0.001), 0, 1)

func max_drag_mass(gear_kg: float) -> float:
	return floor_force(gear_kg) / (9.81 * 0.80)
