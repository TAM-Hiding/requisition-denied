extends SceneTree
## A/B on the same fixture with "-- --reduced-manifolds" for the RD-020A control.
var supply := ScrapSupply.new()
var baseline := false
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func stock(recipe: String, pose: Transform3D) -> InteractableObject:
	for entry in supply.catalog:
		if entry.recipe == recipe:
			var part := supply.create_article(entry, supply.next_id, pose)
			if baseline:
				part.max_contacts_reported = 0
			part.lock_rotation = false
			return part
	return null

func sample(recipe: String, angle: float, beam: InteractableObject, velocity := Vector3.ZERO, spin := 0.0) -> void:
	var support := Transform3D.IDENTITY
	if beam:
		support = beam.global_transform.translated_local(Vector3.UP * ScrapCatalog.W12_50_DEPTH_M * 0.5)
	var tube := stock(recipe, support * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(angle)), Vector3.UP * 0.20))
	var clearance := PlacementClearance.new()
	clearance.configure(tube)
	var vertices := PackedVector3Array()
	for part in clearance.shapes:
		for vertex: Vector3 in part.shape.get_debug_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var point := part.transform * vertex
			if not vertices.has(point):
				vertices.append(point)
	var gap := INF
	for vertex in vertices:
		gap = minf(gap, (support.affine_inverse() * tube.global_transform * vertex).y)
	tube.global_position += support.basis.y * (0.002 - gap)
	tube.linear_velocity = velocity
	tube.angular_velocity = Vector3.RIGHT * spin
	var start := tube.global_position
	var worst := 0.0
	var min_rest := INF
	var max_rest := -INF
	var sleep_tick := -1
	var rotation_travel := 0.0
	for tick in 300:
		await physics_frame
		if beam:
			support = beam.global_transform.translated_local(Vector3.UP * ScrapCatalog.W12_50_DEPTH_M * 0.5)
		var relative := support.affine_inverse() * tube.global_transform
		gap = INF
		for vertex in vertices:
			gap = minf(gap, (relative * vertex).y)
		worst = minf(worst, gap)
		rotation_travel += absf(tube.angular_velocity.x) / 60.0
		if tick >= 240:
			min_rest = minf(min_rest, gap)
			max_rest = maxf(max_rest, gap)
		if sleep_tick < 0 and tube.sleeping:
			sleep_tick = tick
	var travel := tube.global_position - start
	print("%s %.0f° %s | peak %.3f mm | final %.3f mm | sleep %.3f s | final swing %.3f mm | travel %s | rotation %.3f rad" % [
		recipe, angle, "beam" if beam else "slab", -worst*1000, -gap*1000, float(sleep_tick)/60,
		(max_rest-min_rest)*1000, travel, rotation_travel])
	if not baseline:
		check(worst >= -0.002 and absf(gap) <= 0.002, "%s stays within 2 mm at %.0f°" % [recipe, angle])
		check(sleep_tick >= 0 and max_rest-min_rest < 0.0005, "Released stock rests stably")
		if velocity.x > 0:
			check(travel.x > 0.003 and travel.x < 0.15, "Axial motion slides and loses speed")
		if spin > 0 and recipe.begins_with("round"):
			check(travel.z > 0.03 and rotation_travel > 0.75, "Round stock still rolls under a transverse impulse")
	tube.queue_free()
	await frames(2)

func run() -> void:
	baseline = "--reduced-manifolds" in OS.get_cmdline_user_args()
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	world.add_child(supply)
	var floor_body := StaticBody3D.new()
	world.add_child(floor_body)
	var collider := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(50, 0.30, 50)
	collider.position.y = -0.15
	collider.shape = slab
	floor_body.add_child(collider)
	await frames(3)
	var profiles := ["square_tube_400mm", "round_tube_400mm"]
	for recipe: String in profiles:
		for angle: float in [0.0, 7.0, 15.0, 45.0]:
			await sample(recipe, angle, null)
		await sample(recipe, 0, null, Vector3.RIGHT * 0.45)
		await sample(recipe, 0, null, Vector3.BACK * 0.35, 7.0)
	var beam := stock("industrial_w12x50_30ft", Transform3D(Basis.IDENTITY, Vector3.UP * (ScrapCatalog.W12_50_DEPTH_M*0.5+0.001)))
	await frames(120)
	for recipe: String in profiles:
		await sample(recipe, 15.0, beam)
	world.queue_free()
	await process_frame
	print("RD-021 hollow stock: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
