extends "res://tests/fixtures/rd030b71/carrier.gd"
const Bay := preload("res://scripts/scrap/walking_bay.gd")
var lab: Node

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 10: await physics_frame
	lab = world.get_node("EngineeringTestHall/MotionLab")
	check(not lab.stations and not lab.recorder,"No obstacles or sampling on startup")
	tap(KEY_F10)
	for i in 2: await physics_frame
	check(not lab.stations,"Plain F10 left to the grip fixture")
	await deploy(false)
	check(is_instance_valid(lab.stations),"Install under mezzanine")
	if lab.stations:
		var bench: StaticBody3D = lab.stations.get_node("Bench")
		check(bench.has_meta(&"no_fasteners") and lab.stations.has_node("Wall") and lab.stations.has_node("Duct"),"Transient stations")
		var actor: OtisController = world.get_node("Otis")
		var home := actor.global_transform
		actor.global_position = lab.to_global(Vector3(0,.025,21.53))
		world.fastening.sync_body_transform(actor)
		for i in 3: await physics_frame
		await deploy(true)
		check(is_instance_valid(bench),"Refuse to fold on occupied floor")
		actor.global_transform = home
		world.fastening.sync_body_transform(actor)
		for i in 2: await physics_frame
		await deploy(false)
		check(not is_instance_valid(bench) and lab.stations,"Reset")
		await deploy(true)
		check(not lab.stations,"Fold away")
	var order := Bay.new().order(world.scrap_supply)
	check(order.ok,order.error)
	if order.ok:
		parts.assign(order.parts)
		await observe()
	await preload("res://tests/fixtures/rd030x/retire.gd").unload(self, world)
	print("Motion lab · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func deploy(stow: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_F10
	event.pressed = true
	event.ctrl_pressed = true
	event.shift_pressed = stow
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)
	for i in 3: await physics_frame

func observe() -> void:
	for i in 55: await physics_frame
	var machine: Dictionary = world.machines.describe(parts[0])
	check(world.optics.pilot.start(machine.cluster).is_empty(),"Take control")
	if not world.optics.pilot.control: return
	tap(KEY_F11)
	check(lab.recorder and lab.recorder.enabled,"Enable in piloting")
	if not lab.recorder: return
	var trace = lab.recorder
	for i in 10: await physics_frame
	if OS.get_environment("MOTION_SOAK")=="1":
		for i in 370: await physics_frame
		check(trace.frames.size()==360 and trace.latest.tick-trace.frames.front().tick==359,"Window rolls")
		var times := []
		for sample in trace.frames: times.append(sample.sampling_us)
		times.sort()
		print("Motion sampling µs median ",times[180]," p95 ",times[342])
	check(trace.latest.mode=="Pilot" and trace.latest.steering=="Locked","Pilot telemetry")
	check(trace.latest.hands.size()==4 and trace.latest.feet.size()==2 and trace.latest.parts.size()>=10,"Real configuration")
	check(trace.latest.hull.size()>=2 and trace.latest.has("com"),"Actual support hull and COM")
	for foot in trace.latest.feet:
		check(foot.boxes.size()>0 and foot.boxes[0].corners.size()==4 and foot.depth_mm!=null,"Surface probes")
		check(foot.supported and foot.contacts[0].has("normal"),"Real contact")
		check(foot.has("compression_mm") and foot.has("over_budget_ticks"),"Distinguish rubber and collision")
		print("Foot ",foot.family," ",foot.depth_mm," mm · compression ",foot.compression_mm," mm")
	press(KEY_W,true)
	for i in 12: await physics_frame
	press(KEY_W,false)
	check(trace.latest.move.length()>0.,"Live travel input")
	tap(KEY_ESCAPE)
	for i in 16: await physics_frame
	check(trace.latest.mode=="Parked" and trace.latest.feet.size()==2,"Track the same build after exit")
	tap(KEY_F11)
	var count: int = trace.frames.size()
	for i in 5: await physics_frame
	check(not trace.enabled and trace.frames.size()==count,"Sampling suspended")
	var start := Time.get_ticks_usec()
	tap(KEY_F12)
	print("Export request ms ",(Time.get_ticks_usec()-start)*.001)
	for i in 300:
		if not trace._writer.is_started(): break
		await process_frame
	check(FileAccess.file_exists(trace._last_export),"Export paused window")
	if not FileAccess.file_exists(trace._last_export): return
	var json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(trace._last_export))
	var rows: Array = json.frames
	check(rows.front().feet[0].pose.size()==4 and rows.front().feet[0].boxes[0]["size"].size()==3,"Numeric poses and bounds")
	check(rows.size()==count and rows.front().mode=="Pilot" and rows.back().mode=="Parked","Read exported transition")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(trace._last_export))
