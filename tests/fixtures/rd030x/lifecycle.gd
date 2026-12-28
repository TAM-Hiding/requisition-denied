extends SceneTree
## Repeated production menu and world lifetimes within one process. See
## docs/rd030x/lifecycle.md. Only writes a new, randomly named test checkpoint.
const MENU := preload("res://scenes/main_menu.tscn")
const JIG := preload("res://scripts/scrap/handling_jig.gd")

var checks := 0
var failures := 0
var cycle := 0
var path := "user://rd030x-" + Crypto.new().generate_random_bytes(12).hex_encode() + ".json"
var initial_nodes := 0
var initial_orphans := 0
var interrupted_actions := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error("Cycle %d · %s" % [cycle, label])
	return ok

func sample(phase: String, start_usec: int, extra := {}) -> void:
	var row := {
		"cycle": cycle, "phase": phase, "ms": (Time.get_ticks_usec() - start_usec) / 1000.0,
		"tick": Engine.get_physics_frames(), "tree": get_node_count(), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"static_bytes": OS.get_static_memory_usage(), "tweens": get_processed_tweens().size(),
		"audio_buses": AudioServer.bus_count, "active_3d": int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)),
		"mounts": get_nodes_in_group(&"mechanical_mounts").size(),
		"components": get_nodes_in_group(&"machine_components").size(),
	}
	row.merge(extra)
	print("LIFETIME ", JSON.stringify(row))

func mount() -> Control:
	var menu := MENU.instantiate()
	menu.save_path = path
	menu.legacy_path = path + ".none"
	root.add_child(menu)
	current_scene = menu
	return menu

func launch(menu: Control, title: String, expected_room: String) -> Node:
	var before := Time.get_ticks_usec()
	for button in menu.find_children("*", "Button", true, false):
		if button.text != title or button.disabled:
			continue
		button.pressed.emit()
		button.pressed.emit() # A repeated press must not queue a second world.
		break
	for i in 30:
		await process_frame
		if current_scene != menu and is_instance_valid(current_scene) and current_scene.world_ready:
			break
	if not check(is_instance_valid(current_scene) and current_scene != menu and current_scene.world_ready,
			"Launch " + title + (" · " + menu.status.text if is_instance_valid(menu) else "")):
		return null
	var world := current_scene
	sample(title, before)
	for i in 12:
		await physics_frame
	var actor: OtisController = world.get_node("Otis")
	var room: FacilityRoom = world.location_at(actor.global_position)
	check(room and room.room_id == expected_room and world.rooms.size() == 2, title + " room and registry")
	check(root.get_child_count() == 1 and not is_instance_valid(menu), title + " unique scene")
	check(world.terminal_session.active_changed.get_connections().size() == 1
			and world.world_restored.get_connections().is_empty(), title + " terminal and restore subscriptions")
	check(actor.controls_enabled and actor.camera.current and not world.optics.active(),
		title + " starts in local control")
	return world

func unload(world: Node, title: String) -> void:
	var before := Time.get_ticks_usec()
	var owners := {
		"world": weakref(world), "pilot": weakref(world.optics.pilot), "network": weakref(world.machines),
		"terminal": weakref(world.terminal_session), "actor": weakref(world.get_node("Otis")),
		"inventory": weakref(world.get_node("InteractionUI").inventory), "writer": weakref(world.recovery),
		"settings": weakref(world.get_node("Otis").placement.mechanical_settings)
	}
	var clips: Array[WeakRef] = []
	for stream in world.get_node("FacilityAudio")._samples.values():
		clips.append(weakref(stream))
	sample(title + "/live", before, {"sampled_clips": clips.size()})
	before = Time.get_ticks_usec()
	world.queue_free()
	for tick in 6:
		await process_frame
		if tick in [0,5]:
			var alive := clips.filter(func(ref): return ref.get_ref() != null).size()
			sample(title + "/free%d" % (tick + 1), before, {
				"live_clips": alive, "forward_held": Input.is_action_pressed("move_forward")
			})
	# A headless fixed-FPS process can outrun the real-time audio thread.
	# Observe release of this Facility's WAV assets with a bounded deadline.
	while clips.any(func(ref): return ref.get_ref() != null) and Time.get_ticks_usec() - before < 1500000:
		OS.delay_msec(2)
		await process_frame
	var retained := clips.filter(func(ref): return ref.get_ref() != null).size()
	sample(title + "/release", before, {"live_clips": retained})
	check(retained == 0, title + " released WAV clips")
	for name in owners:
		check(owners[name].get_ref() == null, title + " released " + name)
	check(current_scene == null and get_node_count() == initial_nodes and get_processed_tweens().is_empty(),
		title + " scene and tweens removed")
	check(get_nodes_in_group(&"machine_components").is_empty() and get_nodes_in_group(&"mechanical_mounts").is_empty(),
		title + " no stale registrations")
	check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) == initial_orphans,
		title + " no new orphan nodes")

