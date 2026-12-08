extends SceneTree
## Run twice (normal, then --restore) to verify actual process boundaries.
var facility: Node3D
var ui: Node
var actor: OtisController
var session: ProbeRemote
var probe: ObservationProbe
var tool: FasteningTool
var tool_cues: Array[StringName] = []
var checks := 0
var failures := 0
var slot := "user://rd025a-control-lifecycle.json"

func _initialize() -> void:
	run.call_deferred()

func check(passed: bool, message: String) -> bool:
	checks += 1
	if not passed:
		failures += 1
		push_error(message)
	return passed

func frames(count: int) -> void:
	for frame in count:
		await physics_frame

func key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	key(code)
	key(code,false)

func button(code: MouseButton, pressed := true) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = code
	event.pressed = pressed
	event.position = root.get_visible_rect().get_center()
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func pitch_half_turn() -> float:
	var previous := session.optical_basis().get_rotation_quaternion()
	var peak_step := 0.0
	for step in 24:
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(0,-PI/(24.0*actor.mouse_sensitivity))
		motion.screen_relative = motion.relative
		Input.parse_input_event(motion)
		Input.flush_buffered_events()
		await frames(1)
		var current := session.optical_basis().get_rotation_quaternion()
		peak_step = maxf(peak_step,previous.angle_to(current))
		previous = current
	return peak_step

func run() -> void:
	RenderingServer.render_loop_enabled = false
	var custom_path := OS.get_environment("RD025A_INPUT_SLOT")
	if not custom_path.is_empty(): slot = custom_path
	var restore := "--restore" in OS.get_cmdline_user_args()
	facility = preload("res://scenes/facility.tscn").instantiate()
	if restore:
		var stored := WorldPersistence.load_candidate(slot)
		if not check(stored.ok,"Cold reader validates flying equipment checkpoint"):
			quit(1)
			return
		facility.pending_world = stored.data
	root.add_child(facility)
	current_scene = facility
	if restore:
		var issue: String = await facility.world_restored
		if not check(issue.is_empty(),"Cold Facility restored: "+issue):
			quit(1)
			return
	while not facility.world_ready: await physics_frame
	await frames(6)
	actor = facility.get_node("Otis")
	ui = facility.get_node("InteractionUI")
	session = ui.probe_remote
	ui.application_focused = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if restore:
		await cold_reader()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	else:
		await controls()
	facility.queue_free()
	await frames(3)
	print("RD-025A input lifecycle %s: %d checks, %d failures" % ["Continue" if restore else "save",checks,failures])
	quit(int(failures>0))

func stage_near_floor() -> void:
	# Isolate the floor operation from the preceding boosted flight.
	probe.global_position = facility.get_node("EngineeringTestHall").to_global(Vector3(2,.15,12))
	probe.linear_velocity=Vector3.ZERO
	probe.angular_velocity=Vector3.ZERO
	facility.fastening.sync_body_transform(probe)
	PhysicsServer3D.body_set_state(probe.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,Vector3.ZERO)
	PhysicsServer3D.body_set_state(probe.get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,Vector3.ZERO)
	await frames(3)

