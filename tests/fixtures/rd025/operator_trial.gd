extends SceneTree
## Desktop gameplay review. --case chooses one continuous take. Write it with
## Godot Movie Maker to retain the engine's own spatial stereo audio.
var facility: Node3D
var hall: Node3D
var actor: OtisController
var ui: Node
var remote: ProbeRemote
var probe: ObservationProbe
var scenario := "deploy"
var checks := 0
var failures := 0
var held_keys := {}
var marks := {}
var emitted := {}
var step_frames: Array[int] = []
var record := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	record = "--record" in OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = record
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--case="):
			scenario = argument.trim_prefix("--case=")
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 42
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready: await physics_frame
	actor = facility.get_node("Otis")
	hall = facility.get_node("EngineeringTestHall")
	ui = facility.get_node("InteractionUI")
	remote = ui.probe_remote
	facility.get_node("FacilityAudio").cue_started.connect(on_sound)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	ui.application_focused = true
	if scenario in ["uplink","uplink_mouse"]:
		var spare: ObservationProbe=facility.scrap_supply.dispense_probe()
		check(spare!=null,"Issue a separate probe before the operator's unit")
		await frames(5)
	if scenario == "deploy":
		await terminal_acquisition()
	else:
		probe = facility.scrap_supply.dispense_probe()
	if is_instance_valid(probe):
		if scenario != "deploy":
			await stage_carried_probe()
		if is_instance_valid(probe) and await enter_pilot():
			match scenario:
				"deploy": await deploy()
				"flight": await fast_flight()
				"inspect": await infrastructure()
				"wall": await surface_walk(false)
				"ceiling": await surface_walk(true)
				"nest": await nest_trial()
				"return": await return_to_operator()
				"recover": await recover()
				"edge": await storage_boundaries()
				"uplink", "uplink_mouse": await terminal_relink()
				"housing": await document_housing()
	release_keys()
	if record:
		check(emitted.get("probe_latch",0)>0,"Real mixer started contact or pilot latch")
		check(emitted.get("probe_hover",0)>0,"Real mixer started the flight motor")
		if scenario in ["wall","ceiling"]:
			check(emitted.get("probe_tick",0)>3,"Articulated steps fired distinct live spatial sounds")
	marks.spatial_cues=emitted
	if not step_frames.is_empty(): marks.step_frames=step_frames
	print("OP01 REVIEW ",scenario," ",JSON.stringify(marks)," checks=",checks," failures=",failures)
	facility.queue_free()
	await frames(3)
	quit(int(failures>0))

