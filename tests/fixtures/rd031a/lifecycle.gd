extends SceneTree
## Stop in the middle of live interactions. Exercise actual Builder input
## routing and measure wall time separately from the fixed simulation clock.
const Plan = preload("res://scripts/builder/plan.gd")
const Files = preload("res://scripts/builder/files.gd")
const Library = preload("res://scripts/builder/library.gd")
var session
var ed
var checks := 0
var failed := 0
var cycle := 0
var base_orphans := 0
var normal := ""
var retired := []

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool, detail:String) -> bool:
	checks+=1
	if not ok:
		failed+=1
		push_error("Cycle %d · "%cycle + detail)
	return ok

func ticks(n:int) -> void:
	for i in n: await physics_frame

func key(code:Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		root.push_input(ev,true)

func settle() -> void:
	for i in 120:
		await process_frame
		if not session.busy: break
	check(not session.busy,"Play transition finished")

func sample(phase:String, start:int, extra:Dictionary={}) -> void:
	var row := {"phase":phase,"cycle":cycle,"rooms":ed.doc.rooms.size(),"ms":(Time.get_ticks_usec()-start)/1000.,
		"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT)), "resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nodes":get_node_count(),"orphans":int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"static_bytes":OS.get_static_memory_usage(),"tweens":get_processed_tweens().size(),"buses":AudioServer.bus_count}
	row.merge(extra)
	print("RD31-TIME ",JSON.stringify(row))

func pacing(phase:String) -> void:
	await ticks(6)
	var start := Time.get_ticks_usec()
	var begin := start
	var times := []
	for i in 90:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append((now-begin)/1000.)
		begin = now
	times.sort()
	sample(phase,start,{"frames":times.size(),"median_ms":times[44],"p95_ms":times[85],"max_ms":times.back()})

func safety() -> void:
	var blocked := Library.example()
	blocked.items.append(Plan.item("pipe","column","shop",-4.25,3,2.95,.22,2,.22))
	ed.load_plan(blocked)
	ed.play(false,"upper")
	await settle()
	check(session.world==null and "pipe" in session.last_error and "3.000" in session.last_error, "Name blocked upper spawn · "+session.last_error)
	check(current_scene==session and ed.visible and ed.can_process(),"Failed spawn restores editor")
	ed.test_point=Vector3(0,3,0)
	ed.play(false,"@point")
	await settle()
	check(session.world==null and "support" in session.last_error,"Upper void cannot drop to floor")
	print("REJECT ",session.last_error)
	ed.test_point=Vector3.ZERO
	ed.play(false,"@point")
	await settle()
	check(is_instance_valid(session.world),"Supported point launches")
	key(KEY_F6)
	await settle()

func prepare(file:String) -> void:
	var start := Time.get_ticks_usec()
	ed.load_plan(Files.read_plan("res://data/builder/"+file+".rdplan"))
	sample("open",start)
	var change:Dictionary = ed.doc.duplicate(true)
	change.links[0].w=2.25
	change.links[0].travel=1.17
	start=Time.get_ticks_usec()
	ed.preview(change,["freight"],"Change opening")
	sample("preview",start,{"rebuild_ms":ed.last_rebuild_ms})
	start=Time.get_ticks_usec()
	ed.accept()
	sample("commit_with_autosave",start)
	start=Time.get_ticks_usec()
	ed.rebuild()
	sample("committed_rebuild",start)
	ed.surface.set_view("Orbit")
	ed.surface.frame()
	check(ed.surface.camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"Orbit camera active")
	check(ed.history.size()==1 and ed.doc.links[0].w==2.25,"Accepted preview")
	await pacing("editor_frames")

func survey(w) -> void:
	var actor:OtisController=w.get_node("Otis")
	var drone:AuroraProbe=w.aurora
	var door:Node=w.builder_doors.freight
	actor.position=Vector3(7.65,.01,0)
	actor.rotation.y=PI/2
	drone.position=Vector3(4.45,1.57,0)
	drone.linear_velocity=Vector3.ZERO
	w.fastening.sync_body_transform(drone)
	drone.following=true
	drone.follow()
	await ticks(40)
	check(drone.room(drone.position)=="shop" and drone.position.x<5.5,"Wait at closed route")
	check(w.get_node("PlayControls").selected==door,"Actual freight door targeted")
	key(KEY_E)
	await ticks(85)
	check(door.opened,"E opens assigned door")
	actor.position=Vector3(9.5,.01,.65)
	for i in 300:
		await physics_frame
		if drone.position.x>6.45: break
	print("AURORA ",drone.position," ",drone.desired_position," ",drone.behavior)
	check(drone.room(drone.position)=="store" and drone.position.x>6.4,"Fly through reopened route")
	check(w.location_at(Vector3(75,0,0))==null,"Exterior remains void")

func interrupt(w) -> void:
	var actor:OtisController=w.get_node("Otis")
	var ui=w.get_node("InteractionUI")
	match cycle:
		1,6: await pacing("play_frames")
		2: check(ui.inventory.show_inventory(ui.hud) and ui.inventory.active,"Inventory owns controls")
		3,8:
			check(ui.probe_remote.start(w.builder_items.probe),"Link OP/01")
			Input.action_press("move_forward")
			if cycle==8:
				ui.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
				check(not ui.application_focused,"Focus loss delivered")
				ui.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		4:
			var bar=w.builder_items.bar
			var target:Vector3=bar.global_position
			actor.position=target+Vector3(0,-target.y,-.93)
			actor.rotation.y=PI
			actor.camera.look_at(target+Vector3.UP*.043)
			w.fastening.sync_body_transform(actor)
			check(actor.placement.begin_world(bar),"Ray-checked active precision grab")
		5: await survey(w)
		7:
			var target:Vector3=w.get_node("Terminal").position
			actor.position=target+Vector3(0,.01-target.y,1.4)
			actor.camera.look_at(target)
			await ticks(4)
			check(w.terminal_session.enter(),"Enter administration CRT")
		9:
			check(actor.equipment.pick_up(w.builder_items.gun).ok,"Pickup from current SceneTree world")
			check(actor.equipment.stow().ok,"Stow")
		10: Input.action_press("move_forward")
	await ticks(2)

func round_trip() -> void:
	var snapshot:Dictionary=ed.snapshot()
	var pose:Transform3D=ed.surface.camera.transform
	var start := Time.get_ticks_usec()
	key(KEY_F6)
	await settle()
	var w=session.world
	if not check(is_instance_valid(w) and w==current_scene and w.world_ready,"Active world · "+session.last_error): return
	sample("play",start,{"runtime_ms":w.launch_usec/1000.})
	check(w.rooms.size()==ed.doc.rooms.size() and not ed.visible and not ed.can_process(),"Private shell with suspended editor")
	check(w.world_restored.get_connections().is_empty() and w.get_node("PlayControls").return_requested.get_connections().size()==1,"Single callbacks")
	check(w.get_node("Otis").camera.current and w.builder_items.probe.get_parent()!=null,"Camera and OP/01")
	check(not w.builder_doors.freight.opened,"Fresh door state")
	var refs := [weakref(w),weakref(w.builder_items.probe),weakref(w.aurora),weakref(w.machines),weakref(w.get_node("Otis")),weakref(w.get_node("InteractionUI"))]
	await ticks(6)
	await interrupt(w)
	start=Time.get_ticks_usec()
	key(KEY_F6)
	await settle()
	sample("return",start,{"retire_ms":session.return_usec/1000.})
	await ticks(6)
	check(current_scene==session and not session.world and ed.visible and ed.can_process(),"Restored editor ownership")
	check(ed.snapshot()==snapshot and ed.history.size()==1 and ed.surface.camera.transform.is_equal_approx(pose),"Design and editor preserved")
	check(not Input.is_action_pressed("move_forward") and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"Released movement and mouse")
	for ref in refs: check(ref.get_ref()==null,"World reference released")
	check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==base_orphans,"Orphan balance")
	check(Files._digest(WorldPersistence.PATH)==normal,"Normal save hasn't changed")
	retired.append(int(Performance.get_monitor(Performance.OBJECT_COUNT)))
	sample("settled",start)

func run() -> void:
	print("SYSTEM ",OS.get_processor_name()," / ",DisplayServer.get_name()," / ",Engine.get_version_info().string)
	normal=Files._digest(WorldPersistence.PATH)
	var menu=load("res://scenes/main_menu.tscn").instantiate()
	root.add_child(menu)
	current_scene=menu
	for button in menu.find_children("*","Button",true,false):
		if button.text=="Facility Builder":
			button.pressed.emit()
			break
	await ticks(5)
	session=current_scene
	ed=session.editor
	base_orphans=int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	await safety()
	for n in range(1,11):
		cycle=n
		if n==1: await prepare("Returns-Repair")
		if n==6: await prepare("Returns-Extended")
		if n==7:
			var with_crt:Dictionary=ed.doc.duplicate(true)
			with_crt.items.append(Plan.item("crt","terminal","shop",3.,0.,-3.45,1.82,2.025,.94))
			ed.doc=with_crt
			ed.rebuild()
		await round_trip()
	check(retired.size()==10 and retired[9]-retired[6]<100,"Bounded same-plan object count")
	session.queue_free()
	await ticks(8)
	check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==base_orphans,"Shutdown orphan balance")
	print("RD-031A lifetime · ",checks-failed,"/",checks," · settled objects ",retired)
	quit(1 if failed else 0)
