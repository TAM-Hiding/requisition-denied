extends "res://tests/fixtures/rd031b1/replay.gd"
## Exercise the title menu, speech, pause, inactive window, a mid-grip
## retry, an interrupted press and the return to live editing.
const Voices = preload("res://scripts/awakening/voices.gd")
func retire(key:Key) -> void:
	var weak:WeakRef=weakref(session.world)
	await tap(key)
	for i in 90:
		await process_frame
		if not session.busy: break
	check(weak.get_ref()==null,"Previous owner retired")
	check(not paused and not Input.is_action_pressed("move_left"),"No stale pause or movement")

func run() -> void:
	session=Session.new()
	root.add_child(session)
	current_scene=session
	session.launch_opening("menu")
	await frames(3)
	var bank=session.front.voices
	check(bank.banks.size()==16,"Fresh profile includes all takes")
	for who:String in ["Otis","Aurora"]:
		for n in 3:
			bank.set_option(who,n)
			session.front._preview(who)
			check(bank.speaker.playing==(n!=2),"Audition or independent mute "+who)
	bank.set_option("Otis",1)
	bank.set_option("reduced",true)
	var missing:=Voices.new()
	missing.install(session,"user://uninstalled")
	check(not missing.say("where") and missing.options.Otis==1 and missing.options.Aurora==2,"No synthesis or delay")
	session.front._emit("start")
	for i in 90:
		await process_frame
		if not session.busy: break
	check(is_instance_valid(session.world),"Menu starts Play")
	if not session.world:
		quit(1)
		return
	wake=session.world.wake
	controls=session.world.get_node("PlayControls")
	await step_to(62)
	check(wake.motion.reduced_motion and not wake.display.snow.visible,"Reduced boot")
	check(wake.display.voices.current=="Otis" and wake.display.voices.options.Otis==1,"Alternate persisted")
	controls.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	var held:int=wake.ticks
	await frames(12)
	check(paused and held==wake.ticks,"Inactive window does not consume time")
	controls.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await tap(KEY_F10)
	check(not paused,"Resume after focus")
	await step_to(196)
	check(wake.display.line=="charge" and not wake.display.voices.speaker.playing,"Muted speaker still captioned")
	await tap(KEY_F10)
	held=wake.ticks
	await frames(5)
	check(paused and held==wake.ticks,"Explicit pause")
	Input.action_press("move_left")
	await retire(KEY_F6)
	check(not session.world and session.editor.visible,"Return during dialogue")
	session.editor.play()
	while session.busy: await process_frame
	wake=session.world.wake
	otis=session.world.get_node("Otis")
	await step_to(103)
	check(otis.physical_grip.begin(otis.target_hit(false)),"Actual grip")
	await retire(KEY_F5)
	check(is_instance_valid(session.world) and session.world.wake.ticks<10,"Retry during grip")
	await retire(KEY_F6)
	session.editor.test_point=Vector3(15.2,4.8,-2.35)
	session.editor.play(false,"@point")
	while session.busy: await process_frame
	wake=session.world.wake
	await frames(36)
	await tap(KEY_E)
	await tap(KEY_ENTER)
	check(wake.service.busy,"Exchange started")
	await retire(KEY_F6)
	check(not session.world and session.editor.visible,"Return mid-service")
	session.editor.play(true)
	while session.busy: await process_frame
	check(is_instance_valid(session.world) and session.world.wake.air_start,"Cold boundary survives interrupted play · "+session.last_error)
	await stop()
	print("RD-031B.1 lifetime · ",checks," checks · ",failures," failures")
	quit(1 if failures else 0)
