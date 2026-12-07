extends "res://tests/validate_industrial_lifts.gd"

func run() -> void:
	if not OS.get_environment("RD_SKID_EVIDENCE").is_empty():
		RenderingServer.render_loop_enabled = false
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	hall = facility.get_node("EngineeringTestHall")
	crane = facility.overhead_crane
	supply = facility.scrap_supply
	while not facility.world_ready:
		await physics_frame
	for entry in supply.catalog:
		if DeliverySkid.supports(entry):
			for qty in [1,5,6,7,12]:
				var plan := DeliverySkid.plan(entry,qty)
				check(plan.size() == qty+1 and plan[0].entry.recipe == DeliverySkid.ID,
					"%s %d-piece plan contains a dedicated skid and the right quantity" % [entry.recipe,qty])
	check(DeliverySkid.plan(supply.catalog[0],12).is_empty() and DeliverySkid.plan(lookup("flat_plate_500mm"),13).is_empty(),
		"Unsupported stock or excess quantities do not produce an incomplete skid")
	await exercise("square_tube_1250mm",true)
	await exercise("flat_plate_750mm",false)
	facility.queue_free()
	await frames(3)
	print("RD-022A fabrication skid: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func lookup(recipe: String) -> Dictionary:
	for entry in supply.catalog:
		if entry.recipe == recipe:
			return entry
	return {}

func deliver(entry: Dictionary) -> Array[InteractableObject]:
	var bodies: Array[InteractableObject] = []
	var delivery := supply.request_delivery(supply.catalog.find(entry),12,"pallet")
	check(delivery.ok, "Material terminal accepts this full skid: " + delivery.error)
	if delivery.ok:
		bodies.append(delivery.pallet)
		bodies.append_array(delivery.parts)
	return bodies

func exercise(recipe: String, lift: bool) -> void:
	var entry := lookup(recipe)
	var articles := deliver(entry)
	check(articles.size() == 13,"Complete order supplies twelve articles and one skid")
	if articles.size() != 13:
		return
	var skid: InteractableObject = articles.pop_front()
	var ids := {}
	var payload := 0.0
	for article in articles:
		ids[WorldEntities.id_for(article)] = true
		payload += article.mass
	check(ids.size() == 12 and not ids.has(WorldEntities.id_for(skid)) and not skid.fastened,"Every loose article and skid has its own serial")
	await frames(210)
	check(skid.sleeping and articles.all(func(a: InteractableObject)->bool: return a.sleeping and a.assembly_root() == a),
		"Independent material and skid settle and sleep")
	var shift := 0.0
	var sink := 0.0
	var intended := DeliverySkid.arrangement(entry,12)
	for index in articles.size():
		var relative := skid.to_local(articles[index].global_position)
		var offset := relative-intended[index].origin
		shift = maxf(shift,Vector2(offset.x,offset.z).length())
		sink = maxf(sink,-offset.y)
	check(shift < 0.018 and sink < 0.012, "Full %s stack rests within its intended support footprints" % recipe)
	print("%s skid %.2f kg cargo %.2f kg settle %.2f mm horizontal / %.2f mm vertical" % [recipe,skid.mass,payload,shift*1000,sink*1000])
	await photo(skid,recipe.trim_suffix("mm"),Vector3(1.46,0.86,1.37))
	if lift:
		var center := skid.to_global(Vector3.UP*0.11)
		await stage_empty_hook(center)
		var a := skid.to_global(Vector3(0,0.11,-0.477))
		var b := skid.to_global(Vector3(0,0.11,0.477))
		var issue := crane.attach_load(skid,a,skid,b)
		check(issue.is_empty(),"Both painted side rails accept ordinary bridle pickups: "+issue)
		var start := skid.global_position
		var before: Array[Vector3] = []
		for article in articles:
			before.append(skid.to_local(article.global_position))
		crane.adjust_hook_steps(13,false)
		await frames(240)
		shift = 0.0
		for i in articles.size():
			shift = maxf(shift,skid.to_local(articles[i].global_position).distance_to(before[i]))
		print("Loaded skid lift %.3f m drift %.3f m A/B %.0f/%.0f N" %
			[skid.global_position.y-start.y,shift,crane.rigging.first_tension_n,crane.rigging.second_tension_n])
		check(skid.global_position.y-start.y>0.95 and shift < 0.07,"A slow vertical bridle lift carries all twelve unfastened tubes")
		var load_weight := (skid.mass + payload) * 9.80665
		var vertical := absf(crane.rigging.hook_impulse.y) * Engine.physics_ticks_per_second
		check(is_equal_approx(crane.rigging.load_mass_kg, skid.mass) and absf(vertical - load_weight) < 0.05 * load_weight,
			"Loose material bears on the frame through physical contact and reaches the hook once")
		var suspended := WorldPersistence.capture(facility)
		check(suspended.ok and WorldPersistence.validate(suspended.data).is_empty(),
			"Skid, both sling legs and all twelve free cargo bodies make a valid suspended checkpoint")
		await photo(skid,"loaded-lift",Vector3(1.75,0.88,2.01))
		crane.adjust_hook_steps(-13,false)
		await frames(240)
		crane.detach_load()
		await frames(60)
	if not lift:
		var full := WorldPersistence.capture(facility)
		check(full.ok and WorldPersistence.validate(full.data).is_empty(), "Full loose delivery validates for an ordinary checkpoint")
		await unload(articles[11], skid, 1.08)
		await unload(articles[9], skid, -1.08)
		await frames(130)
		var removed_count := 0
		for article in articles:
			if absf(skid.to_local(article.global_position).x) > 0.90:
				removed_count += 1
		check(removed_count == 2, "Two plates leave the skid while ten stay in their stacks")
		await photo(skid,"partial-stock",Vector3(1.98,1.16,2.03))
		var saved := WorldPersistence.capture(facility)
		check(saved.ok, "Partially unloaded skid captures without temporary cargo ownership")
		if saved.ok:
			var data: Dictionary = JSON.parse_string(JSON.stringify(saved.data,"",false,true))
			var skid_id := WorldEntities.id_for(skid)
			var transforms := {}
			for article in articles:
				transforms[WorldEntities.id_for(article)] = article.global_transform
			facility.free()
			await process_frame
			facility = preload("res://scenes/facility.tscn").instantiate()
			facility.pending_world = data
			root.add_child(facility)
			current_scene = facility
			var issue: String = await facility.world_restored
			check(issue.is_empty(),"Fresh Facility rebuilds the stock and the skid: " + issue)
			if issue.is_empty():
				skid = WorldEntities.resolve(facility,skid_id)
				check(skid != null and skid.get_meta(&"stock_recipe") == DeliverySkid.ID,
					"Skid restores its own geometry recipe and stable serial")
				for id in transforms:
					var part := WorldEntities.resolve(facility,id) as InteractableObject
					check(part != null and part.global_transform.is_equal_approx(transforms[id]) and not part.fastened,
						"Each loaded and removed article restores separately at its own saved pose")
			return
	for article in articles:
		article.queue_free()
	skid.queue_free()
	await frames(5)

func unload(piece: InteractableObject, skid: InteractableObject, destination_x: float) -> void:
	var actor := facility.get_node("Otis") as OtisController
	actor.global_position = skid.to_global(Vector3(0,0.0,1.35))
	actor.camera.look_at(piece.global_position)
	var hand := actor.placement
	hand.press_drop(0)
	hand.advance_drop(PrecisionPlacement.HOLD_THRESHOLD_USEC)
	hand.release_drop(PrecisionPlacement.HOLD_THRESHOLD_USEC + 1)
	var acquired := hand.is_grabbing() and hand.fastening_workpiece() == piece
	check(acquired, "G acquires an exposed individual article: "+hand.last_grab_feedback)
	if not acquired:
		return
	hand.pin_workpiece()
	hand._world_anchor += Vector3.UP*0.45
	for tick in 75:
		hand.update_preview(1.0/60.0)
	hand._world_anchor = skid.to_global(Vector3(destination_x,0.55,0))
	for tick in 100:
		hand.update_preview(1.0/60.0)
	hand.press_drop(0)
	hand.release_drop(1000)
	check(not hand.is_active() and piece.state == InteractableObject.State.WORLD, "A G tap releases the same article clear of its neighbors")
	await frames(60)

func photo(subject: InteractableObject, tag: String, offset: Vector3) -> void:
	var path := OS.get_environment("RD_SKID_EVIDENCE")
	if path.is_empty() or DisplayServer.get_name() == "headless":
		return
	var ui := facility.get_node("InteractionUI") as CanvasLayer
	ui.hide()
	var cam := Camera3D.new()
	facility.add_child(cam)
	cam.fov = 44
	cam.near = 0.02
	cam.global_position = subject.global_position + offset
	cam.look_at(subject.global_position + Vector3.UP * (0.42 if tag == "loaded-lift" else 0.09))
	cam.make_current()
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(path.path_join(tag+".webp"),false,0.91)
	RenderingServer.render_loop_enabled = false
	cam.queue_free()
	ui.show()
