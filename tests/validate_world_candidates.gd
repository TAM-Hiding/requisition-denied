extends SceneTree
## Exercise the same on-disk validator used by the menu. Re-sign each malformed
## graph so semantic cases reach domain validation after passing the checksum.
var checks := 0
var failures := 0
var path := ""
var fixture: Dictionary

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func write_text(destination: String, data: String) -> void:
	var file := FileAccess.open(destination, FileAccess.WRITE)
	file.store_string(data)
	file.close()

func rejected(data: Dictionary, label: String) -> void:
	write_text(path + ".candidate", WorldSaveFile.encode(data))
	var result := WorldPersistence.load_candidate(path + ".candidate")
	check(not result.ok and not String(result.get("error", "")).is_empty() and not String(result.error).contains("integrity"), label)

func run() -> void:
	path = "user://world-review-" + Crypto.new().generate_random_bytes(8).hex_encode() + ".json"
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	for tick in 12:
		await physics_frame
	var first := WorldPersistence.save(facility, path)
	check(first.ok, "Publish complete first world: " + str(first.get("error", "")))
	if first.ok:
		fixture = first.data
		run_mutations()
		check(WorldPersistence.save(facility, path).ok, "Publish second revision")
		var prior := FileAccess.get_sha256(path)
		var backup := FileAccess.get_sha256(path + ".bak")
		var bad := fixture.duplicate(true)
		bad.version = 99
		var issue := WorldSaveFile.publish(path, bad, prior, true, WorldPersistence.validate)
		check(not issue.is_empty() and FileAccess.get_sha256(path) == prior and FileAccess.get_sha256(path + ".bak") == backup, "Rejected temporary write leaves primary and backup byte-identical")
		var gauge: InteractableObject = facility.equipment_bench.registry[&"RD016-GAUGE"]
		var original_id := gauge.definition.object_id
		gauge.definition.object_id = &"RD016-WRENCH"
		var dupe := WorldPersistence.save(facility, path)
		gauge.definition.object_id = original_id
		check(not dupe.ok and FileAccess.get_sha256(path) == prior and FileAccess.get_sha256(path + ".bak") == backup, "Conflicting live entity identity cannot replace a usable checkpoint")
		write_text(path, "{")
		check(not WorldPersistence.load_candidate(path).ok and WorldPersistence.load_candidate(path + ".bak").ok, "Truncated latest retains independently valid recovery candidate")
	for suffix in ["", ".bak", ".candidate", ".lock"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	facility.queue_free()
	await process_frame
	print("RD-019 independent world candidates: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func run_mutations() -> void:
	var changed := fixture.duplicate(true)
	changed.version = WorldPersistence.VERSION + 1
	rejected(changed, "Future format disabled with diagnostic")
	changed = fixture.duplicate(true)
	changed.entities.records["RD016-UNI"].owner = "missing-socket"
	rejected(changed, "Missing inventory owner rejected")
	changed = fixture.duplicate(true)
	var rounds: Array = changed.entities.records["RD016-UNI"].ammo.rounds
	rounds[1].id = rounds[0].id
	rejected(changed, "Duplicate ammunition identity rejected")
	changed = fixture.duplicate(true)
	changed.entities.records["RD016-GAUGE"].pose[1] = [0, 0, 0]
	rejected(changed, "Singular physical transform rejected")
	changed = fixture.duplicate(true)
	changed.entities.records["RD016-GAUGE"].definition = "retired-definition"
	rejected(changed, "Unknown object definition rejected")
	changed = fixture.duplicate(true)
	changed.entities.records["RD016-UNI"].where = "chassis"
	rejected(changed, "Second owner of the chassis socket rejected")
	changed = fixture.duplicate(true)
	changed.entities.records["RD016B-PARTS"].mass += 0.24
	rejected(changed, "Container with stale loaded mass cannot enable Continue")
	for id in ["RD016-GAUGE", "RD018-AURORA"]:
		changed = fixture.duplicate(true)
		changed.entities.records.erase(id)
		changed.entities.removed.append(id)
		if id == "RD016-GAUGE":
			changed.entities.removed.append(id)
		rejected(changed, "Invalid removed identity rejected: " + id)
	var encoded := WorldSaveFile.encode(fixture)
	write_text(path + ".candidate", encoded.replace("RD016-GAUGE", "RD016-WRONG"))
	check(not WorldPersistence.load_candidate(path + ".candidate").ok, "Payload byte change fails integrity check")
