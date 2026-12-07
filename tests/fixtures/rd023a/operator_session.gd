extends SceneTree
## Repeatable field sessions use normal production scheduling and real local jobs.
## Setup positions visible subjects. Flight and all subsequent physics run normally.
var world: Node3D
var probe: AuroraProbe
var actor: OtisController
var crane: BridgeCrane
var supply: ScrapSupply
var cam: Camera3D
var caption: Label
var scene_label := ""
var start := 0
var job_frames := 0
var working_crane_frames := 0
var samples := []
var next_sample := 0.0
var last_request := ""
var busy_since_us := 0
var last_frame_us := 0
var wall_start := 0
var jobs := []
var last_decision := ""
var last_target := ""
var shots := []
var lines := []
var requests := []
var opportunities := []
var decisions := []
var targets := []
var checks := {}
var scenario := OS.get_environment("RD023A_SCENE")
var film := OS.has_environment("RD023A_FILM")
var stage_target: Node3D
var camera_offset := Vector3(2,1.2,2.4)
var cart := {}
var parked := Vector3.ZERO
var camera_moves := 0

func _initialize() -> void:
	run.call_deferred()

func elapsed() -> float:
	return (Engine.get_physics_frames() - start) / 60.0

func until(seconds: float) -> void:
	while elapsed() < seconds:
		await physics_frame

func inspect_frame() -> void:
	var mind := probe.cognition
	if not mind.pending_observation.is_empty():
		job_frames += 1
		if absf(crane.bridge.velocity) + absf(crane.trolley.velocity) > .15:
			working_crane_frames += 1
		var id := String(mind.pending_observation.observation_id)
		if last_request != id:
			busy_since_us = Time.get_ticks_usec()
			jobs.append({"kind":mind.pending_observation.category,"sim_start":elapsed()})
			requests.append([elapsed(),mind.pending_observation.category,id])
			last_request = id
	elif busy_since_us > 0:
		jobs.back()["wall_seconds"] = snappedf((Time.get_ticks_usec()-busy_since_us)/1000000.0,.01)
		jobs.back()["sim_seconds"] = snappedf(elapsed()-float(jobs.back().sim_start),.01)
		busy_since_us = 0
	if mind.last_decision != last_decision:
		last_decision = mind.last_decision
		decisions.append([elapsed(),last_decision])
	if probe.target_name != last_target:
		last_target = probe.target_name
		targets.append([elapsed(),last_target])
	if cart.get("ok") and elapsed() >= next_sample:
		next_sample = elapsed()+.48
		var cluster: VehicleModule = cart.cluster
		var body := cluster.assembly_root() as RigidBody3D
		samples.append([snappedf(elapsed(),.1),snappedf(body.linear_velocity.length(),.01),
			snappedf(cluster.global_position.distance_to(probe.global_position),.01),
			probe.target_name,snappedf(probe.global_position.y,.01),mind.player.playing])
	if film and is_instance_valid(stage_target):
		var target := stage_target.global_position
		if scenario == "cart_capture":
			target = stage_target.global_position.lerp(probe.global_position,.40)
			cam.global_position = target + Vector3(-2.35,1.25,2.90)
		elif mind.player.playing:
			target = probe.global_position
			cam.global_position = target + Vector3(1.12,.26,1.28)
		else:
			cam.global_position = target + camera_offset
		cam.look_at(target)
		if scenario == "cart_capture" and probe.target_name == "moving cart":
			caption.text = "Aurora investigating the cart"
	# Headless fixed-rate stepping accelerates quiet intervals. During model,
	# synthesis and playback preserve at least wall-time duration per frame.
	if (mind.generation.active() or mind.synthesis.active() or mind.player.playing):
		var remainder := 100000 - (Time.get_ticks_usec() - last_frame_us)
		if remainder > 0: OS.delay_usec(remainder)
	last_frame_us = Time.get_ticks_usec()

func stage(title: String, subject: Node3D, offset := Vector3(2,1.2,2.4)) -> void:
	scene_label = title
	stage_target = subject
	camera_offset = offset
	caption.text = title
	shots.append([elapsed(),title])

func sight(point: Vector3, distance := 1.65) -> void:
	var pose := Transform3D(Basis.IDENTITY, point + Vector3(.65,.42,distance)).looking_at(point)
	probe.global_transform = pose
	probe.linear_velocity = Vector3.ZERO
	probe.angular_velocity = Vector3.ZERO
	world.fastening.sync_body_transform(probe)

func near_actor(point: Vector3) -> void:
	actor.global_position = Vector3(point.x+1.1,.04,point.z+1.45)
	actor.camera.look_at(point)

