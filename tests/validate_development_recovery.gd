extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, title: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(title)

func button(menu: Control, title: String) -> Button:
	for node in menu.find_children("*", "Button", true, false):
		if node.text == title:
			return node
	return null

func check_competing_writer(path: String) -> void:
	# The reader identifies generation A before the other publisher replaces
	# the directory entry with B. Hashing the path in the worker would lose B.
	var generation_a := FileAccess.open(path, FileAccess.READ)
	var candidate := WorldPersistence.load_candidate(path)
	if not candidate.ok or generation_a == null:
		check(false, "Existing recovery readable for concurrent generation check")
		return
	var competing: Dictionary = candidate.data.duplicate(true)
	competing.connections.crane.impacts = 1 if competing.connections.crane.impacts != 1 else 2
	var issue := WorldSaveFile.publish(path, competing, FileAccess.get_sha256(path), false, WorldPersistence.validate)
	check(issue.is_empty(), "Competing publisher atomically replaces the recovery generation")
	var digest_b := FileAccess.get_sha256(path)
	var writer := Thread.new()
	if writer.start(WorldRecovery._publish.bind(path, generation_a, candidate.data)) != OK:
		check(false, "Start recovery writer using the pre-replacement descriptor")
		return
	var result: Dictionary = writer.wait_to_finish()
	check(result.issue.contains("Another save") and FileAccess.get_sha256(path) == digest_b,
		"Stale recovery writer rejects replacement and preserves the competing generation byte for byte")

func run() -> void:
	var path := "user://recovery-review-" + Crypto.new().generate_random_bytes(8).hex_encode() + ".json"
	var world := preload("res://scenes/facility.tscn").instantiate()
	world.world_save_path = path
	var historically_saved := WorldPersistence.load_candidate("res://tests/fixtures/rd019-world-v1.json")
	check(historically_saved.ok, "Historical complete workshop provides recovery benchmark")
	world.pending_world = historically_saved.data
	root.add_child(world)
	for tick in 120:
		await physics_frame
		if world.world_ready:
			break
	check(world.world_ready, "Historical world restored before capture")
	var recovery: WorldRecovery = world.recovery
	var settings: MechanicalInteractionSettings = world.get_node("Otis").placement.mechanical_settings
	check(not recovery.is_processing(), "Autosave defaults to disabled")
	var prefs := settings.values.duplicate(true)
	prefs.erase("recovery")
	check(settings.apply(prefs).is_empty() and settings.values.recovery.autosave_minutes == 5, "Older settings retain the five-minute opt-in default")
	prefs = settings.values.duplicate(true)
	prefs.recovery.autosave_minutes = 0
	check(not settings.apply(prefs).is_empty(), "Invalid recovery interval rejected")
	prefs.recovery = {"autosave_enabled":true,"autosave_minutes":1}
	check(settings.apply(prefs).is_empty() and recovery.is_processing(), "Enabling recovery starts its timer")
	check(WorldPersistence.save(world, path).ok and WorldPersistence.save(world, path).ok, "Two manual generations initialized")
	var manual := FileAccess.get_sha256(path)
	var backup := FileAccess.get_sha256(path + ".bak")
	world.get_node("Otis").equipment.placing = true
	recovery._process(61.0)
	check(not recovery._writer.is_started() and recovery._remaining == 5.0, "Unsafe placement defers without touching a file")
	world.get_node("Otis").equipment.placing = false
	world.plant[&"coolant"].restore_command(true)
	recovery._process(5.1)
	check(recovery._writer.is_started(), "Deferred recovery retries")
	world.plant[&"coolant"].restore_command(false)
	for frame in 350:
		if not recovery._writer.is_started():
			break
		await create_timer(0.02).timeout
	var candidate := WorldPersistence.load_candidate(path + WorldRecovery.SUFFIX)
	check(candidate.ok and candidate.data.machinery.plant.coolant, "Worker published the independent snapshot, even when live plant state changed")
	check(manual == FileAccess.get_sha256(path) and backup == FileAccess.get_sha256(path + ".bak"), "Neither manual generation changed")
	print("RECOVERY PROFILE main_capture_us=%d worker_publication_us=%d entities=%d" % [
		recovery.capture_usec, recovery.publication_usec, candidate.data.entities.records.size() if candidate.ok else 0])
	var captures: Array[int] = [recovery.capture_usec]
	var publications: Array[int] = [recovery.publication_usec]
	world.plant[&"coolant"].restore_command(true)
	for run_index in 6:
		recovery._process(61.0)
		for tick in 350:
			if not recovery._writer.is_started():
				break
			await create_timer(0.02).timeout
		check(not recovery._writer.is_started() and recovery.status.contains("UTC"), "Repeated independent publication %d" % run_index)
		captures.append(recovery.capture_usec)
		publications.append(recovery.publication_usec)
	captures.sort()
	publications.sort()
	print("RECOVERY SAMPLE n=7 capture_us_median=%d max=%d worker_us_median=%d max=%d" % [
		captures[3], captures[6], publications[3], publications[6]])
	check_competing_writer(path + WorldRecovery.SUFFIX)
	var recovery_hash := FileAccess.get_sha256(path + WorldRecovery.SUFFIX)
	var actor: OtisController = world.get_node("Otis")
	var position := actor.position
	actor.position = Vector3(1000,1,1000)
	recovery._process(61)
	check(not recovery._writer.is_started() and recovery._remaining == 60, "Persistent capture rejection waits a full interval")
	check(recovery_hash == FileAccess.get_sha256(path + WorldRecovery.SUFFIX), "Rejected recovery preserves previous valid recovery")
	actor.position = position
	prefs.recovery.autosave_enabled = false
	check(settings.apply(prefs).is_empty() and not recovery.is_processing(), "Disabling autosave stops timer")
	world.free()
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	menu.save_path = path
	root.add_child(menu)
	current_scene = menu
	var recover := button(menu, "Recover development autosave")
	check(menu.status.text.contains("Development recovery available") and recover != null and button(menu,"Continue saved world") != null, "Manual and recovery are explicitly selectable with timestamp, relative age and room")
	if recover:
		recover.pressed.emit()
		for tick in 45:
			await physics_frame
			if current_scene != menu:
				break
		check(current_scene != menu and current_scene.world_ready and current_scene.plant[&"coolant"].commanded, "Menu restores chosen recovery into a fresh Facility")
		check(current_scene.world_save_path == path and manual == FileAccess.get_sha256(path), "Loading recovery leaves the manual checkpoint intact")
	# Continue completes during a physics tick. In a graphical run the new
	# world needs one completed draw before this fixture tears it down.
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	current_scene.queue_free()
	await process_frame
	await process_frame
	for suffix in ["", ".bak", ".lock", WorldRecovery.SUFFIX, WorldRecovery.SUFFIX + ".lock"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	print("RD-021 development recovery: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
