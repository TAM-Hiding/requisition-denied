extends SceneTree
## Exercise production profiles and the same G-release validation used by the player.
var checks := 0
var failures := 0
var supply: ScrapSupply

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func stock(recipe: String, pose: Transform3D) -> InteractableObject:
	for entry in supply.catalog:
		if entry.recipe == recipe:
			var body := supply.create_article(entry, supply.next_id, pose)
			body.gravity_scale = 0
			body.sleeping = true
			return body
	return null

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	supply = facility.scrap_supply
	var actor := facility.get_node("Otis") as OtisController
	actor.gravity = 0
	var center := Vector3(0, 9, 20)
	var beam := stock("industrial_w12x50_30ft", Transform3D(Basis.IDENTITY, center))
	var top := center + Vector3.UP * ScrapCatalog.W12_50_DEPTH_M * 0.5
	var crosswise := Basis(Vector3.UP, PI / 2)
	var face := Transform3D(crosswise, top + Vector3.UP * 0.065)
	var angle := stock("angle_iron_320mm", face.translated(Vector3.UP * 0.003))
	var plate_pose := Transform3D(Basis.IDENTITY, top + Vector3(1.2, 0.0095, 0))
	var plate := stock("flat_plate_280mm", plate_pose)
	actor.global_position = center + Vector3(0, -0.4, 1.25)
	await physics_frame
	await physics_frame
	var clearance := PlacementClearance.new()
	check(clearance.configure(angle) and clearance.shapes.size() == 2, "Tests the full angle section")
	check(not beam.fastened and not beam.freeze, "The supporting beam is independently movable")
	for gap: float in [0, 0.0005, 0.001]:
		var start := face.translated(Vector3.UP * gap)
		var slid := clearance.slide(start, Vector3(0.12, -0.02, 0))
		check(clearance.release_clear(start) and absf(slid.origin.x - start.origin.x - 0.12) < 0.001
			and slid.origin.y >= face.origin.y - 0.00001, "Angle slides along the flange at %.1f mm clearance" % (gap * 1000))
	var yaw := face
	yaw.basis = yaw.basis.rotated(Vector3.UP, 0.025)
	check(clearance.rotation_clear(face, yaw, 0.025, true), "An in-plane turn does not require lifting away from the flange")
	var into := face
	into.basis = into.basis.rotated(Vector3.RIGHT,0.025)
	check(not clearance.rotation_clear(face, into, 0.025, true), "A turn into the flange still blocks")
	check(not clearance.release_clear(face.translated(Vector3.DOWN * 0.0001)), "A real 0.1 mm intersection fails release validation")
	var flat := PlacementClearance.new()
	flat.configure(plate)
	check(flat.release_clear(plate_pose) and flat.slide(plate_pose, Vector3(0.18,-0.02,0)).origin.x > plate_pose.origin.x + 0.175,
		"Thin flat stock slides along the movable structural member")
	var placement := actor.placement
	actor.camera.look_at(angle.global_position + Vector3.DOWN * 0.059)
	if actor.target_hit().get("collider") != angle:
		push_error("Fabrication fixture could not target the exposed angle")
		quit(1)
		return
	check(placement.begin_world(angle), "Normal precision grab acquires the free angle")
	angle.global_transform = face.translated(Vector3.DOWN * 0.003)
	check(not placement.confirm() and placement.is_grabbing() and placement.last_grab_feedback.contains(beam.definition.display_name),
		"An intersecting release retains the grab and identifies the beam")
	check(clearance.slide(angle.global_transform, Vector3.DOWN * 0.025).is_equal_approx(angle.global_transform),
		"Pressing farther into the flange gives no recovery motion")
	var pinch := StaticBody3D.new()
	var stop := CollisionShape3D.new()
	var cap := BoxShape3D.new()
	cap.size = Vector3(0.30, 0.004, 0.35)
	stop.shape = cap
	pinch.add_child(stop)
	pinch.position = face.origin + Vector3.UP * 0.073
	facility.add_child(pinch)
	# Freeze the input target while allowing the physics backend to see the new stop.
	placement.set_physics_process(false)
	await physics_frame
	await physics_frame
	check(clearance.slide(angle.global_transform, Vector3.UP * 0.025).is_equal_approx(angle.global_transform),
		"Withdrawal cannot jump through a thin second obstruction")
	pinch.queue_free()
	await physics_frame
	await physics_frame
	placement.set_physics_process(true)
	var escape := clearance.slide(angle.global_transform, Vector3.UP * 0.025)
	check(clearance.release_clear(escape), "Pulling away can escape a support that entered the active preview")
	angle.global_transform = face
	check(placement.confirm() and not angle.freeze and not angle.fastened, "A flush release returns the angle to independent physics")
	check(placement.begin_world(angle) and placement.is_grabbing() and angle.global_transform.is_equal_approx(face),
		"The released angle can be grabbed again without an initial jump")
	placement.cancel()
	var identity := angle.get_instance_id()
	angle.global_transform = face.translated(Vector3.DOWN * 0.010)
	PhysicsServer3D.body_set_state(angle.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,angle.global_transform)
	actor.camera.look_at(angle.global_position + Vector3.DOWN * 0.05)
	check(placement.begin_world(angle), "A released stock article with 10 mm of overlap can be grabbed")
	var embedded := angle.global_transform
	var slight := clearance.withdraw_overlap(embedded,Vector3.UP * 0.001)
	check(absf(slight.origin.y - embedded.origin.y - 0.001) < 0.00002 and not clearance.release_clear(slight)
		and clearance.overlap_depth(slight) < clearance.overlap_depth(embedded),
		"One millimetre of input reduces a ten-millimetre embed by exactly one millimetre")
	placement.cancel()
	check(not placement.is_grabbing() and not angle.freeze and angle.linear_velocity.is_zero_approx()
		and angle.angular_velocity.is_zero_approx(), "Escape releases intersecting stock without a commanded impulse")
	# Recreate the overlap to exercise the separate operator-driven extraction path.
	angle.global_transform = embedded
	PhysicsServer3D.body_set_state(angle.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, embedded)
	check(placement.begin_world(angle), "The operator can re-grab the same embedded stock after Escape")
	placement.update_preview(1.0/60.0)
	check(angle.global_transform.is_equal_approx(embedded) and not placement.confirm(), "Recovery waits for operator movement")
	actor.global_position.y += 0.03
	placement.update_preview(1.0/60.0)
	check(placement.valid and angle.get_instance_id() == identity and angle.global_position.y > embedded.origin.y,
		"An upward pull clears the same stock article and enables release")
	angle.global_transform = face
	var system := facility.fastening as FasteningSystem
	var ray := top + Vector3(0.03, 0.5, 0)
	var bolt := system.create_round(FasteningTool.GRADES[0])
	var issue := system.install(bolt, ray, Vector3.DOWN, 1.0, actor)
	check(issue.is_empty() and angle.fastened and not placement.is_active(),
		"A reachable flange can be fastened in a legitimate contact preview: " + issue)
	check(system.probe(ray, Vector3.DOWN, 1.0, actor).issue == "FASTENER OBSTRUCTED",
		"An occupied hole remains protected after the precision handoff")
	var beside := plate_pose
	beside.origin.x = 0.24
	check(flat.release_clear(beside), "Flat stock clears the neighboring installed bolt and angle")
	var support := StaticBody3D.new()
	var foot := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(2.8, 0.1, 0.6)
	foot.shape = slab
	support.name = "FabricationBed"
	support.add_child(foot)
	support.position = center - Vector3.UP * (ScrapCatalog.W12_50_DEPTH_M * 0.5 + 0.05)
	facility.add_child(support)
	await physics_frame
	await physics_frame
	var anchor := system.create_round(FasteningTool.GRADES[0])
	var anchor_issue := system.install(anchor, center + Vector3(0.8, 0, 0.06), Vector3.DOWN, 0.5, actor)
	check(anchor_issue.is_empty() and system.structural_anchor(angle) == support,
		"An intentional lower-flange anchor fixes the connected angle: " + anchor_issue)
	check(facility.overhead_crane.rig_candidate(angle, angle.global_position).contains("Fabrication Bed"),
		"Rigging names the structural support through the connected beam")
	check(flat.release_clear(beside) and not plate.fastened, "Loose stock can rest on the anchored assembly without joining it")
	facility.queue_free()
	await process_frame
	print("RD-020A fabrication contacts: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