func exercise_ui(world: Node) -> void:
	var actor: OtisController = world.get_node("Otis")
	var ui := world.get_node("InteractionUI")
	var terminal: TerminalInteraction = world.terminal_session
	var station: TerminalWorkstation = world.get_node("Terminal")
	actor.global_position = Vector3(0, 0.01, -4.1)
	actor.camera.look_at(station.global_position)
	for tick in 4:
		await physics_frame
	var before := Time.get_ticks_usec()
	for i in 3:
		check(ui.inventory.show_inventory(ui.hud) and not actor.controls_enabled, "Inventory acquires controls")
		await process_frame
		ui.inventory.hide_inventory()
		check(not ui.inventory.active and actor.controls_enabled and ui.hud.visible, "Inventory releases controls")
		if not check(terminal.enter(), "Reach administrative CRT"):
			return
		check(not terminal.enter() and not actor.controls_enabled and terminal.camera.current,
			"Single terminal camera owner")
		if i == 0:
			terminal.screen_ui.entries.item_selected.emit(0)
		await process_frame
		terminal.leave() # Interrupt the camera tween.
		check(not terminal.active and actor.camera.current and actor.controls_enabled
				and ui.hud.visible and not actor.placement.input_suspended, "Restore local controls")
	check(world.administration.unread_count() == 2 and station.display.get_child_count() == 1,
		"No duplicate display, one message read")
	sample("UI x3", before)

func exercise_pilot(world: Node, controller: VehicleModule) -> void:
	var view: OemOptics = world.optics
	var before := Time.get_ticks_usec()
	for i in 3:
		var issue := view.pilot.start(controller)
		if not check(issue.is_empty(), "Pilot Sprint " + issue):
			return
		await physics_frame
		check(view.active() and view.camera.current and not view.actor.controls_enabled, "Pilot camera owns input")
		Input.action_press("move_forward")
		view.finish()
		check(not Input.is_action_pressed("move_forward") and not view.active() and not view.pilot.control
				and view.actor.controls_enabled and view.actor.camera.current, "Pilot clears global action and camera")
		await physics_frame
	sample("pilot x3", before)

