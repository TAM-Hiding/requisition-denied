extends "res://tests/validate_locomotion.gd"

func shelf(at: Vector3, size: Vector3) -> StaticBody3D:
	var support := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	support.add_child(shape)
	world.add_child(support)
	support.global_position = at
	return support

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.get("world_ready"): await physics_frame
	configure_actor()
	var start: Vector3 = world.get_node("EngineeringTestHall").to_global(Vector3(2,.03,5))
	var center := start + Vector3(0,.87,-.795)
	var bracket := shelf(center-Vector3.UP*.459,Vector3(.15,.9,.15))
	await frames(2)
	var supply: ScrapSupply = world.get("scrap_supply")
	var graph: FasteningSystem = world.get("fastening")
	var plate: InteractableObject
	for row in supply.catalog:
		if row.recipe == "flat_plate_750mm":
			plate = supply.create_article(row,supply.next_id,Transform3D(Basis.IDENTITY,center))
	graph.sync_body_transform(plate)
	var issue := graph.install(graph.create_round(FasteningTool.GRADES[1]),center+Vector3.UP*.035,Vector3.DOWN,.10)
	check(issue.is_empty() and graph.physics_root(plate)==bracket,"Bolted deck "+issue)
	if not issue.is_empty(): quit(1); return
	for yaw in [0.,35.,-35.]:
		await reset(start)
		actor.rotation.y = deg_to_rad(yaw)
		for pitch in [-68.,0.,28.]:
			actor.camera.rotation.x = deg_to_rad(pitch)
			var candidate := movement.ledge_candidate()
			check(candidate.get("support")==bracket,"Deck yaw %s pitch %s" % [yaw,pitch])
		jump_event()
		await frames(3)
		check(movement.climbing,"Space starts deck climb")
		await frames(75)
		check(actor.is_on_floor() and absf(actor.global_position.y-center.y)<.04,"On deck")
	await reset(start)
	var roof := shelf(center+Vector3.UP*1.22,Vector3(1.2,.12,.5))
	await frames(2)
	check(movement.ledge_candidate().is_empty(),"Blocked headroom")
	roof.queue_free()
	await frames(2)
	check(graph.remove(graph.incident(plate)[0].bolts[0]),"Release plate")
	plate.queue_free()
	bracket.queue_free()
	await frames(3)
	var narrow := shelf(center,Vector3(1,.04,.09))
	await frames(2)
	check(movement.ledge_candidate().is_empty(),"Insufficient standing depth")
	narrow.queue_free()
	var platform := shelf(center,Vector3(1,.05,.43))
	await frames(2)
	check(movement.try_climb(),"Open fixed walkway")
	await frames(72)
	check(actor.is_on_floor() and actor.global_position.y>center.y,"Walkway landing")
	platform.queue_free()
	world.queue_free()
	await frames(3)
	print("Plate traversal · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
