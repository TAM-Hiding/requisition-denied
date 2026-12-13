extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func facility() -> Node3D:
	var result := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(result)
	current_scene = result
	return result

func run() -> void:
	var first := facility()
	await frames(4)
	var crane: BridgeCrane = first.overhead_crane
	var system: FasteningSystem = first.fastening
	var plate := first.get_node("Wrench") as InteractableObject
	var weight := first.get_node("TestWeight") as InteractableObject
	for body: RigidBody3D in [weight, plate]:
		body.freeze = true
	weight.global_position = crane.hook_attachment().origin + Vector3.DOWN * 1.4
	plate.global_position = weight.global_position + Vector3.UP * 0.157
	await frames(3)
	var aim := plate.global_position + Vector3.UP * 0.30
	for i in 1600:
		plate.rotate_y(0.005)
	system.sync_body_transform(plate)
	var old := system.create_round(FasteningTool.GRADES[0])
	var issue := system.install(old, aim, Vector3.DOWN, 0.6)
	check(issue.is_empty(), "Physical setup installs a real Uni-Bolt round: " + issue)
	if not issue.is_empty():
		quit(1)
		return
	const PATH := "user://rd027b-fastener-test.json"
	var before := plate.global_transform
	check(old.local_orientation.is_equal_approx(old.local_orientation.orthonormalized()), "Installed head is a rigid rotation")
	check(WorldPersistence.save(first, PATH).ok, "Save while the rotated workpiece remains installed")
	check(before == plate.global_transform, "Saving did not reposition the workpiece")
	system.apply_structural_load(plate, old.head(), Vector3.RIGHT * 5000.0)
	check(system.failed.has(old), "Sheared real bolt survives as history")
	check(WorldPersistence.save(first, PATH).ok, "Save immediately after detaching a rotated follower")
	plate.global_basis = Basis.IDENTITY
	system.sync_body_transform(plate)
	await frames(15)
	var result := WorldPersistence.save(first, PATH)
	check(result.ok, "Save fracture after squaring the workpiece " + result.get("error", ""))
	if not result.ok:
		quit(1)
		return
	var primary := FileAccess.get_sha256(PATH)
	var backup := FileAccess.get_sha256(PATH + ".bak")
	check(not backup.is_empty() and primary != backup, "Distinct valid generations")
	var row: Dictionary = result.data.connections.bolts[0]
	check(row.broken and row.id == old.id, "Broken bolt retained")
	for field in ["id", "group", "grade", "load", "length", "broken", "source", "head", "back"]:
		var forged: Dictionary = result.data.duplicate(true)
		forged.connections.bolts[0][field] = -17
		var message := WorldPersistence.validate(forged)
		check(message.contains("invalid " + field) and message.contains("-17") and message.contains("Expected"), "Diagnostic for " + field)
	# Strict on-disk validation even at the magnitude of live float drift.
	var forged_head: Dictionary = result.data.duplicate(true)
	forged_head.connections.bolts[0].head[0][0] *= 1.00004
	check(WorldPersistence.validate(forged_head).contains("invalid head"), "Never repair untrusted saved transforms")
	old.local_orientation = Basis.from_scale(Vector3(1.25, 0.8, 1))
	var denied := WorldPersistence.save(first, PATH)
	check(not denied.ok, "Reject determinant-one distortion")
	for token in ["#%d" % old.id, "group %d" % old.group_id, row.a, row.b, "head", "1.25", "orthonormal"]:
		check(denied.get("error", "").contains(token), "Save denial identifies " + token)
	check(primary == FileAccess.get_sha256(PATH) and backup == FileAccess.get_sha256(PATH + ".bak"), "Both generations unchanged on rejection")
	check(WorldPersistence.load_candidate(PATH).ok and WorldPersistence.load_candidate(PATH + ".bak").ok, "Both checkpoints remain valid")
	first.free()
	print("Fastener checkpoint checks=", checks, " failures=", failures)
	quit(int(failures > 0))
