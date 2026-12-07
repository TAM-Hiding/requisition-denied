extends SceneTree
## Run with an isolated XDG_DATA_HOME. Optional RD023_MODE=baseline|off|language|voice|both.
## --write-movie includes the real mixer output from the probe and machinery.
var facility: Node3D
var probe: AuroraProbe
var actor: OtisController
var observer: Camera3D
var chapter_label: Label
var chapter := "Initialization"
var report := {"phases": {}, "lines": [], "checks": {}, "decisions": []}
var mode := OS.get_environment("RD023_MODE")
var metrics_path := OS.get_environment("RD023_METRICS")
var is_recording := OS.get_cmdline_user_args().has("--film")
var focus_joint := OS.get_cmdline_user_args().has("--fresh-joint")
var drive_workers := OS.get_cmdline_user_args().has("--driving-workers")
var chassis_body: RigidBody3D
var inference_drive_samples := 0
var synth_drive_samples := 0
var last_frame := 0
var first_tick := 0
var measured := false
var shot: Node3D
var shot_offset := Vector3.ZERO
var shot_look := Vector3.ZERO
var cognition: Node
var pending_frames := 0
var played_frames := 0
var last_decision := ""
var frame_intervals := {}
var physics_costs := {}
var receipt := ""
var pending_save_attempted := false
var pre_save_records: Array = []

func _initialize() -> void:
	run.call_deferred()

func ticks(amount: int) -> void:
	for i in amount:
		await physics_frame

func result(label: String, ok: bool) -> void:
	report.checks[label] = ok
	if not ok:
		push_error("RD023 trial: "+label)

