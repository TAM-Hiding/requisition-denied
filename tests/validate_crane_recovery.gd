extends "res://tests/validate_industrial_lifts.gd"
## Exercise the operator-built chassis, including its inverted Stage II battery.
const CUSTOM := preload("res://tests/fixtures/rd022b/custom_vehicle.gd")
var _photo_origin := Vector3.ZERO

func run() -> void:
	if not OS.get_environment("RD_CRANE_PHOTOS").is_empty():
		RenderingServer.render_loop_enabled = false
	var only := OS.get_environment("RD_CRANE_CASE")
	for mode: String in ["upright", "overturned", "edge", "deck", "shallow", "loose", "manipulated", "obstructed", "anchored"]:
		if not only.is_empty() and mode != only:
			continue
		for legs in [1, 2]:
			await trial(mode, legs)
	print("RD-022B crane recovery: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func trial(mode: String, legs: int) -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	hall = facility.get_node("EngineeringTestHall")
	crane = facility.overhead_crane
	supply = facility.scrap_supply
	var cart: Dictionary = await CUSTOM.new().build(facility, hall.to_global(Vector3(2, 0.015, 6)))
	if not cart.ok:
		check(false, cart.error)
		return
	var system: FasteningSystem = facility.fastening
	var deck_down := mode in ["deck", "anchored"]
	if deck_down:
		remove_parts([cart.seat, cart.cluster, cart.batteries[0], cart.eyes[0], cart.eyes[1]])
	elif mode == "manipulated":
		# Keep a four-wheel chassis small enough for Otis to enter supported drag.
		remove_parts([cart.seat, cart.cluster, cart.batteries[0], cart.plates[0], cart.plates[2]])
	await frames(2)
	var body: InteractableObject = cart.plates[1].assembly_root()
	var a: InteractableObject = cart.plates[0] if deck_down else cart.eyes[0]
	var b: InteractableObject = cart.plates[2] if deck_down else cart.eyes[1]
	if mode == "obstructed":
		a = cart.plates[1]
		b = a
	var angle := PI if deck_down or mode in ["overturned", "loose", "shallow"] else 0.0
	if mode == "edge":
		angle = PI * 0.5
	body.global_basis = Basis(Vector3.FORWARD, angle) * body.global_basis
	body.global_position.y += 0.005 - bounds_of(body).position.y
	system.sync_body_transform(body)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.sleeping = false
	if mode == "loose":
		for i in 3:
			var p := body.global_position + Vector3(0.58 if i < 2 else -0.58, 0, i * 0.30 - 0.3)
			p.y = 0.065
			supply.create_article(supply.catalog[0], supply.next_id, Transform3D(Basis.IDENTITY, p))
	await frames(150)
	var center := a.global_position.lerp(b.global_position, 0.5) if legs == 2 else a.global_position
	await stage_empty_hook(center)
	if mode == "shallow":
		body.global_position.y -= bounds_of(body).position.y + 0.009
		system.sync_body_transform(body)
	elif mode == "manipulated":
		await interrupt_drag(body, a)
	elif mode == "anchored":
		var issue := floor_anchor(cart.plates, system)
		check(issue.is_empty() and system.structural_anchor(a) != null, "An actual retaining bolt connects the deck to the hall slab: " + issue)
	var stops: Array[StaticBody3D] = []
	if mode == "obstructed":
		# Stops above both ends, with a central opening for the hook.
		var middle: Vector3 = cart.plates[1].global_position
		for side: float in [-1, 1]:
			var at := middle + Vector3(0, 0, 0.62 * side)
			at.y = bounds_of(body).end.y + 0.07
			stops.append(service_stop(at))
		await frames(2)
	if mode == "overturned" and legs == 2:
		_photo_origin = body.global_position
		await photo("overturned")
	var start := body.global_position
	var count := system.installed_count()
	var first_point := a.global_position
	var second_point := b.global_position
	if mode == "obstructed":
		first_point = a.to_global(Vector3(-0.20 if legs == 2 else 0.0, 0.009, 0))
		second_point = b.to_global(Vector3(0.20, 0.009, 0))
	var issue := crane.attach_load(a, first_point, b if legs == 2 else null, second_point)
	if mode == "anchored":
		check(issue.contains("Structurally anchored") and not crane.rigging.is_attached(), "Both rig configurations leave the intentional floor anchor intact: " + issue)
	else:
		check(issue.is_empty(), "Free vehicle connects to %d sling legs: %s" % [legs, issue])
	if issue.is_empty():
		var motor_start := crane.suspension.height
		crane.adjust_hook_steps(16, false)
		await frames(240)
		var rise := body.global_position.y - start.y
		print("%s %d leg | rise %.3f m | motor %.3f m | A/B %.0f/%.0f N | %s" % [mode, legs, rise,
			crane.suspension.height - motor_start, crane.rigging.first_tension_n, crane.rigging.second_tension_n, crane.lift_diagnostic(a)])
		if mode == "obstructed":
			check(crane.lift_diagnostic(a).contains("Load obstructed by") and crane.suspension.height - motor_start < 1.55,
				"An actual opposing contact stops take-up and names the blocking body")
			check(crane.rigged_body() == body and system.structural_anchor(a) == null,
				"A motion obstruction does not become an anchor or release the rig")
			var rig := crane.rigging
			var stretched := rig.hook_point().distance_to(rig.load_point()) - rig.length_m
			if legs == 2:
				stretched = maxf(stretched, rig.hook_point().distance_to(body.to_global(rig.second_local)) - rig.second_length_m)
			var captured := WorldConnections._capture_crane(crane)
			print("braked stretch %.3f m capture %s" % [stretched, captured.get("error", "available")])
			check(stretched < 0.30 and not captured.has("error"), "Both the stopped hook and the loaded slings remain within checkpoint reach")
			var paid := crane.suspension.height
			for attempt in 4:
				crane.adjust_hook_steps(12, false)
				await frames(3)
			check(absf(crane.suspension.height - paid) < 0.02, "Repeated raise commands cannot wind through a confirmed obstruction")
			crane.adjust_hook_steps(-6, false)
			await frames(100)
			check(crane.suspension.height < paid - 0.2, "The operator can pay out a blocked lift")
			for stop in stops:
				stop.queue_free()
			await frames(3)
			crane.adjust_hook_steps(15, false)
			await frames(250)
			check(body.global_position.y > start.y + 0.80 and crane.load_obstruction.message().is_empty(),
				"Clearing the path permits lifting on the same rig")
		else:
			check(rise > 0.65 and crane.rigged_body() == body, "Free assembly rises under crane power")
		check(system.installed_count() == count and system.physics_root(a) == body, "Recovery preserves the solver root and retaining bolts")
		if mode == "overturned" and legs == 2:
			await photo("after-lift")
		crane.detach_load()
	facility.free()
	await process_frame

func floor_anchor(plates: Array, system: FasteningSystem) -> String:
	for plate: InteractableObject in plates:
		for x: float in [-0.33, 0.0, 0.33]:
			for z: float in [-0.18, 0.0, 0.18]:
				var at := plate.to_global(Vector3(x, 0, z)) + Vector3.UP * 0.125
				var hit := system.probe(at, Vector3.DOWN, 0.25)
				if hit.issue.is_empty() and hit.a == plate and hit.b is StaticBody3D:
					return system.install(system.create_round(FasteningTool.GRADES[1]), at, Vector3.DOWN, 0.25)
	return "No deck face contacts the floor at a usable drilling point."

func interrupt_drag(body: InteractableObject, member: InteractableObject) -> void:
	var actor: OtisController = facility.get_node("Otis")
	actor.global_position = body.global_position + Vector3(0.32, 0, 1.0)
	actor.camera.look_at(member.global_position)
	var hit := actor.target_hit().get("collider") as InteractableObject
	var grabbed := hit != null and hit.assembly_root() == body and actor.placement.begin_world(hit)
	check(grabbed and actor.placement.is_supported_grab(), "Otis takes physical ownership of the wheeled subassembly for supported drag")
	if grabbed:
		var message := crane.rig_candidate(member, member.global_position)
		check(message.contains("under manipulation"), "An active grab identifies its actual competing owner")
		actor.placement.cancel()
		check(body.support_carrier == null and body.state == InteractableObject.State.WORLD and not body.freeze, "Cancelling the manipulation returns the same live root to world physics")
	actor.global_position += Vector3(2, 0, 2)
	await physics_frame

func remove_parts(parts: Array) -> void:
	var system: FasteningSystem = facility.fastening
	for part in parts:
		for group in system.connections.duplicate():
			if group.a == part or group.b == part:
				for bolt in group.bolts.duplicate():
					system.remove(bolt)
		part.queue_free()

func bounds_of(body: RigidBody3D) -> AABB:
	var bounds := AABB()
	for collider in body.get_children():
		if collider is CollisionShape3D and not collider.disabled and collider.shape:
			var box: AABB = collider.global_transform * collider.shape.get_debug_mesh().get_aabb()
			bounds = bounds.merge(box) if bounds.has_volume() else box
	return bounds

func service_stop(at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "OverheadServiceStop"
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 0.10, 0.70)
	collider.shape = shape
	body.add_child(collider)
	facility.add_child(body, true)
	body.global_position = at
	return body

func photo(title: String) -> void:
	var dir := OS.get_environment("RD_CRANE_PHOTOS")
	if dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var ui: CanvasLayer = facility.get_node("InteractionUI")
	ui.hide()
	var camera := Camera3D.new()
	facility.add_child(camera)
	camera.fov = 52
	camera.global_position = _photo_origin + Vector3(-2.80, 2.10, 3.72)
	camera.look_at(_photo_origin + Vector3.UP * 1.22)
	camera.make_current()
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(dir.path_join(title+".webp"), false, 0.92)
	RenderingServer.render_loop_enabled = false
	camera.queue_free()
	ui.show()
