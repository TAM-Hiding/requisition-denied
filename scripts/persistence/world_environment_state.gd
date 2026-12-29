class_name WorldEnvironmentState
extends RefCounted
## Layout first, actors last. The caller holds the candidate Facility out of simulation.
const CHAMBER := "RD-001"
const HALL := "ENG-02"
const MODES := ["Wait", "Follow", "Investigate", "Observe", "Idle", "Recover"]

## Older running sessions can carry a few ULPs of scale on each accumulated yaw.
## Otis has a rigid upright frame; only project small numeric drift from that frame.
static func actor_pose(actor: OtisController) -> Transform3D:
	var pose := actor.global_transform
	var basis := pose.basis
	if pose.is_finite() and absf(basis.determinant() - 1.0) <= 0.001:
		var rigid := basis.orthonormalized()
		if basis.x.distance_to(rigid.x) <= 0.001 and basis.y.distance_to(rigid.y) <= 0.001 and basis.z.distance_to(rigid.z) <= 0.001:
			pose.basis = rigid
	return pose

static func capture(facility: Node3D, operator_room := "") -> Dictionary:
	var data := capture_actors(facility, operator_room)
	if data.has("issue"): return data
	var editor: LayoutEditor = facility.get_node("InteractionUI").layout_editor
	data.cleared_bench = facility.cleared_bench
	data.layout = JSON.parse_string(LayoutStorage.encode(editor.workspace.records()))
	data.selection = editor.workspace.active_id
	data.grid = editor.snap_enabled
	data.step = editor.snap_step
	return data

static func capture_actors(facility: Node3D, operator_room := "") -> Dictionary:
	var actor: OtisController = facility.get_node("Otis")
	var probe: AuroraProbe = facility.aurora
	var editor: LayoutEditor = facility.get_node("InteractionUI").layout_editor
	var issue := _door_clearance(facility, editor.workspace)
	if not issue.is_empty():
		return {"issue": issue}
	var hinges := {}
	for id in editor.workspace.items:
		var furniture := editor.workspace.items[id]
		if furniture.doors.is_empty():
			continue
		hinges[id] = {}
		for door in furniture.doors:
			hinges[id][_leaf(door)] = {"angle": door.rotation.y, "target": door.target_angle,
				"moving": door.is_physics_processing()}
	var build := []
	for attribute in AndroidChassis.NOMINAL.size():
		build.append(actor.chassis.base(attribute))
	return {
		"doors": hinges,
		"otis": {"id": "ICF-01", "room": operator_room if not operator_room.is_empty() else _room(facility, actor), "pose": InventoryItem.transform_array(actor_pose(actor)),
			"posture": int(actor.locomotion.posture), "pitch": actor.camera.rotation.x, "build_revision": actor.chassis.build_revision, "build": build},
		"aurora": {"id": "RD018-AURORA", "room": _room(facility, probe), "pose": InventoryItem.transform_array(probe.global_transform),
			"mode": probe.behavior, "target": probe.target_name, "layout_id": probe.target_layout_id,
			"goal": InventoryItem.vector_array(probe.desired_position), "attention": InventoryItem.vector_array(probe.attention),
			"following": probe.following, "waiting": probe.waiting, "assigned": probe.resume_follow,
			"priority": probe.interest_priority, "dwell": maxf(0, probe.dwell_until - probe.age),
			"speech": maxf(0, probe.speech_at - probe.age), "contact": maxf(0, probe.contact_comment_at - probe.age),
			"optic": maxf(0, probe.next_optic_reaction - probe.age), "last_line": probe.last_line,
			"recent": probe.recent_targets.duplicate(), "side": probe.follow_side,
			"cognition": probe.cognition.persistent_state()}
	}