func controls() -> void:
	probe = facility.scrap_supply.dispense_probe()
	if not check(is_instance_valid(probe),"Requisition a physical probe"): return
	var hall := facility.get_node("EngineeringTestHall") as Node3D
	probe.global_position = hall.to_global(Vector3(2,4.5,12))
	facility.fastening.sync_body_transform(probe)
	var equipped := actor.equipment.workshop.choose(2)
	tool = actor.equipped_tool()
	if not check(is_instance_valid(tool),"Draw the actual Uni-Bolt: "+equipped): return
	var mixer := FacilitySound.for_source(tool)
	mixer.cue_started.connect(func(cue: StringName, source: Node3D, _voice: AudioStreamPlayer3D):
		if source==tool: tool_cues.append(cue))
	var rounds := tool.rounds.size()
	var grade := tool.grade_index
	actor.view_camera.third_person = true
	actor.view_camera.restore_view()
	actor.set_tool_aiming(true)
	# Simulate control already depressed as the operator links from the rack.
	key(KEY_W)
	if not check(session.start(probe),"Enter piloting with a tool equipped"): return
	await frames(12)
	check(probe.command.is_zero_approx() and not actor.tool_aiming,"Entering clears prior movement and tool aim")
	check(not actor.controls_enabled and session.camera.is_current() and actor.probe_piloting,"Camera and actions have one remote owner")
	tap(KEY_ESCAPE)
	check(actor.view_camera.is_current() and not Input.is_action_pressed("move_forward"),"Remote exit consumes locomotion held across entry")
	key(KEY_W,false)
	if not check(session.start(probe),"Immediate relink is available"): return
	var otis_position := actor.global_position
	var altitude := probe.global_position.y
	button(MOUSE_BUTTON_RIGHT)
	await frames(14)
	check(probe.linear_velocity.y>1 and probe.global_position.y>altitude+.15 and not actor.tool_aiming,"RMB ascends while the equipped tool stays lowered")
	button(MOUSE_BUTTON_RIGHT,false)
	button(MOUSE_BUTTON_LEFT)
	await frames(32)
	check(probe.linear_velocity.y< -1 and tool.rounds.size()==rounds and tool_cues.is_empty(),"LMB descends with the same magazine")
	button(MOUSE_BUTTON_LEFT,false)
	await frames(25)
	var neutral := probe.global_position.y
	tap(KEY_SPACE)
	await frames(10)
	check(absf(probe.global_position.y-neutral)<.06,"Space in free flight has no ascender or jump support")
	var original_view := session.optical_basis()
	var largest_step := await pitch_half_turn()
	print("OP/01 half-turn up %.5f, greatest step %.3f deg" % [session.optical_basis().y.y,rad_to_deg(largest_step)])
	check(session.optical_basis().y.dot(Vector3.UP)<-.995 and largest_step<deg_to_rad(8),"Twenty-four mouse increments cross vertical and reach inverted without a camera discontinuity")
	key(KEY_W)
	await frames(3)
	check(probe.command.dot(-session.optical_basis().z)>.995,"Inverted W follows optics")
	key(KEY_W,false)
	button(MOUSE_BUTTON_RIGHT)
	await frames(3)
	check(probe.command.dot(Vector3.UP)>.995,"Inverted RMB remains gravity-relative")
	button(MOUSE_BUTTON_RIGHT,false)
	await pitch_half_turn()
	check(original_view.get_rotation_quaternion().angle_to(session.optical_basis().get_rotation_quaternion())<.003,"Two pitch half-turns complete the loop")
	key(KEY_SHIFT)
	key(KEY_CTRL)
	await frames(2)
	check(probe.precision and not probe.boosted,"Precision overrides boost while both are held")
	key(KEY_CTRL,false)
	key(KEY_SHIFT,false)
	var settings: MechanicalInteractionSettings = actor.placement.mechanical_settings
	var original := settings.values.duplicate(true)
	var legacy := original.duplicate(true)
	legacy.controls.erase("probe_roll_sensitivity")
	check(settings.apply(legacy).is_empty() and settings.values.controls.probe_roll_sensitivity==1.0,"Existing v1 settings acquire default roll sensitivity")
	var tuned := settings.values.duplicate(true)
	tuned.controls.probe_roll_sensitivity=1.5
	check(settings.apply(tuned).is_empty() and settings.save_file(slot+".settings").is_empty(),"Write tuned sensitivity to an isolated settings file")
	tuned.controls.probe_roll_sensitivity=6
	check(not settings.apply(tuned).is_empty() and settings.values.controls.probe_roll_sensitivity==1.5,"Invalid import preserves the previous valid setting")
	var optical := session.camera.global_basis
	button(MOUSE_BUTTON_WHEEL_RIGHT)
	button(MOUSE_BUTTON_WHEEL_RIGHT,false)
	await frames(18)
	var roll := optical.get_rotation_quaternion().angle_to(session.camera.global_basis.get_rotation_quaternion())
	check(absf(rad_to_deg(roll)-21)<.25 and tool.grade_index==grade,"Horizontal wheel banks the optical camera without changing tool grade")
	key(KEY_Q)
	await frames(32)
	key(KEY_Q,false)
	check(session.camera.global_basis.y.distance_to(optical.y)>.03,"Keyboard bank input changes orientation")
	key(KEY_R)
	await frames(6)
	key(KEY_R,false)
	check(not tool.removing and tool_cues.is_empty(),"Bank-right R stays out of Uni-Bolt removal mode")
	tap(KEY_C)
	await frames(2)
	check(session.exterior and actor.view_camera.third_person,"C changes only the probe camera")
	tap(KEY_V)
	await frames(3)
	check(not session.fpv and tool.grade_index==grade and not tool.removing,"V selects Inspection while tool grade and removal mode are preserved")
	check(actor.global_position.distance_to(otis_position)<.1,"Pilot movement leaves supported Otis in place")
	# No floor or wall near this hover. A failed N must keep its input owner.
	tap(KEY_N)
	await frames(3)
	check(session.active() and probe.mode=="flight","Nest failure leaves free flight under remote control")
	key(KEY_W)
	key(KEY_SHIFT)
	button(MOUSE_BUTTON_RIGHT)
	await frames(16)
	check(probe.boosted and not probe.precision,"Shift selects boost while mixed-axis controls are held")
	var issued := WorldPersistence.save(facility,slot)
	check(issued.ok and session.active(),"Saving a boosted climb keeps the live session running")
	tap(KEY_ESCAPE)
	await frames(2)
	check(not session.active() and actor.controls_enabled and actor.view_camera.is_current(),"Esc restores prior Otis camera and controls")
	check(probe.command.is_zero_approx() and session.keys.is_empty() and session.buttons.is_empty(),"Esc clears mouse, key and propulsion demands")
	check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("locomotion_sprint") and not Input.is_action_pressed("tool_secondary_aim"),"Shared actions do not leak into Otis")
	var repeat := InputEventKey.new()
	repeat.keycode=KEY_W
	repeat.physical_keycode=KEY_W
	repeat.pressed=true
	repeat.echo=true
	Input.parse_input_event(repeat)
	Input.flush_buffered_events()
	check(not Input.is_action_pressed("move_forward"),"A held-key repeat after Esc does not move Otis")
	key(KEY_W,false)
	key(KEY_SHIFT,false)
	button(MOUSE_BUTTON_RIGHT,false)
	if DisplayServer.get_name()!="headless":
		button(MOUSE_BUTTON_RIGHT)
		await frames(2)
		check(actor.tool_aiming,"Fresh RMB again operates the Uni-Bolt")
		button(MOUSE_BUTTON_RIGHT,false)
		check(not actor.tool_aiming,"Otis can release aim normally")
		button(MOUSE_BUTTON_LEFT)
		button(MOUSE_BUTTON_LEFT,false)
		check(not tool_cues.is_empty(),"Fresh LMB returns to the equipped tool input path")
	if not check(session.start(probe),"Relink after saving"): return
	check(not session.fpv and not session.exterior and is_zero_approx(session.roll_target),"Same Facility keeps the optical preference and resets session view")
	button(MOUSE_BUTTON_LEFT)
	key(KEY_SHIFT)
	ui._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not session.active() and probe.command.is_zero_approx() and actor.view_camera.is_current(),"Focus loss releases control while altitude and boost are held")
	button(MOUSE_BUTTON_LEFT,false)
	key(KEY_SHIFT,false)
	ui._notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	if not check(session.start(probe),"Relink after returning focus"): return
	await stage_near_floor()
	tap(KEY_E)
	await frames(70)
	if check(probe.mode=="surface" and session.active(),"E latches the floor and keeps the pilot"):
		var foot_height := probe.global_position.y
		tap(KEY_SPACE)
		await frames(3)
		check(probe.mode=="flight" and probe.global_position.y>foot_height+.015 and session.active(),"Space jumps off the floor and retains the pilot")
	await stage_near_floor()
	tap(KEY_N)
	await frames(90)
	check(probe.mode=="nested" and not session.active() and actor.controls_enabled,"Successful N returns Otis only after nested contact")
	if not check(session.start(probe),"Reconnect to the nested unit"): return
	settings.apply(original)
	probe.queue_free()
	await frames(3)
	check(not session.active() and actor.controls_enabled and actor.view_camera.is_current(),"Deleting the linked body releases its transient input and camera")

