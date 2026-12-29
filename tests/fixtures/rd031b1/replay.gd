extends "res://tests/validate_storage_cells.gd"
## Scripted input recording. No injected injuries, teleport or test-only
## movement. Headless supplies only mouse capture. The G hold passes an
## explicit elapsed time to avoid coupling the test to host wall time.
const Session = preload("res://scripts/builder/session.gd")
const Files = preload("res://scripts/builder/files.gd")
var session
var wake
var safe := false
var controls

func tap(key:Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=key
		event.keycode=key
		event.pressed=down
		root.push_input(event,true)
		await frames(2)

func open(resume:bool) -> bool:
	session=Session.new()
	root.add_child(session)
	current_scene=session
	session.launch_opening("continue" if resume else "start")
	for i in 160:
		await process_frame
		if not session.busy: break
	if not session.world:
		check(false,"Cannot start · "+session.last_error)
		return false
	facility=session.world
	wake=facility.wake
	controls=facility.get_node("PlayControls")
	otis=facility.get_node("Otis")
	if DisplayServer.get_name()=="headless":
		var old:=otis.locomotion.posture
		otis.locomotion.free()
		otis.locomotion=HeadlessLocomotion.new()
		otis.add_child(otis.locomotion)
		otis.locomotion.posture=old
		otis.locomotion.apply_profile()
	return true

func stop() -> void:
	if session.world:
		session.return_to_edit()
		while session.busy: await process_frame
	session.queue_free()
	await frames(4)

func step_to(t:int) -> void:
	while wake.ticks<t: await physics_frame

func cost(label:String) -> void:
	var t:=Time.get_ticks_usec()
	var intervals: Array[float]=[]

	var awake:=0
	for body in wake.articles:
		if wake.articles[body][4].get("floating",false) and not body.sleeping: awake+=1
	for i in 90:
		await physics_frame
		var now:=Time.get_ticks_usec()
		intervals.append((now-t)/1000.)
		t=now
	intervals.sort()
	print("B1 SAMPLE ",label," awake=",awake," / 90 intervals wall ms median=",intervals[45]," p95=",intervals[85])

func play_intro() -> void:
	check(wake.air_start and otis.gravity==0. and otis.camera.is_current(),"Awake first person")
	check(wake.display.voices.banks.size()==16,"Both offline voices per role, every cue fits")
	await step_to(60)
	check(wake.display.line=="where","First line on time")
	var original:=otis.position
	Input.action_press("move_left")
	await frames(40)
	Input.action_release("move_left")
	check(otis.position.distance_to(original)<.006,"Flail preserves drift")
	await step_to(209)
	check(wake.display.line=="charge","Second cue")
	await cost("drift")
	await step_to(443)
	check(wake.display.line=="gravity","Warning")
	await step_to(wake.WARNING_END+1)
	check(not wake.restored_gravity and wake.display.line=="" and wake.transition-wake.WARNING_END==480,"Eight full active seconds")
	var prior:=Files.slot_digest()
	check(prior!="missing" and "refused" in facility.save_world() and prior==Files.slot_digest(),"Opening protected")
	if safe:
		await step_to(wake.transition-95)
		otis.physical_grip.press()
		otis.physical_grip.advance(Time.get_ticks_usec()+PrecisionPlacement.HOLD_THRESHOLD_USEC+1)
		check(otis.physical_grip.on_conduit() and wake.motion.gripping(),"Sight-ray catch")
		print("B1 ACT ",wake.ticks," G · shoulder to grip ",otis.physical_grip.shoulders().distance_to(otis.physical_grip.anchor()))
	await step_to(wake.transition-1)
	check(not wake.restored_gravity,"No premature gravity")
	await physics_frame
	check(wake.restored_gravity and otis.gravity>9. and wake.ticks==wake.transition,"Synchronous restoration")
	for body in wake.articles:
		check(body.gravity_scale==1.,"Gravity for "+body.name)
	print("B1 LOAD ",wake.ticks," / ",Engine.physics_ticks_per_second," Hz  ",otis.position)
	if safe:
		await frames(42)
		check(wake.motion.gripping(),"Hold under load")
		Input.action_press("locomotion_sprint")
		Input.action_press("move_back")
		var t:int=wake.ticks
		while not otis.is_on_floor() and wake.ticks-t<565: await physics_frame
		Input.action_release("move_back")
		Input.action_release("locomotion_sprint")
		check(otis.is_on_floor() and wake.motion.gripping(),"Descend to support")
		print("B1 ACT Shift + S  ",wake.ticks-t," ticks")
		await tap(KEY_G)
	await frames(155)
	print("B1 REST ",otis.position," drives ",wake.motion.failed," posture ",otis.locomotion.posture," ",facility.last_world_report)
	print("B1 CONTACT ",wake.motion.traces.filter(func(row): return row.has("lost")))
	check(wake.motion.settled() and wake.consumed,"Steady landing")
	check(wake.motion.failed.is_empty()==safe and wake.motion.noisy,"Actual route damage")
	var saved:=Files.test(session.editor.doc)
	check(not saved.has("error") and saved.state.wake.consumed,"Stored fall")
	if not saved.has("error"): check(Files.revision(saved.state.wake.service)==Files.revision(wake.service.snapshot()),"Stored drives after fall")
	await cost("rest")

func repair() -> void:
	var serv=wake.service
	Input.action_press("move_right")
	for i in 1100:
		await physics_frame
		if otis.position.z < -2.27: break
	Input.action_release("move_right")
	await frames(18)
	print("B1 PAD ",otis.position," / ",otis.locomotion.posture)
	await tap(KEY_E)
	check(serv.docked,"Dock under own power")
	if not serv.docked: return
	var count:int=maxi(1,wake.motion.failed.size())
	for i in count:
		var digest:=Files.slot_digest()
		await tap(KEY_ENTER)
		check(serv.busy and "refused" in facility.save_world() and Files.slot_digest()==digest,"Busy press preserves previous generation")
		await frames(90)
		check(not serv.busy and serv.tray.size()==i+1,"Exchange "+serv._message)
	print("B1 FIT ",serv.installed," tray ",serv.tray,"  ",facility.last_world_report)
	check(wake.motion.failed.is_empty() and wake.motion.noisy!=safe,"Working drives")
	var saved:=Files.test(session.editor.doc)
	check(not saved.has("error") and Files.revision(saved.state.wake.service)==Files.revision(serv.snapshot()),"Persisted exchange")
	await tap(KEY_ESCAPE)
	check(not serv.docked,"Released")
	for i in 2:
		if otis.locomotion.posture!=0: await tap(KEY_ALT)
	await frames(28)
	check(otis.locomotion.posture==0,"Up on feet")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	safe=not args.has("--miss")
	if args.has("--restore"):
		if await open(true):
			await verify_resume(true)
		await stop()
		print("RD-031B.1 cold service · ",checks," checks · ",failures," failures")
		quit(1 if failures else 0)
		return
	if await open(false):
		await play_intro()
		if not args.has("--keep"):
			await repair()
		if args.has("--keep"):
			check(wake.motion.noisy and wake.service.tray.is_empty(),"Leave ankle in place")
		await leave()
	await stop()
	print("RD-031B.1 replay ",("catch" if safe else "miss")," · ",checks," checks · ",failures," failures")
	quit(1 if failures else 0)

func verify_resume(serviced:bool) -> void:
	var saved:=Files.test(session.editor.doc)
	check(not saved.has("error"),"Cold snapshot")
	if saved.has("error"): return
	var record:Dictionary=saved.state.wake.service
	check(Files.revision(record)==Files.revision(wake.service.snapshot()),"Cold serials, conditions and tray")
	check(wake.restored_gravity and wake.consumed and wake.display.beats.is_empty(),"No second warning")
	check(wake.motion.noisy==(record.condition[record.installed.ankle]=="rough") and wake.motion.failed.is_empty()==serviced,"Condition drives controller")
	var before:=Files.revision(session.editor.doc)
	await frames(120)
	check(wake.motion.traces.is_empty() and wake.display.line=="","No replayed impact or speech")
	check(before==Files.revision(session.editor.doc),"Design immutable")
	print("B1 COLD ",wake.motion.failed," ",record.installed," tray ",record.tray)

func approach_goal(target:Vector3) -> void:
	var vector:Vector3=(target-otis.position).slide(Vector3.UP)
	otis.locomotion.try_turn(wrapf(atan2(-vector.x,-vector.z)-otis.rotation.y,-PI,PI))
	Input.action_press("move_forward")
	for i in 125:
		await physics_frame
		var v:=otis.velocity.dot(vector.normalized())
		if vector.normalized().dot(target-otis.position)<=v*v/(2.*otis.acceleration): break
	Input.action_release("move_forward")
	await frames(19)

func leave() -> void:
	# Route around the riser, with a clear sight line to the iris.
	if otis.position.z>-.6:
		await approach_goal(Vector3(15.2,4.8,-1.23))
	await approach_goal(Vector3(13.8,4.8,-1.16))
	await approach_goal(Vector3(11.4,4.8,0))
	await tap(KEY_E)
	await frames(68)
	await approach_goal(Vector3(9.55,4.8,0))
	check(facility.builder_doors.iris.opened and facility.location_at(otis.position).room_id=="overlook","Reach the landing "+str(otis.position))
	print("B1 LANDING ",otis.position)
