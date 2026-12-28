extends SceneTree
## Read-only snapshot probe and in-memory geometry experiment. No level file or save writer.

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	check_pair()
	var facility := preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 31
	root.add_child(facility)
	current_scene = facility
	for tick in 6:
		await physics_frame
	var workspace: LayoutWorkspace = facility.get_node("InteractionUI").layout_editor.workspace
	var approved := LayoutReference.approved()
	check(facility.world_ready and approved.ok and workspace.items.size() == approved.records.size(),
		"Readiness must include the approved equipment layout.")
	var otis: OtisController = facility.get_node("Otis")
	var hall: Node3D = facility.get_node("EngineeringTestHall")
	var start := otis.global_position
	probe(facility, otis, "Chamber", start, "RD-001")
	for letter in ["A", "B"]:
		var cell: Node3D = hall.get_node("StorageCells/StorageCell" + letter)
		probe(facility, otis, "Storage " + letter, cell.to_global(Vector3(0, 0.04, 2.5)))
		probe(facility, otis, "Hall", hall.to_global(Vector3(0, 0.04, 1.9)), "ENG-02")
	otis.global_position = start
	await preload("res://tests/fixtures/rd030x/retire.gd").unload(self, facility)
	print("RD-030X room contract: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

# Check both sides of the capture boundary. A later explicit cell mapping may succeed,
# but a missing room must never silently publish an incorrect location.
func probe(facility: Node, otis: OtisController, label: String, at: Vector3, expected := "") -> void:
	otis.global_position = at
	var room: FacilityRoom = facility.location_at(at)
	var snapshot := WorldPersistence.capture(facility)
	var mapped := room.room_id if room != null else ""
	var outcome: String = snapshot.data.room if snapshot.ok else snapshot.error
	print("RD-030X capture | %s | %s | %s" % [label, at, outcome])
	if not expected.is_empty():
		check(mapped == expected, label + " is in " + expected)
	if room == null:
		check(not snapshot.ok and outcome == "Otis is outside the mapped Facility.", label + " must fail closed")
	else:
		check(snapshot.ok and mapped == outcome, label + " must save its actual room")
		if snapshot.ok:
			check(WorldPersistence.validate(snapshot.data).is_empty(), label + " must validate")

# Synthetic pair only. Both portal frames use +Y up and local -Z pointing out.
static func pair_issue(a: FacilityRoom, b: FacilityRoom, exit_a: Transform3D, exit_b: Transform3D) -> String:
	if a.room_id.is_empty() or b.room_id.is_empty() or a.room_id == b.room_id:
		return "room identity"
	for pose: Transform3D in [a.global_transform, b.global_transform, exit_a, exit_b]:
		if not pose.is_finite() or not is_equal_approx(pose.basis.determinant(), 1.0) \
				or not pose.basis.y.is_equal_approx(Vector3.UP) \
				or not pose.basis.is_equal_approx(pose.basis.orthonormalized()):
			return "rigid upright frame"
	var left := a.global_transform * exit_a
	var right := b.global_transform * exit_b
	if left.origin.distance_to(right.origin) > 0.001:
		return "portal alignment"
	if not left.basis.z.is_equal_approx(-right.basis.z):
		return "portal facing"
	return ""

func check_pair() -> void:
	var zone := Node3D.new()
	root.add_child(zone)
	zone.transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-3, 4, 10))
	var a := FacilityRoom.new()
	var b := FacilityRoom.new()
	zone.add_child(a)
	zone.add_child(b)
	a.room_id = "test/a"
	b.room_id = "test/b"
	for room in [a, b]:
		room.bounds = AABB(Vector3(-1, 0, -1), Vector3(2, 2, 2))
	b.position = Vector3.FORWARD * 2
	var exit_a := Transform3D(Basis.IDENTITY, Vector3.FORWARD)
	var exit_b := Transform3D(Basis(Vector3.UP, PI), Vector3.BACK)
	check(pair_issue(a, b, exit_a, exit_b).is_empty(), "Rotated pair shares a threshold")
	var point := b.to_global(Vector3.UP)
	check(b.contains_point(point) and not a.contains_point(point), "Lookup uses room-local bounds")
	check(pair_issue(a, b, exit_a, Transform3D(Basis.IDENTITY, Vector3.BACK)) == "portal facing",
		"Coincident thresholds must face each other")
	b.position.y += 3
	check(pair_issue(a, b, exit_a, exit_b) == "portal alignment", "Different floor heights require a connector")
	check(not b.contains_point(point), "Same XZ on a different floor is outside the room")
	b.room_id = a.room_id
	check(pair_issue(a, b, exit_a, exit_b) == "room identity", "Duplicate room fails before link resolution")
	b.room_id = "test/b"
	exit_a.origin.x = NAN
	check(pair_issue(a, b, exit_a, exit_b) == "rigid upright frame", "Reject non-finite local frames")
	var first: WeakRef = weakref(a)
	var second: WeakRef = weakref(b)
	zone.free()
	check(first.get_ref() == null and second.get_ref() == null, "Both rooms retire with their owner")