func session_cart_capture() -> void:
	cart = VehicleReference.build(supply)
	checks["Physical cart assembled"] = cart.ok
	if not cart.ok: return
	var cluster: VehicleModule = cart.cluster
	var chassis := cluster.assembly_root() as RigidBody3D
	stage("A newly fabricated vehicle",cluster)
	parked = chassis.global_position
	near_actor(cluster.global_position)
	sight(cluster.global_position,1.65)
	await until(5)
	# Give the observer a clear view at departure, then release the shot to physics.
	sight(cluster.global_position,1.45)
	world.vehicle_operation.assign(cluster,"go",parked + Vector3(-4.8,0,-3.1))
	stage("Autonomous cart departure",cluster)
	await until(6)
	sight(cluster.global_position,1.45)
	await until(18)
	checks["Physical cart travelled"] = chassis.global_position.distance_to(parked) > .2

func session_repair() -> void:
	var maintenance := crane.maintenance
	var panel := maintenance.access_panel
	var part := maintenance.component(&"hoist_motor")
	var relay := panel.get_node("hoist_motor") as MaintenanceAccessPoint
	stage("OC-01 service inspection",panel,Vector3(1.1,.24,2.0))
	var moments := [24,96,172] if scenario == "repair" else [5,36,68]
	for moment in moments:
		await until(moment-4)
		near_actor(panel.global_position)
		sight(panel.global_position)
		part.apply_damage(MaintenanceComponent.Condition.BROKEN,"Hoist motor test fault")
		stage("Inspecting hoist motor",panel,Vector3(.85,.26,1.74))
		if scenario == "repair_capture":
			actor.camera.look_at(relay.global_position)
			world.get_node("InteractionUI").open_menu(relay)
		await until(moment)
		sight(panel.global_position)
		near_actor(panel.global_position)
		actor.camera.look_at(relay.global_position)
		var ui := world.get_node("InteractionUI")
		if not ui.menu_open: ui.open_menu(relay)
		var key := InputEventKey.new()
		key.pressed = true
		key.physical_keycode = KEY_E
		if scenario == "repair_capture":
			# Dedicated demonstration, independent of the matched frequency sessions.
			probe.speech_at = 0
		ui._input(key)
		checks["Repair hoist motor %d" % moment] = not part.is_broken()
		stage("Hoist motor repaired",panel,Vector3(.85,.26,1.74))
		cam.make_current()
		await until(moment+(1 if scenario == "repair_capture" else 18))
		crane.set_controls(.5,.35,false)
		crane.adjust_hook_steps(2,false)
		stage("Crane returned to travel",crane.hook)
		await until(moment+(7 if scenario == "repair_capture" else 23))
		crane.clear_controls()
	await until(200 if scenario == "repair" else 84)

func session_shop() -> void:
	var pad := supply.industrial_delivery_hall.to_global(ScrapSupply.INDUSTRIAL_PAD)
	near_actor(pad)
	stage("Fabrication bench",probe,Vector3(1.2,.4,1.5))
	for moment in [20,39,61,81]:
		await until(moment)
		sight(pad)
		if moment == 20 or moment == 61:
			var slot := supply.vehicle_catalog.find_custom(func(row: Dictionary) -> bool: return row.kind == "wheel")
			var order := supply.request_delivery(slot,1,"single",true)
			checks["Wheel order %d" % moment] = order.ok
			if order.ok: stage("Dispensing a wheel",order.parts[0])
		else:
			var spot := pad + Vector3((moment-30)*.025,.38,.82)
			var plate := supply.catalog[16]
			var bottom := supply.create_article(plate,supply.next_id,Transform3D(Basis.IDENTITY,spot))
			var top := supply.create_article(plate,supply.next_id,Transform3D(Basis.IDENTITY,spot+Vector3.UP*plate.size.y))
			world.fastening.sync_body_transform(bottom)
			world.fastening.sync_body_transform(top)
			sight(top.global_position)
			var bolt: InstalledFastener = world.fastening.create_round(FasteningTool.GRADES[1])
			var issue: String = world.fastening.install(bolt,top.global_position+Vector3.UP*.15,Vector3.DOWN,.5)
			checks["Uni-Bolt installed %d" % moment] = issue.is_empty()
			stage("Joining the fabrication plates",top,Vector3(1.5,.83,1.6))
	await until(100)
	cart = VehicleReference.build(supply)
	checks["Physical cart assembled"] = cart.ok
	if not cart.ok: return
	var cluster: VehicleModule = cart.cluster
	var chassis := cluster.assembly_root() as RigidBody3D
	sight(cluster.global_position)
	near_actor(cluster.global_position)
	stage("Watching the newly fabricated cart",cluster)
	parked = chassis.global_position
	await until(128)
	sight(cluster.global_position)
	near_actor(cluster.global_position)
	world.vehicle_operation.assign(cluster,"go",parked+Vector3(-2.6,0,1.65))
	stage("Autonomous cart in motion",cluster,Vector3(1.9,1.35,2.8))
	await until(157)
	checks["Physical cart travelled"] = chassis.global_position.distance_to(parked) > .2
	stage("Quiet observation",probe,Vector3(1.5,.55,1.8))
	await until(185)

