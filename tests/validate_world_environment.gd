extends SceneTree

var checks := 0
var failures := 0
const CABINET := "99067a5f1e59612450e2360676c29aec"

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error(message)
		failures += 1

func fresh() -> Node3D:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	for tick in 6:
		await physics_frame
	return facility

func item(scene: Node3D, id: StringName) -> InteractableObject:
	for body in scene.find_children("*", "RigidBody3D", true, false):
		if body is InteractableObject and body.definition.object_id == id:
			return body
	return null

func run() -> void:
	var scene := await fresh()
	var editor: LayoutEditor = scene.get_node("InteractionUI").layout_editor
	var ws := editor.workspace
	var actor := scene.get_node("Otis") as OtisController
	var probe: AuroraProbe = scene.aurora
	var crate: InteractableObject = item(scene, &"RD017-CRATE")
	var toolbox: InteractableObject = item(scene, &"RD017-TOOLS")
	var crate_start := crate.global_position
	var tools_start := toolbox.global_position
	var door := ws.items[CABINET].doors[0]
	door.rotation.y = deg_to_rad(81)
	door.target_angle = deg_to_rad(115)
	door.set_physics_process(false)
	var record := ws.record(CABINET)
	record.name = "Locker 42"
	ws.items[CABINET].set_meta("layout_record", record)
	ws.select(CABINET)
	editor.snap_enabled = false
	editor.snap_step = 0.45
	var omittable := LayoutReference.DOOR_IDS[0] as String
	ws.remove(omittable)
	actor.global_transform = Transform3D(Basis(Vector3.UP, 0.57), Vector3(-1, 0.08, 3.0))
	actor.locomotion.request_posture(OtisLocomotion.Posture.CROUCHING)
	actor.camera.rotation.x = -0.28
	var actor_at := actor.global_transform
	probe.command(&"wait_here")
	var station := probe.desired_position
	var probe_at := probe.global_transform
	var payload: Dictionary = JSON.parse_string(JSON.stringify(WorldEnvironmentState.capture(scene), "", true, true))
	check(WorldEnvironmentState.validate(payload).is_empty(), "A published JSON environment round-trips")
	var before := actor.chassis.base(AndroidChassis.Attribute.MASS_KG)
	root.remove_child(scene)
	scene.free()
	scene = await fresh()
	ws = scene.get_node("InteractionUI").layout_editor.workspace
	actor = scene.get_node("Otis")
	probe = scene.aurora
	check(WorldEnvironmentState.restore_layout(scene,payload).is_empty(), "Rebuild modified layout before restoring actors")
	var issue := WorldEnvironmentState.restore(scene,payload)
	check(issue.is_empty(), "Approved physical shelf contents, restored door and actors coexist: " + issue)
	check(ws.active_id == CABINET and not ws.items.has(omittable) and ws.record(CABINET).name == "Locker 42", "Committed removal, rename and layout selection survive")
	editor = scene.get_node("InteractionUI").layout_editor
	check(not editor.snap_enabled and is_equal_approx(editor.snap_step, 0.45), "Editor snap preferences survive")
	check(is_equal_approx(ws.items[CABINET].doors[0].rotation.y, deg_to_rad(81)) and is_zero_approx(ws.items[CABINET].doors[1].rotation.y), "Left and right hinges restore independently")
	check(item(scene, &"RD017-CRATE").global_position.distance_to(crate_start) < 0.02 and item(scene, &"RD017-TOOLS").global_position.distance_to(tools_start) < 0.02, "Loaded locker geometry accepts authored shelf items")
	check(actor.global_transform.is_equal_approx(actor_at) and actor.locomotion.posture == OtisLocomotion.Posture.CROUCHING and is_equal_approx(actor.camera.rotation.x, -0.28), "Otis returns to the same Chamber pose, crouch and view pitch")
	check(is_equal_approx(actor.chassis.base(AndroidChassis.Attribute.MASS_KG), before), "As-built mass is preserved across a fresh chassis")
	check(probe.waiting and probe.global_transform.is_equal_approx(probe_at) and probe.desired_position.is_equal_approx(station), "Aurora restores the wait assignment, station and orientation")
	probe.command(&"follow_me")
	check(probe.query_actions().has(&"resume_independent_activity"), "An assigned probe offers a separate resume-independent command")
	probe.command(&"resume_independent_activity")
	check(not probe.waiting and not probe.following and not probe.resume_follow and probe.behavior == "Investigate", "Resuming independent activity selects a destination immediately")
	# A strong Otis contact may queue one delayed, silent optic response.
	for seed_value in 64:
		probe.rng.seed = seed_value
		if probe.rng.randf() < 0.35:
			probe.rng.seed = seed_value
			break
	probe.speech_at = probe.age + 100.0
	probe.contact_with_otis(Vector3.RIGHT * 3.2, probe.global_position, 1.0/60)
	var scheduled := probe.optic_shake_at
	check(scheduled > probe.recover_until and probe.next_optic_reaction > scheduled + 30, "A meaningful bump schedules a restrained optic response after the initial recovery")
	await physics_frame
	probe.contact_with_otis(Vector3.RIGHT * 3.2, probe.global_position, 1.0/60)
	check(probe.optic_shake_at == scheduled, "Repeated contact cannot restart the optic reaction during cooldown")
	var saved: Dictionary = payload.duplicate(true)
	saved.aurora.waiting = false
	saved.aurora.mode = "Investigate"
	saved.aurora.layout_id = "deleted-inspection-point"
	saved.otis.pose[3] = [500,70,-999]
	check(WorldEnvironmentState.restore(scene,saved).is_empty(), "Unavailable interest and invalid player location recover")
	check(scene.location_at(actor.global_position).room_id == "RD-001" and not probe.waiting and not probe.resume_follow and scene.get_meta("world_restore_notes", []).size() == 2, "Only the saved room is used for recovery and both substitutions are explained")
	saved = payload.duplicate(true)
	saved.doors[CABINET].left.angle = -5
	check(not WorldEnvironmentState.validate(saved).is_empty(), "Incompatible saved hinge direction is rejected")
	var blocker := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.08
	collision.shape = box
	blocker.add_child(collision)
	scene.add_child(blocker)
	blocker.global_position = ws.items[CABINET].doors[0].slab.global_position
	await physics_frame
	check(WorldEnvironmentState.capture(scene).get("issue", "").contains("door"), "An invalid door pose is diagnosed before publishing a replacement checkpoint")
	check(WorldEnvironmentState.restore(scene,payload).contains("door"), "A restored obstruction at the hinge pose is reported before simulation")
	print("RD-019 environment and actors: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