func check(ok: bool, description: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(scenario+" | "+description)
	return ok

func on_sound(cue: StringName, source: Node3D, voice: AudioStreamPlayer3D) -> void:
	if source==probe and String(cue).begins_with("probe_") and voice.stream is AudioStreamWAV:
		emitted[cue] = int(emitted.get(cue,0))+1
		if cue == &"probe_tick": step_frames.append(Engine.get_frames_drawn())

func mark(label: String) -> void:
	marks[label] = Engine.get_frames_drawn()
	print("OP01 FRAME ",label," ",marks[label])

func frames(ticks: int) -> void:
	for tick in ticks: await physics_frame

func stand(where: Vector3, look: Vector3) -> void:
	actor.global_position = where
	actor.velocity = Vector3.ZERO
	actor.global_rotation.y = atan2(where.x-look.x,where.z-look.z)
	facility.fastening.sync_body_transform(actor)
	actor.camera.look_at(look)
	actor.camera.make_current()

func event(code: Key, pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode=code
	key.physical_keycode=code
	key.pressed=pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func tap(code: Key) -> void:
	event(code,true)
	event(code,false)

func set_key(code: Key, pressed: bool) -> void:
	if pressed == held_keys.has(code): return
	if pressed: held_keys[code]=true
	else: held_keys.erase(code)
	event(code,pressed)

func release_keys() -> void:
	for code: Key in held_keys.keys(): set_key(code,false)

func mouse(delta: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.relative=delta
	motion.screen_relative=delta
	Input.parse_input_event(motion)
	Input.flush_buffered_events()

func terminal_acquisition() -> void:
	var station: TerminalInteraction = facility.scrap_session
	var rack := station._target
	stand(rack.global_position+Vector3(0,-1.20,-1.12),rack.global_position)
	await frames(12)
	mark("begin")
	tap(KEY_E)
	await frames(29)
	if not check(station.active,"Native rack interaction opens"): return
	facility.scrap_supply.delivered.connect(func(part: InteractableObject): probe=part as ObservationProbe,CONNECT_ONE_SHOT)
	station.scrap_panel.probe_button.pressed.emit()
	await frames(37)
	tap(KEY_ESCAPE)
	if not check(is_instance_valid(probe),"Terminal issues one tangible OP/01"): return
	stand(Vector3(probe.global_position.x+.65,.015,probe.global_position.z-.42),probe.global_position)
	await frames(15)
	actor.camera.look_at(probe.global_position)
	await frames(12)

func context_action(action: StringName) -> bool:
	actor.camera.look_at(probe.global_position)
	await frames(8)
	tap(KEY_E)
	await frames(8)
	if not check(ui.menu_open and ui.menu_target==probe,"Native E context selects the physical probe"): return false
	var index: int = ui.menu_actions.find(action)
	if not check(index>=0,"Context offers "+action): return false
	var button := ui.menu_items.get_child(index) as Button
	if not check(not button.disabled,"Context accepts "+action): return false
	button.grab_focus()
	await frames(20)
	button.pressed.emit()
	await frames(5)
	return true

func stage_carried_probe() -> void:
	check(actor.equipment.pick_up(probe).ok,"Physical probe can be carried to the hall")
	var where := hall.to_global(Vector3(1,.02,13))
	if scenario=="wall": where=hall.to_global(Vector3(7.5,.02,9))
	if scenario=="ceiling": where=hall.to_global(Vector3(2,.02,15))
	stand(where,where+Vector3(0,1.05,-2))
	await frames(12)
	check(actor.equipment.drop().ok,"Deploy carried probe via normal equipment drop")
	await frames(53)
	actor.camera.look_at(probe.global_position)

func enter_pilot() -> bool:
	if not await context_action(&"remote_pilot"): return false
	return check(remote.active() and root.get_camera_3d()==remote.camera,"Camera and input transferred from Otis")

func move_key(code: Key, ticks: int, fine := false) -> void:
	set_key(KEY_CTRL,fine)
	set_key(code,true)
	await frames(ticks)
	set_key(code,false)
	set_key(KEY_CTRL,false)

func mouse_button(button: MouseButton, pressed: bool) -> void:
	var click := InputEventMouseButton.new()
	click.button_index=button
	click.pressed=pressed
	Input.parse_input_event(click)
	Input.flush_buffered_events()

func altitude(button: MouseButton, ticks: int, fine := false) -> void:
	set_key(KEY_CTRL,fine)
	mouse_button(button,true)
	await frames(ticks)
	mouse_button(button,false)
	set_key(KEY_CTRL,false)

func deploy() -> void:
	await altitude(MOUSE_BUTTON_RIGHT,24)
	await frames(38)
	check(probe.mode=="flight" and probe.global_position.y>.8,"Remote takeoff and hover")
	mark("end")

func fast_flight() -> void:
	await altitude(MOUSE_BUTTON_RIGHT,29)
	await frames(18)
	mark("begin")
	var before := probe.global_position
	await move_key(KEY_W,76)
	var speed := probe.linear_velocity.length()
	await move_key(KEY_D,27)
	await move_key(KEY_A,23)
	await frames(36)
	var travel := before.distance_to(probe.global_position)
	check(speed>5 and travel>5,"Responsive forward flight and lateral reversal")
	marks.speed_mps=speed
	marks.travel_m=travel
	mark("end")

func infrastructure() -> void:
	mark("begin")
	await altitude(MOUSE_BUTTON_RIGHT,92)
	await frames(24)
	mouse(Vector2(310,105))
	await move_key(KEY_D,44,true)
	await frames(30)
	check(probe.global_position.y>5,"Pilot can inspect infrastructure above player reach")
	marks.altitude_m=probe.global_position.y
	mark("end")

func surface_walk(ceiling: bool) -> void:
	await altitude(MOUSE_BUTTON_RIGHT,153 if ceiling else 16)
	await frames(25)
	if not ceiling:
		await move_key(KEY_D,54)
		await frames(14)
	tap(KEY_E)
	await frames(80)
	print("SURFACE ",hall.to_local(probe.global_position)," ",probe.mode," ",probe.up_normal," ",probe.status)
	if not check(probe.mode=="surface" and (probe.up_normal.y<-.9 if ceiling else absf(probe.up_normal.y)<.15),"Legs attach to the intended surface"): return
	mouse(Vector2(0,-290) if ceiling else Vector2(510,15))
	tap(KEY_C)
	await frames(15)
	mark("begin")
	var before := probe.global_position
	await move_key(KEY_W,135)
	await frames(20)
	var travel := probe.global_position.distance_to(before)
	marks.travel_m=travel
	marks.climb_m=probe.global_position.y-before.y
	check((ceiling or marks.climb_m>.35) and travel>.3 and probe.mode=="surface","Sustained articulated surface traversal")
	tap(KEY_E)
	await frames(38)
	check(probe.mode=="flight","Detach and retract into flight")
	mark("end")

func nest_trial() -> void:
	await altitude(MOUSE_BUTTON_RIGHT,17,true)
	await frames(17)
	mouse(Vector2(105,145))
	tap(KEY_C)
	await frames(10)
	mark("begin")
	tap(KEY_N)
	await frames(110)
	check(probe.mode=="nested" and not remote.active(),"N obtains support and unwinds remote control")
	mark("end")

func return_to_operator() -> void:
	await altitude(MOUSE_BUTTON_RIGHT,32)
	await move_key(KEY_D,32)
	await frames(20)
	mark("begin")
	var position := probe.global_position
	var body_start := actor.global_position
	tap(KEY_ESCAPE)
	await frames(9)
	mouse(Vector2(110,-350))
	await frames(20)
	check(not remote.active() and root.get_camera_3d()==actor.camera,"Esc restores the Otis camera")
	await move_key(KEY_W,24)
	await frames(20)
	check(actor.global_position.distance_to(body_start)>.25 and probe.global_position.distance_to(position)<.55,"Ordinary walking resumes while the probe stays in place")
	mark("end")

func recover() -> void:
	await altitude(MOUSE_BUTTON_RIGHT,16,true)
	await frames(30)
	tap(KEY_ESCAPE)
	await frames(8)
	mark("begin")
	if not await context_action(&"pick_up"): return
	check(actor.equipment.held_item()==probe,"Recovered OP/01 is the same rigid body")
	event(KEY_E,true)
	await frames(38)
	event(KEY_E,false)
	await frames(9)
	check(actor.equipment.container.contains(probe),"Holding E stows the probe in the satchel")
	var mixer := FacilitySound.for_source(probe)
	await frames(25)
	check(not mixer._loops.has(FacilitySound._key(probe,&"probe_hover")),"Stowing airborne equipment silences flight loop")
	tap(KEY_T)
	await frames(12)
	ui.inventory.select_item(probe)
	await frames(70)
	check(ui.inventory.active,"Inventory opens on the recovered item")
	mark("end")

func storage_boundaries() -> void:
	var id := WorldEntities.id_for(probe)
	var old_actor := actor.global_position
	mouse_button(MOUSE_BUTTON_RIGHT,true)
	await frames(20)
	mouse_button(MOUSE_BUTTON_RIGHT,false)
	await frames(18)
	var checkpoint := "user://rd025-operator-%s.json" % OS.get_process_id()
	if not check(WorldPersistence.save(facility,checkpoint).ok,"Publish a flying probe checkpoint during Remote Pilot"): return
	if not await reload_probe(checkpoint,id): return
	check(probe.mode=="flight" and not remote.active() and actor.controls_enabled and actor.camera.is_current(),"Fresh Facility restores flight with clean input")
	check(actor.global_position.distance_to(old_actor)<.04,"Remote flight preserves the original operator location")
	if not await enter_pilot(): return
	await altitude(MOUSE_BUTTON_LEFT,38)
	await frames(22)
	tap(KEY_N)
	await frames(100)
	check(probe.mode=="nested" and not remote.active(),"Nest on the floor")
	if not check(WorldPersistence.save(facility,checkpoint).ok,"Publish the nested probe checkpoint"): return
	if not await reload_probe(checkpoint,id): return
	check(probe.mode=="nested" and is_instance_valid(probe.support) and probe.shell.deploy>.85,"Live feet regain saved nested support")
	if not await context_action(&"pick_up"): return
	check(actor.equipment.stow().ok and actor.equipment.container.contains(probe),"Carry and stow nested item")
	await frames(5)
	check(not probe.deployable() and probe.mode=="idle" and not is_instance_valid(probe.support),"Storage cancels adhesive support")
	if not check(WorldPersistence.save(facility,checkpoint).ok,"Publish the stored probe checkpoint"): return
	if not await reload_probe(checkpoint,id): return
	check(actor.equipment.container.contains(probe) and probe.storage_owner==actor.equipment.container,"Original identity and ownership survive stored checkpoint")
	check(actor.equipment.carry_item(probe).ok,"Draw the same stored probe")
	var box := WorldEntities.resolve(facility,"RD017-TOOLS") as PhysicalContainer
	# Bring the service box from its locker to the operator's work area.
	box.global_position = actor.global_position+Vector3(.30,.12,-.88)
	facility.fastening.sync_body_transform(box)
	actor.camera.look_at(box.global_position)
	await frames(20)
	var search: ContainerSearch = ui.container_search
	if not check(search.enter(box,ui.hud).is_empty(),"Open the real service toolbox within reach"): return
	var gross := box.mass
	search.store_held()
	await frames(12)
	search.inspect_detail(probe)
	check(box.storage.contains(probe) and is_equal_approx(box.mass,gross+probe.mass) and id in search.details.text,"Toolbox records the probe, mass and inspection identity")
	if not check(search.bag.interior.proxies.has(probe),"Storage preview contains physical probe"): return
	var proxy: RigidBody3D = search.bag.interior.proxies[probe]
	check(proxy.find_children("*","MeshInstance3D",true,false).size()>8,"Storage shows the manufactured optical shell and leg segments")
	search.take(probe)
	check(box.storage.contains(probe),"Closed extraction gate retains probe")
	check(search.bag.interior.begin_drag(probe),"Grab physical probe in box")
	search.bag.interior.drag_goal.y=.36
	await frames(110)
	search.take(probe)
	check(actor.equipment.held_item()==probe and not box.storage.contains(probe),"Lift through opening and recover original item")
	search.leave()
	actor.camera.look_at(actor.global_position+Vector3(-.5,1.15,-1.4))
	check(actor.equipment.drop().ok,"Redeploy the probe from the service box")
	await frames(50)
	if not await enter_pilot(): return
	probe.queue_free()
	await frames(5)
	check(not remote.active() and actor.controls_enabled and actor.camera.is_current(),"Deleting the linked body unwinds remote control")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint+".bak"))

func reload_probe(path: String, id: String) -> bool:
	var saved := WorldPersistence.load_candidate(path)
	if not check(saved.ok,"Read validated disk checkpoint"): return false
	facility.free()
	await process_frame
	facility=preload("res://scenes/facility.tscn").instantiate()
	facility.pending_world=saved.data
	root.add_child(facility)
	current_scene=facility
	var issue: String=await facility.world_restored
	if not check(issue.is_empty(),"Restore into fresh Facility: "+issue): return false
	hall=facility.get_node("EngineeringTestHall")
	actor=facility.get_node("Otis")
	ui=facility.get_node("InteractionUI")
	remote=ui.probe_remote
	probe=WorldEntities.resolve(facility,id) as ObservationProbe
	await frames(30)
	return check(is_instance_valid(probe),"Checkpoint reconstitutes OP/01 with its physical identity")

func crt_point(station: TerminalInteraction, position: Vector2) -> Vector2:
	var uv := position/Vector2(station._display.size)-Vector2(.5,.5)
	var local := Vector3(uv.x*station._screen_size.x,-uv.y*station._screen_size.y,0)
	return station.camera.unproject_position(station._surface.to_global(local))

func click_at(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position=point
	move.global_position=point
	root.push_input(move,true)
	for pressed: bool in [true,false]:
		var click := InputEventMouseButton.new()
		click.position=point
		click.global_position=point
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=pressed
		root.push_input(click,true)

func terminal_relink() -> void:
	await altitude(MOUSE_BUTTON_RIGHT,154 if scenario=="uplink_mouse" else 82)
	await frames(24)
	var mouse_test := scenario=="uplink_mouse"
	if mouse_test:
		tap(KEY_N)
		await frames(75)
		if not check(probe.mode=="nested" and not remote.active(),"Nest at the high Hall ceiling"): return
	var previous := probe.global_position
	var id := WorldEntities.id_for(probe)
	var checkpoint := "user://rd025-link-%s.json" % OS.get_process_id()
	if not check(WorldPersistence.save(facility,checkpoint).ok,"Save elevated probe while connected"): return
	if not await reload_probe(checkpoint,id): return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint))
	var station: TerminalInteraction=facility.scrap_session
	var rack := station._target
	stand(rack.global_position+Vector3(0,-1.20,-1.12),rack.global_position)
	await frames(15)
	tap(KEY_E)
	await frames(28)
	if not check(station.active,"Enter the physical terminal after Continue"): return
	var links: Button=station.scrap_panel.deployed_probes
	var hotspot:=crt_point(station,links.get_global_rect().get_center())
	click_at(hotspot)
	await frames(14)
	var rows: ItemList=station.scrap_panel.probe_links
	if not check(rows.visible and rows.item_count==2,"Projected live CRT link button lists both saved probes"): return
	var index := -1
	for row in rows.item_count:
		if id in rows.get_item_text(row): index=row
	if not check(index==1,"The elevated probe appears after the separate idle unit"): return
	if mouse_test:
		var first_row := rows.get_global_rect().position+rows.get_item_rect(index).get_center()
		click_at(crt_point(station,first_row))
	else:
		tap(KEY_DOWN)
		if station.active: tap(KEY_ENTER)
	await frames(16)
	check(remote.active() and remote.probe==probe and not station.active,"Choose saved remote through the CRT and transfer input")
	check(probe.global_position.distance_to(previous)<.05,"Reacquire the elevated body in place")

func document_housing() -> void:
	await altitude(MOUSE_BUTTON_RIGHT,14,true)
	await frames(24)
	tap(KEY_ESCAPE)
	var observer := Camera3D.new()
	facility.add_child(observer)
	observer.near=.003
	observer.fov=40
	observer.global_position=probe.shell.to_global(Vector3(.025,.018,.145))
	observer.look_at(probe.global_position)
	observer.make_current()
	ui.hide()
	RenderingServer.render_loop_enabled=true
	await RenderingServer.frame_post_draw
	var saved := root.get_texture().get_image().save_webp("res://docs/rd025/media/housing.webp",false,.93)
	check(saved==OK,"Record the manufactured rear identification and access fasteners")
	var labels := probe.shell.find_children("*","Label3D",false,false)
	check(labels.size()==1 and labels.front().text=="OP/01","Identification is physically present on the flying shell")
