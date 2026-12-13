extends SceneTree
## Two distinct full Facility files in one user directory, including an in-flight job.
var checks := 0
var failures := 0
const FIRST := "user://rd023a-world-a.json"
const SECOND := "user://rd023a-world-b.json"

func _initialize() -> void:
	run.call_deferred()

func check(result: bool, label: String) -> void:
	checks += 1
	if not result:
		failures += 1
		push_error(label)

func world() -> Node3D:
	var scene := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.world_ready:
		await physics_frame
	return scene

func run() -> void:
	var first := await world()
	await physics_frame
	await physics_frame
	var probe: AuroraProbe = first.aurora
	var mind := probe.cognition
	var cfg := mind.options()
	cfg.enhanced = true
	cfg.subtitles = true
	cfg.voice = false
	cfg.opportunity_percent = 100
	probe.actor.global_position = probe.global_position + Vector3.RIGHT
	probe.speech_at = 0
	mind._next_thought_at = 0
	mind.perception._record("maintenance_complete", "@crane", "seen", probe.room(probe.global_position))
	check(mind.generation.active() and not mind.pending_observation.is_empty(), "First world has a submitted inference")
	var first_save := WorldPersistence.save(first, FIRST)
	check(first_save.ok, "Save during submitted inference")
	first.queue_free()
	await process_frame
	var second := await world()
	await physics_frame
	await physics_frame
	var other: AuroraCognition = second.aurora.cognition
	check(other.recent.is_empty() and other.perception.memories.is_empty() and not other.generation.active(), "Second new world has no inherited speech, observations or jobs")
	other.perception._record("mechanical_noise", "", "heard", second.aurora.room(second.aurora.global_position))
	check(WorldPersistence.save(second, SECOND).ok, "Save a different observation in the same user directory")
	second.queue_free()
	await process_frame
	for path: String in [FIRST, SECOND]:
		var restored := await world()
		var saved := WorldPersistence.load_candidate(path)
		check(saved.ok and WorldPersistence.restore(restored, saved.data).is_empty(), "Load complete Facility " + path)
		var restored_mind: AuroraCognition = restored.aurora.cognition
		var categories: Array = restored_mind.perception.memories.map(func(entry: Dictionary): return entry.kind)
		var expected := "maintenance_complete" if path == FIRST else "mechanical_noise"
		var foreign := "mechanical_noise" if path == FIRST else "maintenance_complete"
		check(expected in categories and foreign not in categories, "Memories follow their own checkpoint")
		check(restored_mind.pending_observation.is_empty() and not restored_mind.generation.active() and not restored_mind.synthesis.active() and not restored_mind.player.playing, "Restore never resumes a speech or inference job")
		restored.queue_free()
		await process_frame
	print("Cognitive world boundaries: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