static func validate(data: Dictionary, seated := false) -> String:
	if data.has("cleared_bench") and not data.cleared_bench is bool:
		return "Invalid service bench position selection."
	var layout := LayoutStorage.decode_data(data.get("layout"))
	if not layout.ok:
		return "Facility layout: %s" % layout.error
	if not data.get("doors") is Dictionary or not data.get("selection") is String or not data.get("grid") is bool or not _range(data.get("step"), 0.01, 2):
		return "Invalid Facility layout preferences or door table."
	var count := 0
	var selected_found: bool = data.selection.is_empty()
	for record in layout.records:
		selected_found = selected_found or data.selection == record.id
		if record.type not in ["storage_cabinet", "lockers"]:
			continue
		count += 1
		var hinge_issue := validate_hinges(data.doors,record.id)
		if not hinge_issue.is_empty(): return hinge_issue
	if data.doors.size() != count or not selected_found:
		return "Layout references missing furniture."
	return validate_actors(data, seated, [CHAMBER, HALL])

static func validate_hinges(doors: Dictionary, id: String) -> String:
	var leaves: Variant = doors.get(id)
	if not leaves is Dictionary or leaves.size() != 2:
		return "Missing hinge state for %s." % id
	for side: String in ["left", "right"]:
		var leaf: Variant = leaves.get(side)
		var low := -deg_to_rad(115.01) if side == "right" else -0.0001
		var high := 0.0001 if side == "right" else deg_to_rad(115.01)
		if not leaf is Dictionary or not _range(leaf.get("angle"), low, high) or not _range(leaf.get("target"), low, high) or not leaf.get("moving") is bool:
			return "Invalid %s hinge on %s." % [side, id]
	return ""

static func validate_actors(data: Dictionary, seated: bool, rooms: Array, memory_rooms: Array = ["hall", "chamber"]) -> String:
	for key: String in ["otis", "aurora"]:
		var item: Variant = data.get(key)
		if not item is Dictionary or item.get("room") not in rooms:
			return "Invalid %s room." % key
		var pose: Variant = InventoryItem.parse_pose(item.get("pose"))
		if pose == null or not pose.is_finite() or not pose.basis.is_equal_approx(pose.basis.orthonormalized()):
			return WorldPersistence.invalid_field("environment", str(item.get("id", key)), "pose", item.get("pose"), "finite coordinates and a rigid orientation")
	var o: Dictionary = data.otis
	var stance: Transform3D = InventoryItem.parse_pose(o.pose)
	if not seated and stance.basis.y.dot(Vector3.UP) < 0.99999:
		return "Invalid Otis upright axis."
	if o.get("id") != "ICF-01" or not _integer(o.get("posture"), 0, 2) or not _range(o.get("pitch"), -1.501, 1.501):
		return "Invalid Otis identity, posture or camera pitch."
	if AndroidChassis.decode_build(o.get("build"), o.get("build_revision", 1)).is_empty():
		return "Invalid Otis manufacturing value or build revision."
	var a: Dictionary = data.aurora
	if a.has("cognition") and not AuroraCognition.valid_state(a.cognition,memory_rooms):
		return "Invalid Aurora cognitive state."
	if a.get("id") != "RD018-AURORA" or a.get("mode") not in MODES or not a.get("target") is String or not a.get("layout_id") is String:
		return "Invalid Aurora identity or activity."
	for key: String in ["assigned", "following", "waiting"]:
		if not a.get(key) is bool:
			return "Invalid Aurora assignment."
	if a.waiting != (a.mode == "Wait") or (a.waiting and (a.assigned or a.following)):
		return "Conflicting Aurora assignments."
	if not _vector(a.get("goal")) or not _vector(a.get("attention")) or not _integer(a.get("priority"), 0, 3) or (not _integer(a.get("side"), -1, 1) or int(a.side) == 0):
		return "Invalid Aurora flight goal."
	for key: String in ["dwell", "speech", "contact", "optic"]:
		if not _range(a.get(key), 0, 86400):
			return "Invalid Aurora activity timer."
	if not a.get("last_line") is String or not a.get("recent") is Array or a.recent.size() > 3:
		return "Invalid Aurora interest history."
	for entry in a.recent:
		if not entry is String:
			return "Invalid Aurora recent target."
	return ""