func movement_key(pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_D
	event.physical_keycode = KEY_D
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func rejected_restore(menu: Control) -> void:
	# Schema-valid file, invalid physical placement. This forces a real failed
	# scene after the menu's on-disk validation succeeds.
	var source := WorldPersistence.load_candidate(path)
	if not check(source.ok and not source.data.environment.layout.records.is_empty(), "Read valid layout"):
		return
	source.data.environment.layout.records[0].position[0] = 1000.0
	var file := FileAccess.open(path + ".invalid", FileAccess.WRITE)
	if not check(file != null and file.store_string(WorldSaveFile.encode(source.data)), "Write test-only layout"):
		return
	file.close()
	var before := Time.get_ticks_usec()
	menu.continue_world(path + ".invalid")
	check(menu.launching, "Physical rejection occurs after validation")
	for i in 30:
		await process_frame
		if not is_instance_valid(menu) or not menu.launching:
			break
	await process_frame
	check(current_scene == menu and menu.visible and not menu.launching and root.get_child_count() == 1
			and menu.status.text.contains("outside the hall") and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE,
			"Failed world discarded, menu usable with placement diagnostic")
	if is_instance_valid(menu):
		sample("restore rejected", before, {"diagnostic": menu.status.text})

func run_cycle() -> void:
	var world := await launch(mount(), "New Game", "RD-001")
	if not world: return
	await exercise_ui(world)
	var report: String = world.save_world()
	if not check(report.begins_with("FACILITY STATE SAVED"), report): return
	var chamber := FileAccess.get_sha256(path)
	await unload(world, "chamber")

	world = await launch(mount(), "Engineering Test Hall", "ENG-02")
	if not world: return
	check(FileAccess.get_sha256(path) == chamber and world.administration.unread_count() == 3,
		"Fresh Hall does not overwrite or inherit the manual session")
	var kit := JIG.new().order(world.scrap_supply, 14)
	if not check(kit.ok, "Order Sprint " + kit.error): return
	# A machine snapshot contains a strong pilot reference. Retain only
	# the node and serial across unload, never the snapshot dictionary.
	var cluster: VehicleModule = world.machines.describe(kit.parts[0]).cluster
	var id := WorldEntities.id_for(cluster)
	await exercise_pilot(world, cluster)
	report = world.save_world()
	if not check(report.begins_with("FACILITY STATE SAVED"), report): return
	var hall := FileAccess.get_sha256(path)
	check(FileAccess.get_sha256(path + ".bak") == chamber and hall != chamber, "Rotate exact previous generation")
	# A newer remote can claim the input stream before a queued scene exits.
	check(world.optics.pilot.start(cluster).is_empty(), "Start pilot before handoff")
	var successor := ProbeRemote.new()
	successor.begin_input()
	Input.action_press("move_forward")
	await unload(world, "hall")
	check(Input.is_action_pressed("move_forward"), "A retiring pilot leaves the new owner in control")
	successor.end_input()
	check(not Input.is_action_pressed("move_forward"), "The new owner still releases its movement")

	var menu := mount()
	await rejected_restore(menu)
	if failures: return
	world = await launch(menu, "Continue saved world", "ENG-02")
	if not world: return
	check(FileAccess.get_sha256(path) == hall and not world.preserve_recovery_copy, "Retry keeps the primary generation")
	var controller := WorldEntities.resolve(world, id) as VehicleModule
	if not check(controller != null, "Saved Sprint controller identity"): return
	await exercise_pilot(world, controller)
	# A raw action sends no event. Exercise that path alongside a routed key.
	check(world.optics.pilot.start(controller).is_empty(), "Start interrupted pilot")
	movement_key(true)
	check(Input.is_action_pressed("move_right") and world.optics.pilot.move.x > .9, "Pilot receives D")
	Input.action_press("move_forward")
	Input.action_press("debug_overlay")
	await unload(world, "continue")
	if Input.is_action_pressed("move_forward"):
		interrupted_actions += 1
	check(not Input.is_action_pressed("move_forward") and not Input.is_action_pressed("move_right"),
		"Interrupted pilot releases movement before control returns")
	check(Input.is_physical_key_pressed(KEY_D) and Input.is_action_pressed("debug_overlay"),
		"Pilot unload preserves the physical key and unrelated synthetic actions")
	movement_key(false)
	Input.action_release("debug_overlay")

	world = await launch(mount(), "Recover previous world", "RD-001")
	if not world: return
	check(world.preserve_recovery_copy and world.administration.unread_count() == 2
			and WorldEntities.resolve(world, id) == null, "Recovery restores the original session only")
	report = world.save_world()
	check(report.begins_with("FACILITY STATE SAVED") and FileAccess.get_sha256(path + ".bak") == chamber,
		"Re-save retains the exact recovered backup " + report)
	# Exercise the real background publisher and shutdown join without waiting
	# minutes for its configured interval. Validate a new file, never a stale one.
	WorldEntitySchema.recipes()
	var previous := FileAccess.get_sha256(path + ".recovery") if FileAccess.file_exists(path + ".recovery") else ""
	world.recovery._attempt()
	check(world.recovery._writer.is_started(), "Recovery writer started")
	await unload(world, "recover")
	var recovery := WorldPersistence.load_candidate(path + ".recovery")
	check(recovery.ok and recovery.data.room == "RD-001" and previous != FileAccess.get_sha256(path + ".recovery"),
		"Writer completion survives scene exit")
	if not recovery.ok: return
	world = await launch(mount(), "Recover development autosave", "RD-001")
	if not world: return
	check(world.administration.unread_count() == 2 and FileAccess.get_sha256(path + ".bak") == chamber,
		"Autosave retains read state and leaves backup alone")
	await unload(world, "autosave")

func run() -> void:
	await process_frame
	initial_nodes = get_node_count()
	initial_orphans = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var args := OS.get_cmdline_user_args()
	var cycles := 3 if args.is_empty() else int(args[0])
	if args.size() > 1 or (not args.is_empty() and not args[0].is_valid_int()) or cycles < 1 or cycles > 100:
		push_error("Use 1–100 cycles")
		quit(2)
		return
	print("RD-030X lifecycle · ", Engine.get_version_info().string, " · ", Engine.physics_ticks_per_second, " Hz")
	sample("initial", Time.get_ticks_usec())
	for i in cycles:
		cycle = i + 1
		var before := Time.get_ticks_usec()
		await run_cycle()
		sample("cycle", before)
		if failures: break
	if failures:
		print("Retained isolated test checkpoint at ", ProjectSettings.globalize_path(path))
	else:
		for suffix in ["", ".bak", ".lock", ".invalid", ".recovery", ".recovery.lock"]:
			if FileAccess.file_exists(path + suffix):
				check(DirAccess.remove_absolute(path + suffix) == OK, "Remove only test-generated " + suffix)
	print("Direct unload with held pilot action · still pressed ", interrupted_actions, "/", cycle)
	print("RD-030X lifecycle · %d cycles · %d checks · %d failures" % [cycle, checks, failures])
	quit(int(failures > 0))