func on_render() -> void:
	var now := Time.get_ticks_usec()
	if measured and last_frame > 0:
		frame_intervals[chapter].append((now-last_frame)*0.001)
		physics_costs[chapter].append(1000.0*Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
	last_frame = now
	if is_instance_valid(shot) and is_instance_valid(observer):
		observer.global_position = shot.global_position + shot_offset
		observer.look_at(shot.global_position + shot_look)
	if is_instance_valid(cognition):
		if is_instance_valid(chassis_body) and chassis_body.linear_velocity.slide(Vector3.UP).length()>.08:
			if cognition.generation.active(): inference_drive_samples += 1
			if cognition.synthesis.active(): synth_drive_samples += 1
		if not cognition.get("pending_observation").is_empty():
			pending_frames += 1
			if not pending_save_attempted:
				pending_save_attempted = true
				var checkpoint := WorldPersistence.save(facility,"user://rd023_pending_checkpoint.json")
				report["save_during_inference"] = {"ok":checkpoint.ok,"ms":checkpoint.get("ms",0),"error":checkpoint.get("error","")}
		var player: AudioStreamPlayer3D = cognition.get("player")
		if is_instance_valid(player) and player.playing: played_frames += 1
		var decision := str(cognition.get("last_decision"))
		if is_recording and is_instance_valid(player) and player.playing and decision.begins_with("generated"):
			observer.global_position = probe.global_position + Vector3(1.1,.26,1.3)
			observer.look_at(probe.global_position)
		if decision != last_decision:
			if report.decisions.size() < 96: report.decisions.append([chapter,decision])
			last_decision = decision

func phase(title: String, subject: Node3D, offset: Vector3, look := Vector3.ZERO) -> void:
	chapter = title
	if not report.has("timeline"): report["timeline"] = []
	report.timeline.append({"phase":title, "at_s":float(Engine.get_physics_frames()-first_tick)/60.0})
	frame_intervals[chapter] = []
	physics_costs[chapter] = []
	last_frame = 0
	chapter_label.text = title
	shot = subject
	shot_offset = offset
	shot_look = look
	observer.make_current()
	if is_instance_valid(subject):
		observer.global_position = subject.global_position + offset
		observer.look_at(subject.global_position + look)

func bind_world() -> void:
	probe = facility.get("aurora")
	probe.rng.seed = 23
	actor = facility.get_node("Otis")
	if "cognition" in probe:
		cognition = probe.get("cognition")
	var configuration: Dictionary = actor.placement.mechanical_settings.values
	if configuration.has("aurora"):
		var cfg: Dictionary = configuration.aurora
		cfg.enhanced = mode in ["language","both"] and not (focus_joint or drive_workers)
		cfg.voice = mode in ["voice","both"]
		cfg.subtitles = true
		cfg.profile = OS.get_environment("RD023_PROFILE") if OS.has_environment("RD023_PROFILE") else "small"
		cfg.voice_profile = OS.get_environment("RD023_VOICE") if OS.has_environment("RD023_VOICE") else "ljspeech"
		# Exhibition cadence accelerates opportunities only. Production decisions,
		# visibility, repetition, relevance and schema validation still apply.
		cfg.minimum_interval = 10
		cfg.opportunity_percent = 100
	if is_instance_valid(cognition):
		var perception: Node = cognition.get("perception")
		perception.connect("opportunity",func(event: Dictionary) -> void:
			if not report.has("observations"): report["observations"] = []
			report.observations.append({"phase":chapter,"category":event.category,"facts":event.facts,"entity":event.entity_id,"activity":event.activity,"source":event.source})
		)
	probe.transmission.connect(func(line: String) -> void:
		report.lines.append({"phase":chapter,"text":line,"at_s":float(Engine.get_physics_frames()-first_tick)/60.0,"age_s":snappedf(probe.age,0.01)})
	)
	observer = Camera3D.new()
	observer.fov = 61
	facility.add_child(observer)
	observer.make_current()

func show_label() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	root.add_child(layer)
	chapter_label = Label.new()
	chapter_label.position = Vector2(18,56)
	chapter_label.add_theme_color_override("font_color",Color("#f2ddac"))
	chapter_label.add_theme_constant_override("outline_size",5)
	chapter_label.add_theme_font_size_override("font_size",22)
	layer.add_child(chapter_label)
	chapter_label.visible = is_recording

func run() -> void:
	first_tick = Engine.get_physics_frames()
	if mode.is_empty(): mode = "off"
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.set("chassis_seed",23)
	facility.set("enter_at_hall",true)
	root.add_child(facility)
	current_scene = facility
	while not facility.get("world_ready"): await physics_frame
	bind_world()
	show_label()
	process_frame.connect(on_render)
	phase("Bench inspection",probe,Vector3(0.92,0.28,1.0))
	await ticks(50)
	measured = true
	var start := probe.global_position
	await ticks(125)
	report["independent_displacement_m"] = probe.global_position.distance_to(start)
	result("Independent three-dimensional flight",probe.global_position.distance_to(start)>0.03)
	var supply: ScrapSupply = facility.get("scrap_supply")
	var wheel: InteractableObject = supply.dispense_vehicle(5)
	result("Physical module dispatched",is_instance_valid(wheel))
	if not is_instance_valid(wheel): finish(); return
	phase("Wheel delivery",wheel,Vector3(1.35,0.77,1.7))
	actor.global_position = wheel.global_position + Vector3(0,.04,1.8)
	actor.global_position.y = .04
	probe.command(&"follow_me")
	await ticks(95)
	var rig: Dictionary = VehicleReference.build(supply)
	result("Build a 13-part bolted vehicle",rig.ok)
	if not rig.ok: finish(); return
	var cluster: VehicleModule = rig.cluster
	var seat: VehicleModule = rig.seat
	phase("Frame and workpiece",seat,Vector3(1.85,1.05,2.5),Vector3(0,.2,0))
	actor.global_position = seat.global_position + Vector3(1.25,0,.7)
	actor.global_position.y = .04
	actor.camera.look_at(seat.global_position)
	await ticks(120)
	var force: FasteningSystem = facility.get("fastening")
	var center := seat.to_global(Vector3(0,.52,.1935))
	var normal := seat.global_basis.z.normalized()
	var reinforcement: InteractableObject
	for row: Dictionary in supply.catalog:
		if row.recipe == "flat_bar_320mm":
			var pose := Transform3D(seat.global_basis*Basis(Vector3.RIGHT,PI/2)*Basis(Vector3.UP,PI/2),center+normal*float(row.size.y)*.5)
			reinforcement = supply.create_article(row,supply.next_id,pose)
			break
	force.sync_body_transform(reinforcement)
	var bolt := force.create_round(FasteningTool.GRADES[1])
	if (focus_joint or drive_workers) and is_instance_valid(cognition):
		# This additional take gives the verified seating event its own window.
		# All earlier fabrication and sights are real and stay in memory.
		cognition.options().enhanced = true
		probe.speech_at = 0
	var issue := force.install(bolt,reinforcement.global_position+normal*.055,-normal,.20)
	result("Install a reinforcement bolt on the seat frame",issue.is_empty() and force.between(reinforcement,seat)!=null)
	if focus_joint and is_instance_valid(cognition):
		var until := Time.get_ticks_msec()+42000
		while (not cognition.pending_observation.is_empty() or cognition.synthesis.active()) and Time.get_ticks_msec()<until:
			await physics_frame
		for i in 60*30:
			if not cognition.player.playing: break
			await physics_frame
		await ticks(12)
		report["last_generation_ms"] = cognition.last_generation_ms
		report["last_synthesis_ms"] = cognition.last_synthesis_ms
		finish()
		return
	await ticks(1 if drive_workers else 92)
	var operation: VehicleOperation = facility.get("vehicle_operation")
	var body := force.physics_root(cluster) as RigidBody3D
	chassis_body = body
	var start_cart := body.global_position
	phase("Occupied drive",seat,Vector3(-1.7,1.1,2.4),Vector3(0,.3,0))
	actor.global_position = seat.global_position+Vector3(1.0,0,.1)
	actor.global_position.y = .03
	actor.camera.look_at(seat.to_global(Vector3(0,.36,0)))
	issue = operation.mount(seat)
	observer.make_current()
	result("Mount physical seat",issue.is_empty() and actor.vehicle_seated)
	if actor.vehicle_seated:
		key(KEY_W,true)
		await ticks(74)
		key(KEY_W,false)
		key(KEY_SPACE,true)
		await ticks(108)
		key(KEY_SPACE,false)
		issue = operation.dismount()
		observer.make_current()
		result("Dismount after braking",issue.is_empty())
	report["driven_m"] = body.global_position.distance_to(start_cart)
	result("W drives through wheel contacts",report.driven_m>.2)
	phase("Unoccupied vehicle assignment",seat,Vector3(-1.75,1.15,2.65))
	start_cart = body.global_position
	operation.assign(cluster,"go",start_cart+Vector3(1.4,0,.5))
	if drive_workers:
		probe.command(&"return_to_me")
	await ticks(110)
	operation.select_parking(cluster,true)
	await ticks(80)
	report["autonomous_m"] = body.global_position.distance_to(start_cart)
	result("Unoccupied carrier moves",report.autonomous_m>.09)
	phase("Repeated joint load",seat,Vector3(1.3,.85,1.75),Vector3(0,.25,0))
	var failures_before := force.failed.size()
	probe.speech_at = 0
	for attempt in 3:
		center = seat.to_global(Vector3(0,.52,.1935))
		normal = seat.global_basis.z.normalized()
		if attempt:
			reinforcement.global_transform.basis = seat.global_basis*Basis(Vector3.RIGHT,PI/2)*Basis(Vector3.UP,PI/2)
			reinforcement.global_position = center + normal*.006
			reinforcement.linear_velocity = Vector3.ZERO
			reinforcement.angular_velocity = Vector3.ZERO
			force.sync_body_transform(reinforcement)
			var next := force.create_round(FasteningTool.GRADES[1])
			issue = force.install(next,reinforcement.global_position+normal*.055,-normal,.20)
			result("Refasten between load cycles %d"%attempt,issue.is_empty())
		force.apply_structural_load(reinforcement,reinforcement.global_position,Vector3.RIGHT*250000,false,seat)
		await ticks(52)
	report["physical_breaks"] = force.failed.size()-failures_before
	result("Three real joint failures",report.physical_breaks==3)
	var crane: BridgeCrane = facility.get("overhead_crane")
	phase("OC-01 bridge and hoist",crane.hook,Vector3(2.1,.55,2.15),Vector3(0,.4,0))
	var hook_start := crane.hook.global_position
	crane.set_controls(.62,.66,false)
	crane.adjust_hook_steps(4,false)
	await ticks(90)
	crane.clear_controls()
	await ticks(70)
	report["hook_displacement_m"] = crane.hook.global_position.distance_to(hook_start)
	result("Crane moves during observation",report.hook_displacement_m>.25)
	# The camera take lets a witnessed event finish before a Wait command, which
	# normally preempts it. Frame-time comparisons retain identical tick counts.
	if is_recording and is_instance_valid(cognition):
		var until := Time.get_ticks_msec()+16000
		while (not cognition.pending_observation.is_empty() or cognition.synthesis.active() or cognition.player.playing) and Time.get_ticks_msec()<until:
			await physics_frame
	probe.command(&"wait_here")
	phase("Wait and observe",probe,Vector3(1.05,.28,1.15))
	await ticks(160)
	var count: int = report.lines.size()
	await ticks(300)
	report["quiet_interval_s"] = 5
	result("Assigned station and uninterrupted five-second silence",probe.waiting and report.lines.size()==count)
	phase("Save and Continue",probe,Vector3(.8,.15,1.1))
	receipt = "user://rd023_trial_checkpoint.json"
	if is_instance_valid(cognition):
		pre_save_records = cognition.perception.persistent_state().records
		report["prior_memory"] = pre_save_records.duplicate(true)
	var written := WorldPersistence.save(facility,receipt)
	report["checkpoint_ms"] = written.get("ms",0)
	if is_instance_valid(cognition):
		report["last_generation_ms"] = cognition.get("last_generation_ms")
		report["last_synthesis_ms"] = cognition.get("last_synthesis_ms")
	result("Publish actual world checkpoint",written.ok)
	if written.ok:
		var candidate := WorldPersistence.load_candidate(receipt)
		result("On-disk checkpoint validates",candidate.ok)
		if candidate.ok:
			report["saved_aurora_fields"] = candidate.data.environment.get("aurora",{}).keys()
			report["saved_records"] = candidate.data.entities.records.size()
			measured = false
			shot = null
			facility.queue_free()
			await ticks(3)
			facility = preload("res://scenes/facility.tscn").instantiate()
			facility.set("pending_world",candidate.data)
			root.add_child(facility)
			current_scene = facility
			for tick in 240:
				if facility.get("world_ready"): break
				await physics_frame
			result("Continue restores the reconstructed world",facility.get("world_ready"))
			bind_world()
			phase("Restored station",probe,Vector3(1.1,.22,1.35))
			measured = true
			result("Wait assignment restored",probe.waiting)
			if is_instance_valid(cognition):
				var restored: Array = cognition.perception.persistent_state().records
				report["restored_memory"] = restored.duplicate(true)
				var matched := 0
				for previous: Dictionary in pre_save_records:
					for now: Dictionary in restored:
						if previous.kind==now.kind and previous.entity==now.entity and int(now.count)>=int(previous.count): matched+=1; break
				chapter_label.text = "Continue  ·  %d witnessed facts retained"%matched
				result("World-specific witnessed facts restored",matched==pre_save_records.size() and matched>0)
			await ticks(130)
			probe.command(&"resume_independent_activity")
			result("Independent activity resumes",not probe.waiting and not probe.following)
	finish()

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	root.push_input(event,true)

func distribution(values: Array) -> Array:
	if values.is_empty(): return []
	values.sort()
	return [values.size(),snappedf(values[values.size()/2],.01),snappedf(values[mini(values.size()-1,int(values.size()*.95))],.01)]

func finish() -> void:
	measured = false
	if process_frame.is_connected(on_render): process_frame.disconnect(on_render)
	var all_frames := []
	var all_physics := []
	for key: String in frame_intervals:
		all_frames.append_array(frame_intervals[key])
		all_physics.append_array(physics_costs[key])
		report.phases[key] = {"frame_ms":distribution(frame_intervals[key]),"physics_ms":distribution(physics_costs[key])}
	report["frame_ms"] = distribution(all_frames)
	report["physics_ms"] = distribution(all_physics)
	if drive_workers:
		report["inference_during_wheel_travel"] = inference_drive_samples
		report["synthesis_during_wheel_travel"] = synth_drive_samples
		result("Wheel travel continues during both kinds of worker",inference_drive_samples>0 and synth_drive_samples>0)
	report["pending_render_frames"] = pending_frames
	report["speaking_render_frames"] = played_frames
	report["mode"] = mode
	report["renderer"] = RenderingServer.get_video_adapter_name()
	if not metrics_path.is_empty():
		var out := FileAccess.open(metrics_path,FileAccess.WRITE)
		out.store_string(JSON.stringify(report,"  "))
		out.close()
	print("RD023 TRIAL ",JSON.stringify(report))
	var failed: bool = report.checks.values().has(false)
	facility.queue_free()
	await process_frame
	quit(int(failed))
