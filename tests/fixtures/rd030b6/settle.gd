extends "res://tests/fixtures/rd030a/platform.gd"

func run() -> void:
	var world := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for variant in [10,11]:
		if OS.get_cmdline_user_args().size() and not str(variant) in OS.get_cmdline_user_args(): continue
		var kit := OemPlatform.assemble(world.scrap_supply,variant)
		check(kit.ok,kit.error)
		if not kit.ok: continue
		var machine: Dictionary = world.machines.describe(kit.parts[0])
		var body: RigidBody3D = machine.root
		if variant == 11:
			var graph: FasteningSystem = world.fastening
			var supply: ScrapSupply = world.scrap_supply
			# Same ordinary flat plates the player can bolt to moving feet.
			for island in machine.roots:
				island.global_position += Vector3.UP*.05
				graph.sync_body_transform(island)
			for leg in machine.roles[&"leg"]:
				var rig: Dictionary = leg.get_meta(&"oem_rig")
				var foot: InteractableObject = rig.joints.back()
				var sole: Vector3 = rig.datum.global_position
				var normal := foot.global_basis.y
				var recipe: Dictionary = supply.catalog[supply.catalog.find_custom(func(r): return r.recipe == "flat_plate_500mm")]
				var plate := supply.create_article(recipe,supply.next_id,Transform3D(foot.global_basis,sole+normal*.009))
				graph.sync_body_transform(plate)
				var bolt := graph.create_round(FasteningTool.GRADES[1])
				var issue := graph.install(bolt,sole+foot.global_basis.z*.07+normal*.025,-normal,.12)
				check(issue.is_empty() and graph.physics_root(plate)==foot,"Shoe installation "+issue)
				kit.parts.append(plate)
			machine = world.machines.describe(kit.parts[0])
		for i in 120: await physics_frame
		print("Initial up ",machine.cluster.global_basis.y.y," support ",machine.cluster.balance_duty)
		body.apply_central_impulse(Vector3.FORWARD*machine.mass_kg*.18)
		body.apply_torque_impulse(Vector3.RIGHT*machine.mass_kg*.035)
		var windows := [0.,0.,0.]
		var low := 1.
		for i in 360:
			await physics_frame
			windows[i/120] += body.angular_velocity.slide(Vector3.UP).length_squared()/120.
			low = minf(low,machine.cluster.global_basis.y.y)
		print("Bump ",variant," angular RMS ",windows.map(func(v): return sqrt(v))," up ",low)
		check(low>.90,"Remains standing")
		check(windows[2]<maxf(.0009,windows[0]*.25),"Rocking dissipates")
		for part in kit.parts: part.queue_free()
		await process_frame
	world.queue_free()
	await process_frame
	print("Settle: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
