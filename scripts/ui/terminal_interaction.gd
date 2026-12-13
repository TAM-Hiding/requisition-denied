class_name TerminalInteraction
extends Node
## Transfers camera and input ownership without pausing the Facility.
signal active_changed(active: bool)
var active := false
var screen_ui: TerminalDisplay
var ram_panel: RamControlPanel
var scrap_panel: ScrapPanel
var camera: Camera3D
var _otis: OtisController
var _target: InteractableObject
var _surface: MeshInstance3D
var _view_anchor: Marker3D
var _display: SubViewport
var _screen_size: Vector2
var _transition: Tween
var _service := InteractionService.new()
var _pointer_inside := false
var _last_pointer := Vector2.ZERO
var _pressed_buttons: Dictionary = {}
var _snapshot_picker: FileDialog

func configure(otis: OtisController, target: InteractableObject, session: AdministrativeSession,
		surface: MeshInstance3D, view_anchor: Marker3D, display: SubViewport) -> void:
	configure_camera(otis, target, surface, view_anchor, display)
	screen_ui = TerminalDisplay.new()
	_display.add_child(screen_ui)
	screen_ui.configure(session, _otis, target.definition.object_id)
	_snapshot_picker = FileDialog.new()
	_snapshot_picker.title = "Import Mechanical Settings"
	_snapshot_picker.access = FileDialog.ACCESS_FILESYSTEM
	_snapshot_picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_snapshot_picker.add_filter("*.json", "Mechanical settings")
	_snapshot_picker.hide()
	add_child(_snapshot_picker)
	_snapshot_picker.file_selected.connect(screen_ui.settings_panel.import_snapshot)
	screen_ui.settings_panel.browse_requested.connect(open_snapshot_picker)

func configure_ram(otis: OtisController, target: InteractableObject, ram: StructuralTestRam,
		surface: MeshInstance3D, view_anchor: Marker3D, display: SubViewport) -> void:
	configure_camera(otis, target, surface, view_anchor, display)
	ram_panel = RamControlPanel.new()
	ram_panel.ram = ram
	_display.add_child(ram_panel)

func configure_scrap(otis: OtisController, target: InteractableObject, supply: ScrapSupply,
		surface: MeshInstance3D, view_anchor: Marker3D, display: SubViewport) -> void:
	configure_camera(otis, target, surface, view_anchor, display)
	scrap_panel = ScrapPanel.new()
	scrap_panel.supply = supply
	scrap_panel.pilot_requested.connect(func(probe: ObservationProbe) -> void:
		if active:
			leave()
			var ui := _otis.get_parent().get_node("InteractionUI")
			ui.probe_remote.start(probe))

	_display.add_child(scrap_panel)

func configure_camera(otis: OtisController, target: InteractableObject,
		surface: MeshInstance3D, view_anchor: Marker3D, display: SubViewport) -> void:
	_otis = otis
	_target = target
	_surface = surface
	_view_anchor = view_anchor
	_display = display
	_screen_size = (surface.mesh as QuadMesh).size
	camera = Camera3D.new()
	camera.name = "TerminalCamera"
	camera.fov = 44.0
	camera.near = 0.05
	add_child(camera)

func open_snapshot_picker() -> void:
	if active:
		_snapshot_picker.current_dir = ProjectSettings.globalize_path("user://")
		_snapshot_picker.popup_centered_clamped(Vector2i(720, 490))

func snapshot_picker_visible() -> bool:
	return _snapshot_picker != null and _snapshot_picker.visible

func is_target(object: InteractableObject) -> bool:
	return is_instance_valid(object) and object == _target

func enter() -> bool:
	if (active or not _otis.controls_enabled or _otis.placement.is_active()):
		return false
	if (not _service.permitted(_otis, _otis.camera, _target, _otis.interaction_distance)
			or not _target.query_actions().has(&"use_terminal")):
		return false
	active = true
	_otis.placement.set_input_suspended(true)
	_otis.controls_enabled = false
	var previous_camera := get_viewport().get_camera_3d()
	camera.global_transform = previous_camera.global_transform
	camera.fov = previous_camera.fov
	camera.make_current()
	if screen_ui != null:
		screen_ui.set_active(true)
	elif ram_panel != null:
		ram_panel.buttons["STOP"].grab_focus()
	else:
		scrap_panel.stock.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_transition = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_transition.tween_property(camera, "global_transform", _view_anchor.global_transform, 0.28)
	_transition.tween_property(camera, "fov", 44.0, 0.28)
	active_changed.emit(true)
	return true

func leave() -> void:
	if not active:
		return
	active = false
	if snapshot_picker_visible():
		_snapshot_picker.hide()
	if _transition != null:
		_transition.kill()
	if _pointer_inside:
		_display.notify_mouse_exited()
	_pointer_inside = false
	_pressed_buttons.clear()
	if screen_ui != null:
		screen_ui.set_active(false)
		screen_ui.settings_panel.cleanup_pending = false
	_otis.placement.set_input_suspended(false)
	_otis.view_camera.restore_view()
	_otis.controls_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	active_changed.emit(false)

func route(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		leave()
	elif ram_panel != null and ram_panel.ram.handle_shortcut(event):
		ram_panel.refresh()
	elif event is InputEventKey:
		_display.push_input(event, true)
	elif event is InputEventMouse:
		_route_pointer(event)

func _route_pointer(event: InputEventMouse) -> void:
	var position := _display_position(event.position)
	var inside := Rect2(Vector2.ZERO, Vector2(_display.size)).has_point(position)
	if inside != _pointer_inside:
		if inside:
			_display.notify_mouse_entered()
		else:
			_display.notify_mouse_exited()
		_last_pointer = position
	_pointer_inside = inside
	var forwarded := event.duplicate() as InputEventMouse
	if event is InputEventMouseButton:
		if event.pressed and inside:
			if event.button_index <= MOUSE_BUTTON_MIDDLE:
				_pressed_buttons[event.button_index] = true
		elif not event.pressed and _pressed_buttons.has(event.button_index):
			_pressed_buttons.erase(event.button_index)
		elif not inside:
			return
	elif not inside and _pressed_buttons.is_empty():
		return
	forwarded.position = position
	forwarded.global_position = position
	if forwarded is InputEventMouseMotion:
		forwarded.relative = position - _last_pointer
	_last_pointer = position
	_display.push_input(forwarded, true)

func _display_position(pointer: Vector2) -> Vector2:
	var from := _surface.to_local(camera.project_ray_origin(pointer))
	var direction := _surface.global_basis.inverse() * camera.project_ray_normal(pointer)
	if absf(direction.z) < 0.0001:
		return Vector2(-1, -1)
	var hit := from - direction * from.z / direction.z
	return (Vector2(hit.x, -hit.y) / _screen_size + Vector2(0.5, 0.5)) * Vector2(_display.size)
