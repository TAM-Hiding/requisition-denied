extends Control
## The editor retains its private preview viewport and undo stack. There
## is at most one Facility in the active physics world, including on failure.
const Editor = preload("res://scripts/builder/editor.gd")
const Runtime = preload("res://scripts/builder/runtime.gd")
const Files = preload("res://scripts/builder/files.gd")
const Controls = preload("res://scripts/builder/play_controls.gd")
var editor: Control
var world: Node3D
var busy := false
var last_error := ""
var return_usec := 0

func _ready() -> void:
	name = "FacilityBuilder"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	editor = Editor.new()
	editor.name = "Editor"
	editor.play_requested.connect(play)
	editor.leave_requested.connect(_back)
	add_child(editor)

func _back() -> void:
	if not busy and not world:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func play(id: String, resume: bool) -> void:
	if busy or world: return
	var state := {}
	if resume:
		var saved := Files.test(editor.doc,id=="@recover")
		if saved.has("error"):
			last_error = saved.error
			editor.resume_edit()
			editor.notice(last_error)
			return
		state = saved.state
	busy = true
	last_error = ""
	editor.notice("Checking the selected start…",false)
	editor.process_mode = Node.PROCESS_MODE_DISABLED
	_start.call_deferred(id,state)

func _start(id: String, state: Dictionary) -> void:
	world = Runtime.create(editor.doc,id,state,editor.test_point)
	get_tree().root.add_child(world)
	get_tree().current_scene = world
	var issue: String = await world.world_restored
	if not issue.is_empty():
		await _retire(issue)
		return
	editor.hide()
	var controls := Controls.new()
	controls.name = "PlayControls"
	controls.return_requested.connect(return_to_edit)
	world.add_child(controls)
	busy = false

func return_to_edit() -> void:
	if busy or not is_instance_valid(world): return
	busy = true
	_retire.call_deferred("")

func _retire(issue: String) -> void:
	var start := Time.get_ticks_usec()
	var ui = world.get_node("InteractionUI")
	if world.world_ready:
		if ui.active_station(): ui.active_station().leave()
		ui.probe_remote.finish()
		if world.optics.active(): world.optics.finish()
		ui.cancel_hold()
		ui.suspend_tool_input()
		if ui.otis.placement.is_active(): ui.otis.placement.cancel()
		ui.otis.locomotion.cancel_input()
	world.world_ready = false
	# This session still owns all gameplay input. Release it before handing
	# the keyboard back to the editor or installing a replacement scene.
	for action in InputMap.get_actions():
		if Input.is_action_pressed(action) and not String(action).begins_with("ui_"):
			Input.action_release(action)
	get_tree().current_scene = self
	world.queue_free()
	await world.tree_exited
	world = null
	await get_tree().process_frame
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	editor.show()
	editor.process_mode = Node.PROCESS_MODE_INHERIT
	editor.resume_edit()
	last_error = issue
	busy = false
	return_usec = Time.get_ticks_usec()-start
	if issue!="": editor.notice("Play cancelled · "+issue)
	else: editor.notice("Edit mode · simulation discarded · F8 resumes a saved test",false)

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_instance_valid(world):
		return_to_edit()
