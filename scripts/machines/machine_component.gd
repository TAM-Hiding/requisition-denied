class_name MachineComponent
extends InteractableObject
## Roles belong to the physical article. Existing stock serials, not part
## recipes or the current solver body, identify individual components.
signal charge_changed(remaining_wh: float, rating_wh: float)

const CLASSES := ["I · General service", "II · Industrial service", "III · Heavy handling",
	"IV · Shipyard machinery (reserved)", "V · Experimental (reserved)"]
var module_kind: StringName
var stage := 1
var capacity_wh := 0.0
var charge_wh := 0.0:
	set(value):
		if charge_wh != value:
			charge_wh = value
			charge_changed.emit(charge_wh, capacity_wh)
var power_w := 0.0
# Straight-rated legacy packs use power_w throughout. A flat pack also
# owns its used full-peak-equivalent seconds, even between receivers.
var peak_w := 0.0
var peak_s := 0.0
var peak_used_s := 0.0
var _service_class := 0
var forward_quarters := 0
# Live controller request, recomputed from contacts before each bank debit.
var balance_duty := 0.0
var settling_s := 0.0

func _ready() -> void:
	super()
	add_to_group(&"machine_components")

func configure_power(entry: Dictionary) -> void:
	peak_w = entry.get("peak_w", 0.0)
	peak_s = entry.get("peak_s", 0.0)
	_service_class = entry.get("service_class", 0)

## Descriptive family only. A Class I arm can share a Stage II flange.
## All attachment, power and structural checks remain independent.
func service_class() -> int:
	if _service_class > 0:
		return _service_class
	var recipe := String(get_meta(&"stock_recipe", ""))
	if recipe.begins_with("oem_arm_wayfarer_") or recipe.begins_with("oem_leg_lw1_") or recipe.begins_with("oem_leg_lw2_"):
		return 1
	if recipe == "oem_leg_radial" or recipe == "oem_deck":
		return 2
	return stage

func functional() -> bool:
	return not is_queued_for_deletion() and definition.condition.to_lower() != "broken"
