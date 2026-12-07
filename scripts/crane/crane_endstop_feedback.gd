class_name CraneEndstopFeedback
extends CanvasLayer
## Render the momentary vibration around the sight line. Target rays, collision
## sweeps, physics cameras and the HUD retain their ordinary transforms.
const DURATION := 0.32
const MAX_ROLL := 0.024
var actor: OtisController
var crane: BridgeCrane
var _pulse := 0.0
var _elapsed := DURATION
var _screen := ColorRect.new()
var _shader := ShaderMaterial.new()

func configure(machine: BridgeCrane, operator: OtisController) -> void:
	crane = machine
	actor = operator
	layer = 0
	_shader.shader = preload("res://scripts/crane/endstop_vibration.gdshader")
	_screen.material = _shader
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)
	_screen.hide()
	set_process(false)
	crane.endstop_contact.connect(impact)

func impact(axis: StringName, signed_speed: float) -> void:
	var bridge_hit := axis == &"bridge"
	var rated := crane.bridge_speed if bridge_hit else crane.trolley_speed
	var fraction := smoothstep(0.45,1.0,absf(signed_speed)/rated)
	if fraction <= 0.0:
		return
	var side := signf(signed_speed)
	var contact := Vector3(crane.trolley.position,crane.rail_height,crane.bridge.position)
	if bridge_hit:
		var listener_side := 1.0 if crane.to_local(actor.global_position).x > 0.0 else -1.0
		contact.x = listener_side * (crane.geometry.trolley_max + 0.33)
		contact.z += 0.60*side
	else:
		contact.x += 0.16*side
	var world := crane.to_global(contact)
	FacilitySound.play(crane,&"endstop",fraction*(1.0 if bridge_hit else 0.72),world)
	var falloff := 1.0 - smoothstep(2.0,23.0,actor.camera.global_position.distance_to(world))
	var strength := fraction*falloff*(1.0 if bridge_hit else 0.73)
	if strength * actor.placement.mechanical_settings.values.controls.crane_shake_percent <= 0.01:
		return
	if absf(_pulse) * (1.0 - _elapsed/DURATION) > strength:
		return
	_pulse = strength*side
	_elapsed = 0.0
	_screen.show()
	set_process(true)

func _process(delta: float) -> void:
	_elapsed = minf(DURATION,_elapsed+delta)
	var percent: float = actor.placement.mechanical_settings.values.controls.crane_shake_percent
	if _elapsed >= DURATION or percent <= 0.0:
		_shader.set_shader_parameter(&"roll",0.0)
		_screen.hide()
		set_process(false)
		return
	var fade := pow(1.0-_elapsed/DURATION,2.0)
	_shader.set_shader_parameter(&"roll",MAX_ROLL*_pulse*percent*0.01*fade*sin(_elapsed*TAU*11.0))