static func restore_layout(facility: Node3D, data: Dictionary) -> String:
	facility.set_service_bench_clearance(data.get("cleared_bench", false))
	var editor: LayoutEditor = facility.get_node("InteractionUI").layout_editor
	var workspace := editor.workspace
	var layout := LayoutStorage.decode_data(data.get("layout"))
	if not layout.ok:
		return layout.error
	# Default-spawn loose objects and actors move to their saved poses later.
	# They are not an obstacle to rebuilding the saved static floor plan.
	var transient: Array[RID] = [facility.get_node("Otis").get_rid()]
	for body in facility.find_children("*", "RigidBody3D", true, false):
		transient.append(body.get_rid())
	var issue := workspace.replace_all(layout.records, transient)
	if not issue.is_empty():
		return "Facility layout: " + issue
	restore_hinges(facility, data.doors)
	workspace.select(data.selection)
	editor.snap_enabled = data.grid
	editor.snap_step = data.step
	if is_instance_valid(editor.grid_toggle):
		editor.grid_toggle.set_pressed_no_signal(data.grid)
		editor.grid_increment.set_value_no_signal(data.step)
		editor.refresh_list()
	return ""

static func restore_hinges(facility: Node3D, doors: Dictionary) -> void:
	var workspace: LayoutWorkspace = facility.get_node("InteractionUI").layout_editor.workspace
	for id in doors:
		for door in workspace.items[id].doors:
			var state: Dictionary = doors[id][_leaf(door)]
			door.rotation.y = state.angle
			door.target_angle = state.target
			door.set_physics_process(state.moving)
			facility.fastening.sync_body_transform(door)

static func restore(facility: Node3D, data: Dictionary, seated := false, memory_rooms: Array = ["hall", "chamber"]) -> String:
	var actor: OtisController = facility.get_node("Otis")
	var probe: AuroraProbe = facility.aurora
	var o: Dictionary = data.otis
	var a: Dictionary = data.aurora
	var actor_pose: Transform3D = InventoryItem.parse_pose(o.pose)
	var probe_pose: Transform3D = InventoryItem.parse_pose(a.pose)
	var posture := int(o.posture) as OtisLocomotion.Posture
	actor.physical_grip.release()
	actor.physical_grip.airborne_release = false
	actor.locomotion.cancel_input()
	actor.locomotion.posture = posture
	actor.locomotion.apply_profile()
	var collider := actor.locomotion.collider
	# Aurora has yet to move from her bootstrap position.
	var excludes: Array[RID] = [actor.get_rid(), probe.get_rid()]
	# An occupied seat deliberately overlaps the vehicle. Its verified seat
	# datum is restored immediately after the actor and before physics resumes.
	var point: Variant = actor_pose.origin if seated else _safe_point(facility, o.room, actor_pose, collider.shape, collider.transform, excludes, false)
	if point == null:
		return "No clear restoration point for Otis in " + o.room
	if not actor_pose.origin.is_equal_approx(point):
		_note(facility, "Otis's saved position was obstructed or outside the room. Restored at %s in %s." % [point, o.room])
	actor_pose.origin = point
	actor.global_transform = actor_pose
	actor.velocity = Vector3.ZERO
	actor.camera.rotation.x = o.pitch
	actor.camera.position = [actor.locomotion.tuning.standing_eye, actor.locomotion.tuning.crouch_eye, actor.locomotion.tuning.prone_eye][posture]
	# V1 upgrades once to the standard V2 actuator. Only new V3 starts
	# use the higher lift rating, so Continue never changes an existing roll.
	var revision := int(o.get("build_revision", 1))
	actor.chassis._base = AndroidChassis.decode_build(o.build, revision)
	actor.chassis.build_revision = maxi(revision, AndroidChassis.STANDARD_REVISION)
	facility.fastening.sync_body_transform(actor)
	excludes = [probe.get_rid()]
	var hull := SphereShape3D.new()
	hull.radius = AuroraProbe.CORE_RADIUS
	point = _safe_point(facility, a.room, probe_pose, hull, Transform3D.IDENTITY, excludes, true)
	if point == null:
		return "No clear restoration point for Aurora in " + a.room
	var moved := not probe_pose.origin.is_equal_approx(point)
	if moved:
		_note(facility, "Aurora's saved location was obstructed. Restored at %s in %s." % [point, a.room])
	probe_pose.origin = point
	probe.global_transform = probe_pose
	facility.fastening.sync_body_transform(probe)
	probe.linear_velocity = Vector3.ZERO
	probe.angular_velocity = Vector3.ZERO
	probe.commanded_velocity = Vector3.ZERO
	probe.following = a.following
	probe.waiting = a.waiting
	probe.resume_follow = a.assigned
	probe.follow_side = a.side
	probe.last_actor_room = probe.room(actor.global_position)
	probe.previous_actor = actor.global_position
	probe.recent_targets.assign(a.recent)
	probe.speech_at = probe.age + a.speech
	probe.contact_comment_at = probe.age + a.contact
	probe.next_optic_reaction = probe.age + a.optic
	probe.last_line = a.last_line
	probe.cognition.restore_state(a.get("cognition", {}),memory_rooms)
	var workspace: LayoutWorkspace = facility.get_node("InteractionUI").layout_editor.workspace
	var goal := _v(a.goal)
	if (not a.layout_id.is_empty() and not workspace.items.has(a.layout_id)) or facility.location_at(goal) == null:
		if probe.waiting:
			probe.command(&"wait_here")
		else:
			probe.command(&"resume_independent_activity")
		_note(facility, "Aurora selected a safe activity because her previous target was unavailable.")
	else:
		probe.set_goal(a.mode, a.target, goal, _v(a.attention))
		probe.target_layout_id = a.layout_id
		probe.interest_priority = a.priority
		probe.dwell_until = probe.age + a.dwell
	# Hinges were installed before objects. Resume travel with the ordinary
	# incremental collision sweep; reject any already interpenetrating final pose.
	return _door_clearance(facility, workspace)

