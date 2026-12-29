extends CanvasLayer
## The last sibling owns Builder-only commands, including while a remote
## consumes the normal game input stream. Do not remap the Hall actions.
signal return_requested
signal retry_requested
var console: CanvasLayer
var previous_mouse: Input.MouseMode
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
	if world.wake:
		status.text="F5   Retry     F6   Edit     F7   Save     F10   Pause / Voices"
		status.offset_left=-425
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
	if not world.world_ready or get_tree().paused: return null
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
	if not world.world_ready or get_tree().paused or is_instance_valid(console): return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if world.wake and key in [KEY_F5,KEY_F10]:
			get_viewport().set_input_as_handled()
			if key==KEY_F5: retry_requested.emit()
			else: pause_opening()
			return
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


func pause_opening() -> void:
	if is_instance_valid(console) or not world.world_ready: return
	previous_mouse=Input.mouse_mode
	get_tree().paused=true
	console=preload("res://scripts/awakening/console.gd").new()
	add_child(console)
	console.setup(true,true)
	console.selected.connect(_resume,CONNECT_ONE_SHOT)

func _resume(command:String) -> void:
	console.queue_free()
	console=null
	world.wake.display.voices.reload()
	world.wake.motion.reduced_motion=world.wake.display.voices.options.reduced
	if world.wake.display.voices.options.get(world.wake.display.voices.current)==2:
		world.wake.display.voices.speaker.stop()
	get_tree().paused=false
	Input.mouse_mode=previous_mouse
	if command=="builder": return_requested.emit()
	elif command=="retry": retry_requested.emit()

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready() and world.wake:
		pause_opening()
		if world.get_node("Otis").controls_enabled:
			previous_mouse=Input.MOUSE_MODE_CAPTURED
	if what==NOTIFICATION_APPLICATION_FOCUS_IN and is_instance_valid(console):
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
