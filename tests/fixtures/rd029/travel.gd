extends "res://tests/fixtures/rd029/handpiece.gd"
## Independent clocks drive the actual handpiece and structural graph.
var tool: FusionTool
var actor: OtisController
var hud: TestHUD
var ui: CanvasLayer

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready:
		await physics_frame
	actor = world.get_node("Otis")
	tool = world.fusion
	ui = world.get_node("InteractionUI")
	hud = TestHUD.new()
	root.add_child(hud)
	for label in [hud.prompt,hud.tool_readout,hud.help]:
		hud.add_child(label)
	ui.set_physics_process(false)
	actor.set_physics_process(false)
	world.welder.freeze = true
	world.welder.held = true
	for fps: int in [30,60,120]:
		await trial(fps)
		center.z += 1.5
	await reach()
	center.z += 1.5
	await long_pass()
	hud.queue_free()
	world.queue_free()
	await physics_frame
	print("RD-029A travel: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func length_mm(group: FastenerConnection) -> float:
	var length := 0.0
	for bead in group.welds:
		length += bead.start.distance_to(bead.end)
	return length * 1000

func point(x: float, z: float, dt: float) -> void:
	actor.camera.look_at(center+Vector3(x,0,z))
	tool.tick(hud,actor.target_hit(),dt)

func trial(fps: int) -> void:
	world.welder.global_position = center + Vector3(2,-.5,1.5)
	var a := article("flat_plate_500mm",Vector3(-.25,-.009,0))
	var b := article("flat_plate_500mm",Vector3(.25,-.009,0))
	await physics_frame
	actor.camera.global_position = center+Vector3(.62,.8,.25)
	var dt := 1.0/fps
	tool.route(action("tool_secondary_aim",fps==120),hud)
	tool.route(action("tool_primary"),hud)
	point(.035,0,dt)
	var group: FastenerConnection = world.fastening.between(a,b)
	check(group != null,"Acquire 35 mm away at %d Hz" % fps)
	if group == null:
		tool.clear()
		return
	await physics_frame
	for i in fps:
		point(.10,0,dt)
	check(absf(length_mm(group)-6)<.01 and not tool.terminated,"100 mm lateral motion deposits no length")
	var bounded := true
	for i in fps:
		point(.05,.05,dt)
		bounded = bounded and length_mm(group) <= 6.01 + 50.0*(i+1)/fps
	var measured := length_mm(group)
	print("Travel %d Hz at one second %.4f mm including tack" % [fps,measured])
	check(bounded and absf(measured-53)<.02,"50 mm/s at %d Hz plus half tack" % fps)
	check(tool.fx._pool.global_position.distance_to(center+Vector3.BACK*.05)<.003,"Fusion point on actual seam")
	for i in fps:
		point(.1,0,dt)
	check(not tool.firing and absf(length_mm(group)-measured)<.01 and not tool.terminated,"Reverse pass cannot add strength")
	for i in fps:
		point(.10,-.05*(i+1)/fps,dt)
	check(absf(length_mm(group)-100)<.03,"Slow diagonal advance in opposite direction")
	# One flick from -50 to +180 mm may request only 125 mm. A held
	# cursor must not refill the lead as the arc catches up.
	for i in 4*fps:
		point(.01,.18,dt)
	check(absf(length_mm(group)-125.0)<.05 and not tool.firing,"Bounded lead on a stationary long flick")
	point(.01,-.19,dt)
	tool.route(action("tool_primary",false),hud)
	var stopped := length_mm(group)
	for i in fps:
		point(.01,-.19,dt)
	check(not tool.firing and length_mm(group)==stopped,"Release cancels pending travel")
	check(actor.fusion_aiming == (fps==120),"LMB release independent of zoom")
	tool.clear()

func reach() -> void:
	world.welder.global_position = center + Vector3(2,-.5,1.5)
	var a := article("flat_plate_500mm",Vector3(-.25,-.009,0))
	var b := article("flat_plate_500mm",Vector3(.25,-.009,0))
	await physics_frame
	var direction := Vector3(.4,1,.05).normalized()
	actor.camera.global_position = center + direction*1.91
	tool.route(action("tool_primary"),hud)
	point(.002,0,1.0/60)
	check(world.fastening.between(a,b)==null and not tool.firing,"Do not weld beyond eye reach")
	tool.route(action("tool_primary",false),hud)
	actor.camera.global_position = center + direction*1.88
	tool.route(action("tool_primary"),hud)
	point(.002,0,1.0/60)
	check(tool.firing and tool.fx._guide.visible and world.fastening.between(a,b)!=null,"Real deposit and guide at 1.88 m: "+tool.message)
	var serial: int = world.fastening.next_weld
	article("flat_plate_280mm",Vector3.UP*.12)
	await physics_frame
	point(.002,.075,.1)
	check(not tool.firing and tool.terminated and serial==world.fastening.next_weld,"Cover blocks a retained stroke")
	tool.clear()

func long_pass() -> void:
	world.welder.global_position = center + Vector3(2,-.5,1.5)
	var a := article("flat_plate_750mm",Vector3(0,-.009,-.215))
	var b := article("flat_plate_750mm",Vector3(0,-.009,.215))
	await physics_frame
	actor.camera.global_position = center+Vector3(.01,1,.5)
	tool.route(action("tool_primary"),hud)
	const DT := 1.0 / 60
	point(-.32,.005,DT)
	var group: FastenerConnection = world.fastening.between(a,b)
	check(group!=null,"Acquire long plate joint")
	if group == null:
		return
	await physics_frame
	var marks := [25.4,152.4,304.8,609.6]
	for frame in range(1,740):
		# Keep asking for more travel than the current frame can provide.
		point(-.32 + frame*DT*.05 + .035,.005,DT)
		if tool.terminated or tool.last.is_empty():
			break
		var mm := absf(tool.last.cursor-tool.last.initial)*1000.0
		if mm >= marks[0]:
			var mark: float = marks.pop_front()
			print("%.1f mm after %.3f s" % [mark,frame*DT])
			check(absf(frame*DT-mark/50)<DT+.00001,"Timed travel at %.1f mm" % mark)
			check(absf(length_mm(group)-mm-3.0)<2.51,"Physical length within one deposition increment")
			if marks.is_empty():
				break
	check(marks.is_empty() and group.welds.size()<250,"24-inch pass without discontinuity or per-frame meshes")
	tool.clear()
