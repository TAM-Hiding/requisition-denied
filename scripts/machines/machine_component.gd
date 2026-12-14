class_name MachineComponent
extends InteractableObject
## Roles belong to the physical article. Existing stock serials, not part
## recipes or the current solver body, identify individual components.
var module_kind: StringName
var stage := 1
var capacity_wh := 0.0
var charge_wh := 0.0
var power_w := 0.0
var forward_quarters := 0
# Live controller request, recomputed from contacts before each bank debit.
var balance_duty := 0.0
var settling_s := 0.0

func _ready() -> void:
	super()
	add_to_group(&"machine_components")

func functional() -> bool:
	return not is_queued_for_deletion() and definition.condition.to_lower() != "broken"
