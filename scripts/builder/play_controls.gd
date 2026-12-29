extends CanvasLayer
## The last sibling owns Builder-only commands, including while a remote
## consumes the normal game input stream. Do not remap the Hall actions.
signal return_requested
var world: Node3D
var status := Label.new()
var tip := Label.new()
var selected: Node3D
var _consuming := false

func _ready() -> void:
	world = get_parent()
	layer = 56
	process_mode = Node.PROCESS_MODE_ALWAYS
	status.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	status.offset_left = -364
	status.offset_right = -16
	status.offset_top = 13
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.text = "TEST     /     F6   Return to Edit      F7   Save Test"
	tip.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	tip.offset_top = 74
	tip.offset_left = -220
	tip.offset_right = 220
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for label in [status,tip]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size",14)
		label.add_theme_color_override("font_color",Color("#d4ffef"))
		label.add_theme_color_override("font_outline_color",Color("#071b20"))
		label.add_theme_constant_override("outline_size",5)
		add_child(label)

func _nearest() -> Node3D:
	if not world.world_ready: return null
	var ui = world.get_node("InteractionUI")
	var actor: OtisController = world.get_node("Otis")
	if not actor.controls_enabled or actor.placement.is_active() or ui.inventory.active or ui.menu_open or ui.active_station() or ui.probe_remote.active() or world.optics.active(): return null
	var best: Node3D
	var distance := 2.20
	for door:Node3D in world.builder_doors.values():
		var rel := door.to_local(actor.global_position)
		if absf(rel.y)>.55 or absf(rel.x)>door.width*.5+.55: continue
		var delta := Vector2(maxf(0,absf(rel.x)-door.width*.5),rel.z).length()
		if delta>=distance: continue
		var aim := door.to_global(Vector3(clampf(rel.x,-door.width*.46,door.width*.46),minf(1.5,door.height*.6),0))
		var cam: Camera3D = actor.camera
		if absf(rel.z)>.15 and cam.global_position.direction_to(aim).dot(-cam.global_basis.z)<.4: continue
		var ray := PhysicsRayQueryParameters3D.create(cam.global_position,aim,actor.collision_mask,[actor.get_rid()])
		var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and not door.is_ancestor_of(hit.collider): continue
		best = door
		distance = delta
	return best

func _physics_process(_delta: float) -> void:
	selected = _nearest()
	tip.text = ""
	if not selected: return
	if selected.moving: tip.text = "DOOR    /    In motion"
	elif selected.opened: tip.text = "E    /    Close door" if not selected.obstructed() else "DOOR    /    Clear the threshold"
	else: tip.text = "E    /    Open door"

func _input(event: InputEvent) -> void:
	if not world.world_ready: return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key==KEY_F6:
			get_viewport().set_input_as_handled()
			return_requested.emit()
			return
		if key==KEY_F7:
			get_viewport().set_input_as_handled()
			world.get_node("InteractionUI").show_feedback(world.save_world())
			return
	if event.is_action_released("interact") and _consuming:
		_consuming = false
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and is_instance_valid(selected):
		_consuming = true
		get_viewport().set_input_as_handled()
		if not selected.toggle() and selected.blocked:
			world.get_node("InteractionUI").show_feedback("Door blocked · clear the entire threshold")