static func _door_clearance(facility: Node3D, workspace: LayoutWorkspace) -> String:
	for id in workspace.items:
		for door in workspace.items[id].doors:
			var exclude: Array[RID] = [door.get_rid()]
			if not _clear(facility, door.slab.shape, door.slab.global_transform, exclude):
				return "The %s door of %s intersects another object." % [_leaf(door), id]
	return ""

static func _safe_point(facility: Node3D, room_id: String, pose: Transform3D, shape: Shape3D, local: Transform3D, exclude: Array[RID], flying: bool) -> Variant:
	var candidates: Array[Vector3] = [pose.origin]
	for radius: float in [0.25, 0.6, 1.2, 2.0]:
		for offset: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			candidates.append(pose.origin + offset * radius)
	var anchor := Vector3(0, 0.04, 4.0 if room_id == CHAMBER else 8.1)
	if flying:
		anchor.y = 1.7
	for offset: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		candidates.append(anchor + offset)
	for candidate in candidates:
		var room: FacilityRoom = facility.location_at(candidate)
		if room != null and room.room_id == room_id:
			var test_pose := Transform3D(pose.basis, candidate) * local
			if _clear(facility, shape, test_pose, exclude):
				return candidate
	return null

static func _clear(facility: Node3D, shape: Shape3D, pose: Transform3D, exclude: Array[RID]) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = pose
	q.exclude = exclude
	q.margin = -0.002
	q.collision_mask = AuroraProbe.WORLD
	return facility.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

static func _room(facility: Node3D, body: Node3D) -> String:
	var room: FacilityRoom = facility.location_at(body.global_position)
	if room != null:
		return room.room_id
	return HALL if body.global_position.z > facility.get_node("EngineeringTestHall").global_position.z else CHAMBER

static func _leaf(door: LockerDoor) -> String:
	return "left" if door.handedness > 0 else "right"

static func _note(facility: Node3D, message: String) -> void:
	var notes: Array = facility.get_meta(&"world_restore_notes", [])
	notes.append(message)
	facility.set_meta(&"world_restore_notes", notes)

static func _v(value: Array) -> Vector3:
	return Vector3(value[0], value[1], value[2])

static func _vector(value: Variant) -> bool:
	return LayoutStorage._triple(value) and _v(value).is_finite()

static func _range(value: Variant, low: float, high: float) -> bool:
	return LayoutStorage._number(value) and float(value) >= low and float(value) <= high

static func _integer(value: Variant, low: int, high: int) -> bool:
	return _range(value, low, high) and value == int(value)
