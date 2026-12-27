extends "res://tests/fixtures/rd030b1/pickup.gd"
## The minimum seed depends only on the first manufacturing draw. Use the
## actual Facility loadout and the normal grab path for each catalog entry.
func run() -> void:
	var weakest := INF
	var lowest_seed := 0
	for id in 4096:
		var lift := AndroidChassis.generate(id, true).base(AndroidChassis.Attribute.LIFT_KG)
		if lift < weakest:
			weakest = lift
			lowest_seed = id
	world = preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = lowest_seed
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	graph = world.fastening
	actor = world.get_node("Otis")
	actor.set_physics_process(false)
	var p := actor.placement
	p.set_physics_process(false)
	center = world.get_node("EngineeringTestHall").to_global(Vector3(2,2,5))
	print("Starter seed %d · chassis %.5f kg · gear %.2f kg · centered %.5f kg · 1 m offset %.2f kg" % [
		lowest_seed,p.lift_capacity(),p.carried_gear_kg(),p.available_capacity(),p.available_capacity(1.)])
	check(is_equal_approx(p.carried_gear_kg(),3.4),"Normal starting equipment includes the holstered tool")
	check(p.available_capacity() >= 75. and p.available_capacity(1.) < 60.,"Usable centered lift and leverage penalty")
	var record: Dictionary = WorldEnvironmentState.capture(world).otis
	check(record.build_revision == 3 and AndroidChassis.decode_build(record.build,record.build_revision)
		== PackedFloat64Array(record.build),"New Otis saves its exact V3 roll")
	var trial: Array = record.build.duplicate()
	for kg in [78.5,80.5,78.49,80.51]:
		trial[0] = kg
		check(AndroidChassis.decode_build(trial,3).is_empty() == (kg < 78.5 or kg > 80.5),
			"Validate V3 actuator endpoints and reject out-of-spec builds at %.2f kg" % kg)
	var catalog: Array = world.scrap_supply.vehicle_catalog + world.scrap_supply.oem_catalog
	var lifted := 0
	for row in catalog:
		var part := stock(row.recipe,center)
		for member in graph.articulated_members(part):
			graph.sync_body_transform(member)
		var target := graph.active_shapes(part)[0] as CollisionShape3D
		var aimed := aim_member(part,target.global_position)
		var grabbed := aimed and p.begin_world(part)
		var free := grabbed and not p.is_supported_grab()
		check(free, row.recipe+" lift "+p.last_grab_feedback)
		if free:
			lifted += 1
			check(is_equal_approx(p.suspended_mass_kg(),row.mass),row.recipe+" carries all rated mass")
			check(p.confirm(),row.recipe+" release")
		p.cancel()
		part.queue_free()
		await physics_frame
	print("Catalog lifts %d/%d" % [lifted,catalog.size()])
	check(world.scrap_supply.vehicle_catalog.size()==14 and world.scrap_supply.oem_catalog.size()==44
		and lifted==58,"Lift all 14 vehicle and 44 OEM components including five pack and receiver pairs")
	check(actor.equipment.pick_up(world.bolt_tool).ok,"Carry second tool")
	print("Extra tool · %.2f kg spare" % p.available_capacity())
	var heavy := stock("veh_battery_3",center)
	check(aim_member(heavy,graph.active_shapes(heavy)[0].global_position) and p.begin_world(heavy)
		and p.is_supported_grab() and not heavy.freeze,"Extra equipment can still force supported handling")
	p.cancel()
	heavy.queue_free()
	world.queue_free()
	for tick in 3: await physics_frame
	print("RD-030B.5 capacity · %d checks, %d failures" % [checks, failures])
	quit(int(failures>0))
