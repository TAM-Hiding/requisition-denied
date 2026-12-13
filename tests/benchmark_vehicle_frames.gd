extends SceneTree
## Optional headless timing probe. RD022_CARTS selects zero, one or two reference vehicles.

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 42
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	var count := clampi(int(OS.get_environment("RD022_CARTS")), 0, 2)
	var clusters: Array[VehicleModule] = []
	for i in count:
		var cart := VehicleReference.build(facility.scrap_supply)
		if not cart.ok:
			push_error(cart.error)
			quit(1)
			return
		var body: RigidBody3D = facility.fastening.physics_root(cart.cluster)
		body.global_position.z += -3.5 if i == 0 else 3.5
		facility.fastening.sync_body_transform(body)
		clusters.append(cart.cluster)
		for tick in 20:
			await physics_frame
	for tick in 90:
		await physics_frame
	var samples: Array[int] = []
	var start := Time.get_ticks_usec()
	for tick in 720:
		for cluster in clusters:
			facility.vehicle_drive.command(cluster, Vector2.ZERO, 0.0, true, "bench")
		await physics_frame
		var now := Time.get_ticks_usec()
		samples.append(now - start)
		start = now
	samples.sort()
	print("Headless fixed-frame interval (%d carts): median %d us, p95 %d us, p99 %d us" % [
		count, samples[360], samples[684], samples[712]])
	facility.queue_free()
	await physics_frame
	quit()
