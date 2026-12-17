extends RefCounted
## Older engineering fixtures exercise manual commands, including cases
## whose physical setup must be exactly identical to B.7.
static func enter(view: OemOptics) -> void:
	if view.pilot.engineering: return
	var event := InputEventKey.new()
	event.physical_keycode = KEY_M
	event.pressed = true
	view.route(event)
	event.pressed = false
	view.route(event)
