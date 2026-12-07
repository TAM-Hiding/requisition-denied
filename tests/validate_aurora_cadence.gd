extends SceneTree
## Scheduler and physical-attention boundaries. The independently replayed
## gameplay sessions exercise generation and playback on real elapsed time.
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(label)

func run() -> void:
	var world := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready:
		await physics_frame
	var probe: AuroraProbe = world.aurora
	var mind := probe.cognition
	var sense := mind.perception
	sense.opportunity.disconnect(mind.request_observation)
	probe.actor.global_position = probe.global_position + Vector3.RIGHT
	var cfg := mind.options()
	cfg.enhanced = true
	cfg.voice = false
	cfg.subtitles = true
	cfg.opportunity_percent = 55
	var chances: Array[float] = []
	var scales: Array[float] = []
	for mode: String in ["quiet", "normal", "talkative"]:
		cfg.frequency = mode
		chances.append(mind._chance({"significance":3}))
		scales.append(mind._interval_scale())
		check(mind._chance({"significance":1}) < chances.back() and chances.back() < 100, "Major event gets attention while silence remains available in " + mode)
	check(chances[0] < chances[1] and chances[1] < chances[2], "Frequency controls order the probability of attending")
	check(scales[0] > scales[1] and scales[1] > scales[2], "Frequency controls order the minimum presentation spacing")
	cfg.frequency = "normal"
	cfg.opportunity_percent = 0
	check(mind._chance({"significance":3}) == 0, "Explicit zero opportunity stays silent")
	cfg.opportunity_percent = 100
	probe.rng.seed = 23
	var room := probe.room(probe.global_position)
	sense._record("maintenance_complete", "@crane", "seen", room)
	var repair_id: String = sense.recent.back().observation_id
	sense.clock += AuroraPerception.RELEVANCE_WINDOW + 1.0
	check(sense.is_relevant(repair_id), "A directly observed completed repair can outlast the short motion window")
	sense.clock += 2
	sense._record("crane_failure", "@crane", "seen", room)
	var failure: Dictionary = sense.recent.back()
	check(not sense.is_relevant(repair_id), "A later disturbance supersedes the older service result immediately")
	check("I previously observed maintenance at this crane." in failure.facts, "Crane disturbance recalls actually witnessed maintenance")
	sense._record("maintenance_complete", "@crane", "seen", room)
	check("I previously observed a disturbance at this crane." in sense.recent.back().facts, "Repair can refer to a previously witnessed disturbance")
	var opportunities := int(sense.counts.opportunities)
	for i in 5:
		sense.clock += 2
		sense._record("crane_failure", "@crane", "seen", room)
	check(sense.counts.opportunities == opportunities + 2, "Rapid repeat disturbance strengthens memory without six chances to speak")
	sense.clock += 31
	sense._record("crane_failure", "@crane", "seen", room)
	check(sense.counts.opportunities == opportunities + 3, "A renewed major disturbance after a quiet period can earn attention")
	mind._last_context_age = probe.age
	mind._rejected(failure, "unsupported")
	check(mind.recent.is_empty() and mind.counts.fallback == 0, "A single rejected result amid prior activity can stay silent")
	mind._rejected(failure, "unsupported")
	check(mind.recent.size() == 1 and mind.counts.fallback == 1, "Repeatedly rejected directly witnessed disturbance earns grounded fallback")
	var first: String = mind.recent.back().text
	mind._fallback(failure)
	check(mind.recent.back().text != first, "Repeated fallback varies against the committed presentation history")
	mind._remember_topic("investigation")
	mind._remember_topic("crane_failure")
	check(mind._topic_until.investigation > mind._topic_until.crane_failure, "Repeated scenery loses priority relative to significant failures")
	mind._ambient_until = probe.age + 130
	var saved := mind.persistent_state()
	check(AuroraCognition.valid_state(saved), "Current world dialogue state validates")
	var legacy := saved.duplicate(true)
	legacy.erase("ambient")
	check(AuroraCognition.valid_state(legacy), "Predecessor state without ambient spacing validates")
	mind.restore_state(saved)
	check(absf(mind._ambient_until - probe.age - 130) < 0.001 and mind.counts.presented == 0, "Continue retains ambient spacing while new-session counters reset")
	sense._record("crane_failure", "@crane", "seen", room)
	mind.restore_state({})
	sense._record("crane_failure", "@crane", "seen", room)
	check("I previously observed maintenance at this crane." not in sense.recent.back().facts, "A fresh world cannot recall another world's crane history")
	# A timeout can coincide with stale evidence. Both should be counted,
	# without converting a late failure receipt to a fallback.
	mind.pending_observation = sense.recent.back().duplicate(true)
	sense.clock += AuroraPerception.CRANE_HISTORY_WINDOW + 1
	mind.generation.timed_out = true
	mind._finish_generation()
	check(mind.counts.timeout == 1 and mind.counts.stale == 1 and mind.recent.is_empty(),
		"Expired evidence and a worker timeout are independently visible; neither speaks")
	mind.restore_state({})
	sense._record("wheel_dispensed", "", "seen", room)
	sense.clock += 18
	sense._record("fastener_installed", "", "seen", room)
	check(sense.recent.back().significance == 3, "A newly joined workpiece gains significance after a directly witnessed wheel delivery")
	sense.clock += 2
	sense._record("fastener_installed", "", "seen", room)
	check(sense.recent.back().significance == 1, "Repetitive fastening of the same object keeps ordinary priority")
	sense._record("investigation", "", "seen", room)
	probe.speech_at = 0
	mind.request_observation(sense.recent.back())
	check(mind.counts.attention == 1 and mind.counts.submitted == 0, "A nearby equipment inspection yields to witnessed work")
	sense.clock += 25
	check(not sense.recently_saw(["fastener_installed"], room, 24), "The temporary fabrication preference expires")
	await cart_attention(world, probe, sense)
	world.queue_free()
	await process_frame
	print("RD-023A contextual cadence and curiosity: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func cart_attention(world: Node3D, probe: AuroraProbe, sense: AuroraPerception) -> void:
	var cart := VehicleReference.build(world.scrap_supply)
	check(cart.ok, "Commission an ordinary cart through the reference builder")
	if not cart.ok:
		return
	world.vehicle_drive.refresh()
	var cluster: VehicleModule = cart.cluster
	var chassis := cluster.assembly_root() as RigidBody3D
	var outside := cluster.global_position + Vector3(1.7, 1.2, -1.8)
	probe.global_transform = Transform3D(Basis.IDENTITY, outside).looking_at(cluster.global_position)
	world.fastening.sync_body_transform(probe)
	await physics_frame
	probe.age += 20
	probe.waiting = false
	probe.following = false
	probe.interest_priority = 0
	probe.cart_interest_after = 0
	var tipped: Array[Basis] = []
	for wheel: VehicleModule in cart.wheels:
		tipped.append(wheel.global_basis)
		wheel.global_basis = Basis(Vector3.FORWARD, PI) * wheel.global_basis
	sense._sample_vehicles()
	check(sense.recent.back().category == "vehicle_overturned", "A visible tipped cart produces a witnessed orientation record")
	for i in cart.wheels.size():
		cart.wheels[i].global_basis = tipped[i]
	chassis.linear_velocity = Vector3.RIGHT * 0.8
	sense.clock += 2
	sense._sample_vehicles()
	check(sense.recent.back().category == "vehicle_moving" and "I previously observed this chassis tipped over. It is upright now." in sense.recent.back().facts,
		"Actual wheel orientations support recall of this assembly's recovery")
	check(probe.behavior == "Investigate" and probe.target_name == "moving cart", "Visible newly moving cart recruits temporary independent attention")
	check(sense._cart_interest_until <= probe.age + 9 and probe.desired_position.y >= 1.1499 and probe.desired_position.y <= 2.8001,
		"Brief pursuit uses the ordinary height-limited investigation goal")
	check(not probe.consider_seen_cart(cluster.global_position), "A second moving target cannot restart attention immediately")
	probe.command(&"wait_here")
	probe.age += 45
	check(not probe.consider_seen_cart(cluster.global_position) and probe.waiting, "An explicit wait assignment outranks even a novel vehicle")
