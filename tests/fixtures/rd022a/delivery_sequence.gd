extends "res://tests/fixtures/rd022/vehicle_sequence.gd"
## Starts from bytes published by the unmodified RD-022 CRT.
var created_ms := Time.get_ticks_msec()
var crops := {}
var supply: Node
var hall: Node3D

func read_origin(body: InteractableObject) -> Array:
	for mesh in body.find_children("*","MeshInstance3D",true,false):
		if mesh.material_override is ShaderMaterial and mesh.material_override.shader == ScrapSupply.STOCK_SHADER:
			return InventoryItem.vector_array(mesh.material_override.get_shader_parameter("pattern_origin"))
	return []

func sample(tag: String) -> void:
	var rendered := DisplayServer.get_name() != "headless"
	var prior := get_viewport().get_camera_3d()
	if rendered:
		if not is_instance_valid(observer):
			observer = Camera3D.new()
			scene.add_child(observer)
		var center := hall.to_global(ScrapSupply.INDUSTRIAL_PAD+Vector3.UP*0.55)
		observer.global_position = center+Vector3(4.6,3.0,5.0)
		observer.look_at(center)
		observer.make_current()
	RenderingServer.render_loop_enabled = rendered
	var times: Array[int] = []
	var sampled_bodies: Array[RigidBody3D] = []
	var reporter_limits := {}
	for item in scene.find_children("*","RigidBody3D",true,false):
		if item is InteractableObject and item.has_meta(ScrapSupply.PROVENANCE) and not item.freeze:
			sampled_bodies.append(item)
	var pairs := 0
	var active := 0
	var draws := 0
	for i in 48:
		var then := Time.get_ticks_usec()
		if rendered: await RenderingServer.frame_post_draw
		else: await frames(1)
		if i < 8: continue
		times.append(Time.get_ticks_usec()-then)
		pairs = maxi(pairs,PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_COLLISION_PAIRS))
		active = maxi(active,PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_ACTIVE_OBJECTS))
		draws = maxi(draws,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	if rendered and is_instance_valid(prior): prior.make_current()
	times.sort()
	var asleep := 0
	var moving := 0
	for item in scene.find_children("*","RigidBody3D",true,false):
		if item is InteractableObject and item.has_meta(ScrapSupply.PROVENANCE) and not item.freeze and not item.fastened:
			if item.sleeping: asleep += 1
			else: moving += 1
	observations[tag] = {"median_ms":times[20]/1000.0,"p95_ms":times[37]/1000.0,"collision_pairs":pairs,"active_bodies":active,"draw_calls":draws,"sleeping_loose":asleep,"awake_loose":moving}
	RenderingServer.render_loop_enabled = false
	# Jolt currently returns zero for the global collision-pair counter. Sample
	# its per-body manifolds separately after the uninstrumented timing window.
	for item in sampled_bodies:
		reporter_limits[item] = item.max_contacts_reported
		item.max_contacts_reported = 12
	var observed_pairs := {}
	for i in 6:
		await frames(1)
		for item in sampled_bodies:
			var state := PhysicsServer3D.body_get_direct_state(item.get_rid())
			if state == null: continue
			for j in state.get_contact_count():
				var a := item.get_instance_id()
				var b := state.get_contact_collider_id(j)
				observed_pairs["%d/%d"%[mini(a,b),maxi(a,b)]] = true
	for item in sampled_bodies:
		item.max_contacts_reported = reporter_limits[item]
	observations[tag].stock_contact_pairs = observed_pairs.size()

func recipe(title: String) -> int:
	for i in supply.catalog.size():
		if supply.catalog[i].title == title: return i
	return -1

func record_group(result: Dictionary, amount: int) -> Array:
	if not check(result.get("ok",false) and result.parts.size()==amount,"Complete material transaction: "+str(result.get("error",""))):
		return []
	var group: Array = ids(result.parts)
	for part in result.parts:
		var id := WorldEntities.id_for(part)
		var origin := read_origin(part)
		check(not crops.has(id) and origin.size()==3,"Individually identified steel finish "+id)
		crops[id] = origin
	return group

func relocate(body: InteractableObject, target: Vector3) -> void:
	var pose := Transform3D(Basis.IDENTITY,target)
	actor.equipment.restore_world(body,pose,false)
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	scene.fastening.sync_body_transform(body)

func write_manual() -> void:
	var start := Time.get_ticks_usec()
	check(save_manual(),"Manual checkpoint round trip")
	observations.publish_and_reopen_ms = (Time.get_ticks_usec()-start)/1000.0

func verify_articles(data: Dictionary) -> void:
	var seen := {}
	for id in data.finishes:
		var part := claimed(id)
		check(part!=null and not seen.has(part) and read_origin(part)==data.finishes[id],"Restore unique stock and shader origin "+id)
		seen[part] = true
	check(claimed(data.skid)!=null and String(claimed(data.skid).get_meta(&"stock_recipe"))=="fabrication_stock_skid","Restore skid identity")
	var pallet := claimed(data.skid)
	var aboard := 0
	for id in data.packed:
		var q := pallet.to_local(claimed(id).global_position)
		if absf(q.x)<0.90 and absf(q.z)<0.70 and q.y>0 and q.y<1: aboard += 1
	observations.skid_articles = aboard
	check(aboard==(data.packed.size() if stage in ["unload","backup"] else data.packed.size()-2),"Expected independent articles physically aboard skid")
	check(crane.rigged_body()!=null and WorldEntities.id_for(crane.rigged_body())=="RD-SCRAP-9","Original suspended cart remains on real crane")
	if stage in ["restore","recovery"]:
		var deck := claimed(data.deck)
		var offset := deck.to_local(claimed(data.packed[0]).global_position)
		observations.deck_cargo_offset = InventoryItem.vector_array(offset)
		check(absf(offset.x)<0.38 and absf(offset.z)<0.22 and offset.y>0.0 and offset.y<0.20,"Transported loose tube restored on deck")
		check(claimed(data.packed[1]).global_position.distance_to(hall.to_global(Vector3(3,0.06,6)))<0.40,"Independent unloaded tube restored on hall floor")
		check(claimed(data.loose[0]).global_position.distance_to(hall.to_global(Vector3(3,0.06,5)))<0.40,"Individually removed flat bar restores separately from pile")
	check(scene.fastening.installed_count()==int(data.original_bolts if stage=="backup" else data.bolts),"Preserve all fabrication bolts")

func get_group(title: String, amount: int, mode: String) -> Dictionary:
	var start := Time.get_ticks_usec()
	var result: Dictionary = supply.request_delivery(recipe(title),amount,mode,false)
	observations[mode+"_request"] = {"wall_ms":(Time.get_ticks_usec()-start)/1000.0,"probes":result.get("probes",-1),"quantity":amount}
	return result

func vehicle_phase() -> void:
	supply = scene.scrap_supply
	hall = scene.get_node("EngineeringTestHall")
	observations.boot_through_menu_ms = Time.get_ticks_msec()-created_ms
	var data := journal()
	if stage=="delivery":
		check(crane.rigging.first_tension_n>=0 and crane.rigged_body()!=null,"Legacy bridle, owner and vehicle restore")
		await sample("archived_world")
		var result := get_group("Short flat bar",12,"loose")
		data.loose = record_group(result,12)
		if data.loose.is_empty(): return
		await frames(90)
		await sample("loose_12")
		result = get_group("Short square tubing",8,"pallet")
		data.packed = record_group(result,8)
		if data.packed.is_empty(): return
		data.skid = WorldEntities.id_for(result.pallet)
		await frames(120)
		await view(result.pallet.global_position,Vector3(1.8,1.2,1.8),"loaded-skid")
		await sample("loaded_skid_and_pile")
		await terminal_group(data)
		await frames(90)
		await sample("multiple_piles")
		if not data.has("extra"): return
		data.finishes = crops
		data.bolts = scene.fastening.installed_count()
		data.original_bolts = data.bolts
		write_journal(data)
		write_manual()
	else:
		verify_articles(data)
		if stage=="unload":
			# Keep the archived rigged chassis in service. A separate ground cart
			# receives a real independent article taken from the skid.
			var cart := await operate_rack()
			if not check(cart.get("ok",false),"Build second carrier: "+str(cart.get("error",""))): return
			data.seat = WorldEntities.id_for(cart.seat)
			data.cluster = WorldEntities.id_for(cart.cluster)
			data.deck = WorldEntities.id_for(cart.plates.back())
			data.bolts = scene.fastening.installed_count()
			relocate(claimed(data.packed[0]),cart.plates.back().to_global(Vector3(0,0.065,0)))
			relocate(claimed(data.packed[1]),hall.to_global(Vector3(3,0.06,6)))
			relocate(claimed(data.loose[0]),hall.to_global(Vector3(3,0.06,5)))
			await frames(120)
			await begin_seat(data)
			if not check(actor.vehicle_seated,"Ground cart occupied"): return
			var original: Vector3 = claimed(data.packed[0]).global_position
			key(KEY_D,true)
			await frames(42)
			key(KEY_D,false)
			key(KEY_SPACE,true)
			await frames(70)
			key(KEY_SPACE,false)
			observations.cargo_travel_m = claimed(data.packed[0]).global_position.distance_to(original)
			check(observations.cargo_travel_m>0.08,"Loose tube transported on deck")
			await sample("occupied_loaded_transport")
			await view(claimed(data.deck).global_position,Vector3(1.8,1.05,2),"working-carrier")

			data.charge = cart.batteries[0].charge_wh
			data.battery = WorldEntities.id_for(cart.batteries[0])
			write_journal(data)
			write_manual()
		elif stage=="restore":
			check(actor.vehicle_seated and WorldEntities.id_for(scene.vehicle_operation.seat)==data.seat,"Seated loaded carrier recovered")
			check(absf(claimed(data.battery).charge_wh-float(data.charge))<0.05,"Recover battery energy")
			key(KEY_F,true)
			key(KEY_F,false)
			await frames(4)
			await view(claimed(data.skid).global_position,Vector3(1.2,1.1,1.4),"partial-skid")
			var cluster := claimed(data.cluster)
			var goal := cluster.global_position+Vector3(0,0,-1.4)
			scene.vehicle_operation.assign(cluster,"go",goal)
			await sample("autonomous_loaded_transport")
			await development_recovery()
		elif stage=="recovery":
			check(not actor.vehicle_seated and scene.vehicle_operation.assignments.has(claimed(data.cluster)),"Recovery restores later autonomous controller")
		elif stage=="backup":
			check(not actor.vehicle_seated and claimed(data.cluster)==null,"Backup restores earlier full stock delivery")
			await congested_bay()

func congested_bay() -> void:
	# Construct a deliberately crowded upper bay; the clear floor alone should
	# not authorize a transaction once the bounded enclosure scan saturates.
	var box := BoxShape3D.new()
	box.size = Vector3.ONE*0.03
	var origin := hall.to_global(ScrapSupply.INDUSTRIAL_PAD)
	for i in 260:
		var body := StaticBody3D.new()
		var collider := CollisionShape3D.new()
		collider.shape = box
		body.add_child(collider)
		scene.add_child(body)
		body.global_position = origin+Vector3(float(i%20)*0.14-1.4,4.0+float(i/20)*0.13,0)
	await frames(3)
	var previous: int = supply.next_id
	var start := Time.get_ticks_usec()
	var result: Dictionary = supply.request_delivery(recipe("Small flat plate"),4,"loose",false)
	observations.congestion = {"probes":result.probes,"wall_ms":(Time.get_ticks_usec()-start)/1000.0,"feedback":result.error}
	check(not result.ok and result.probes<=4 and supply.next_id==previous and result.parts.is_empty(),"Saturated enclosure scan fails within four probes without consuming IDs")

func terminal_group(data: Dictionary) -> void:
	var term: TerminalInteraction = scene.scrap_session
	var rack := scene.get_node("DevelopmentScrapRack") as Node3D
	actor.global_position = Vector3(rack.global_position.x,0.03,rack.global_position.z-1.25)
	actor.camera.look_at(rack.global_position)
	await frames(8)
	if not check(term.enter(),"Access real stock terminal"): return
	await frames(28)
	var panel: Node = term.scrap_panel
	var from: int = supply.next_id
	panel.stock.select(recipe("Small flat plate"))
	panel.select_stock(recipe("Small flat plate"))
	await get_tree().process_frame
	await get_tree().process_frame
	press(panel,"4")
	await get_tree().process_frame
	await get_tree().process_frame
	check(supply.next_id==from and panel.quantity==4,"Quantity control changes count without dispensing")
	press(panel,"LOOSE")
	await get_tree().process_frame
	check(supply.next_id==from and panel.delivery_mode=="loose","Mode control changes delivery without dispensing")
	if DisplayServer.get_name() != "headless":
		RenderingServer.render_loop_enabled = true
		for draw in 3: await RenderingServer.frame_post_draw
	await photograph("delivery-quantity")
	press(panel,panel.dispense_button.text)
	await frames(4)
	data.extra = []
	for i in range(from,supply.next_id):
		var id := "RD-SCRAP-%d"%i
		data.extra.append(id)
		crops[id] = read_origin(claimed(id))
	check(data.extra.size()==4,"Physical terminal delivered exactly four loose plates: "+panel.feedback.text)
	term.leave()