func cold_reader() -> void:
	var settings := MechanicalInteractionSettings.new()
	check(settings.load_file(slot+".settings").is_empty() and settings.values.controls.probe_roll_sensitivity==1.5,"A cold process reads the saved roll sensitivity separately from the pilot session")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot+".settings"))
	var group := get_nodes_in_group(&"observation_probes")
	if not check(group.size()==1,"Continue retains a single probe identity"): return
	probe = group.front() as ObservationProbe
	check(probe.mode=="flight" and probe.command.is_zero_approx(),"Flying body returns with no continuing thrust command")
	check(not session.active() and not actor.probe_piloting and actor.controls_enabled and session.camera==null,"No saved input/camera session attaches itself on Continue")
	check(session.fpv and session.keys.is_empty() and session.buttons.is_empty(),"New Facility starts with FPV and no remembered held controls")
	check(is_instance_valid(actor.equipped_tool()) and not actor.tool_aiming,"Equipped Uni-Bolt belongs to Otis after Continue")
	if not check(session.start(probe),"Restored serial can be relinked"): return
	check(not session.exterior and is_zero_approx(session.roll_target),"Restored probe opens with neutral controls and the optical camera")
	button(MOUSE_BUTTON_RIGHT)
	await frames(8)
	check(probe.command.y>.8 and not actor.tool_aiming,"First post-Continue RMB reaches the probe")
	button(MOUSE_BUTTON_RIGHT,false)
	tap(KEY_ESCAPE)