func session_explore() -> void:
	var bench: Node3D = world.equipment_bench
	near_actor(bench.global_position)
	stage("Equipment inspection",probe)
	for moment in [30,70,105,165,205]:
		await until(moment)
		var offset := Vector3(.44,0,.60) if moment in [30,105,205] else Vector3(2.2,0,.5)
		near_actor(bench.global_position+offset)
		camera_moves += 1
	await until(240)
	checks["Exploration stations visited"] = camera_moves == 5

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.set("chassis_seed",23)
	world.set("enter_at_hall",true)
	root.add_child(world)
	current_scene = world
	while not world.get("world_ready"): await physics_frame
	probe = world.get("aurora")
	actor = world.get_node("Otis")
	crane = world.get("overhead_crane")
	supply = world.get("scrap_supply")
	probe.rng.seed = 23
	crane.maintenance.random.seed = 23
	var cfg: Dictionary = probe.cognition.options()
	cfg.enhanced = true
	cfg.voice = true
	cfg.subtitles = true
	cfg.voice_profile = "ljspeech"
	if scenario == "repair_capture":
		cfg.minimum_interval = 10
		cfg.topic_cooldown = 30
		cfg.opportunity_percent = 100
	cam = Camera3D.new()
	world.add_child(cam)
	cam.make_current()
	var overlay := CanvasLayer.new()
	overlay.layer = 12
	root.add_child(overlay)
	caption = Label.new()
	caption.position = Vector2(20,60)
	caption.add_theme_font_size_override("font_size",24)
	caption.add_theme_constant_override("outline_size",5)
	overlay.add_child(caption)
	caption.visible = film
	start = Engine.get_physics_frames()
	wall_start = Time.get_ticks_usec()
	probe.cognition.perception.opportunity.connect(func(e: Dictionary) -> void:
		opportunities.append([elapsed(),e.category,e.source]))
	probe.transmission.connect(func(line: String) -> void:
		lines.append({"sec":elapsed(),"text":line,"audible":probe.cognition.player.playing,"decision":probe.cognition.last_decision}))
	process_frame.connect(inspect_frame)
	match scenario:
		"repair", "repair_capture": await session_repair()
		"cart_capture": await session_cart_capture()
		"shop": await session_shop()
		"explore": await session_explore()
		_: checks["Valid scenario"] = false
	var result := {}
	result["scenario"] = scenario
	result["crane_moving_while_generating_render_frames"] = working_crane_frames
	result["cart_samples"] = samples
	result["seconds"] = elapsed()
	result["wall_seconds"] = (Time.get_ticks_usec()-wall_start)/1000000.0
	result["jobs"] = jobs
	result["settings"] = cfg.duplicate()
	result["requests"] = requests
	result["opportunities"] = opportunities
	result["decisions"] = decisions
	result["lines"] = lines
	result["targets"] = targets
	result["shots"] = shots
	result["checks"] = checks
	result["pending_render_frames"] = job_frames
	if probe.cognition.get("counts") is Dictionary:
		result["counts"] = probe.cognition.get("counts").duplicate()
	if probe.cognition.perception.get("counts") is Dictionary:
		result["perception"] = probe.cognition.perception.get("counts").duplicate()
	if OS.has_environment("RD023A_KEEP_WORLD"):
		var saved := WorldPersistence.save(world,OS.get_environment("RD023A_KEEP_WORLD"))
		checks["World published"] = saved.ok
	var metrics := FileAccess.open(OS.get_environment("RD023A_METRICS"),FileAccess.WRITE)
	metrics.store_string(JSON.stringify(result,"  "))
	metrics.close()
	print("RD-023A ",scenario,", ",int(elapsed())," s, ",opportunities.size()," opportunities, ",requests.size()," requests, ",lines.size()," lines. ",checks)
	process_frame.disconnect(inspect_frame)
	world.queue_free()
	await process_frame
	quit(int(checks.values().has(false)))
