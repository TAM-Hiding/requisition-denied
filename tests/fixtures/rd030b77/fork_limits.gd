extends "res://tests/fixtures/rd030b77/fork.gd"
## Adverse stock placement is scripted before settling. All forces and
## commands after that point go through the ordinary carrier and pilot.

func link_up() -> bool:
	if exercise=="overload": return await super.link_up()
	if not await pilot_from_menu(world.machines.describe(vc)): return false
	await ticks(8)
	tap(KEY_V)
	await ticks(5)
	check(pilot.forks.active and pilot.forks.paired and not pilot.arm,"Paired after VC interaction")
	tap(KEY_Y)
	tap(KEY_C)
	return true

func play() -> void:
	var mass := pallet.mass+cargo.mass
	if exercise=="overload":
		var supply: ScrapSupply = world.scrap_supply
		var stock: Dictionary = supply.catalog.filter(func(entry): return entry.recipe=="flat_plate_750mm")[0]
		for t in DeliverySkid.arrangement(stock,6):
			var plate := supply.create_article(stock,supply.next_id,pallet.global_transform*t)
			plate.lock_rotation = false
			world.fastening.sync_body_transform(plate)
			mass += plate.mass
		cargo.global_position += Vector3.UP*.061
	else:
		cargo.global_position += pallet.global_basis.z*.206
	world.fastening.sync_body_transform(cargo)
	await ticks(85)
	start = vc.global_transform
	print("Pallet and stock ",mass," kg · actual ",pallet.to_local(cargo.global_position))
	if not await link_up(): return
	await enter()
	if exercise=="overload": await overload(mass)
	else: await adverse()

func overload(mass: float) -> void:
	check(mass>2*Fork.RATING,"Exceeds rated pair")
	var y := pallet.global_position.y
	press(KEY_I,true)
	await ticks(110)
	trace("Overload")
	print("Movement ",pallet.global_position.y-y," m · ",Fork.inspect_tine(parts[17])," · ",vc.global_basis.y.y)
	var floor := y-.11
	var edge := minf(pallet.to_global(Vector3(.74,-.11,0)).y,pallet.to_global(Vector3(-.74,-.11,0)).y)
	var data: Dictionary = world.vehicle_drive.configuration(vc)
	print("Axle rise ",vc.global_position.y-start.origin.y," · outer edge ",edge-floor," · grounded ",data.grounded," · ",data.wheel_loads)
	check(not pallet.fastened and edge-floor<.018,"Forward runner stays grounded")
	check(data.grounded<=4 and vc.global_basis.y.y<.995 and vc.global_position.y-start.origin.y>.1,"Overload unloads the rear and pitches the carrier")
	press(KEY_I,false)

func loads() -> Vector2:
	var reactions: Dictionary = world.vehicle_drive.configuration(vc).wheel_loads
	var total := Vector2.ZERO
	for id in [6,7,8,9,11,12,19,21]:
		var side := 0 if id in [6,7,11,19] else 1
		total[side] += reactions.get(String(parts[id].definition.object_id),0.)
	return total

func adverse() -> void:
	var at := pallet.global_position
	press(KEY_O,true)
	await ticks(62)
	trace("Runner")
	print("Right ",Fork.inspect_tine(parts[17]))
	for part in [blade,parts[17]]:
		check(absf(Fork.position(part).x)>.055 and "STALL" in Fork.inspect_tine(part),"Runner obstructs spacing")
	press(KEY_O,false)
	await hold(KEY_U,55)
	await ticks(20)
	check(pallet.global_position.distance_to(at)<.03,"No ejection by opposing loads")
	var unloaded := loads()
	press(KEY_I,true)
	await ticks(84)
	tap(KEY_M)
	await ticks(5)
	check(pilot.engineering and not pilot.forks.active,"M interrupts motors")
	var held := Fork.position(blade)
	# Suspension alternates lightly loaded patches while parked. Integrate
	# the reaction across a full second, including zero-force contacts.
	var loaded := Vector2.ZERO
	for i in 60:
		await physics_frame
		loaded += loads()/60.
	var lateral := loaded.y-loaded.x-(unloaded.y-unloaded.x)
	print("Wheel loads ",unloaded," N → ",loaded," N · lateral ",lateral," N")
	trace("Offset")
	check(held.distance_to(Fork.position(blade))<.01,"Brake after engineering switch")
	check(pallet.global_position.y-at.y>.135 and pallet.to_local(cargo.global_position).z>.16,"Lift with off-centre load")
	check(lateral>24. and not cargo.fastened,"Asymmetric reaction through chassis")
	press(KEY_I,false)
	tap(KEY_M)
	await ticks(4)
	tap(KEY_V)
	await hold(KEY_K,94)
	await ticks(24)
	tap(KEY_TAB)
	await hold(KEY_I,12)
	await ticks(5)
	check(Fork.position(blade).y>.025 and Fork.position(parts[17]).y<.005,"Single left")
	tap(KEY_TAB)
	tap(KEY_TAB)
	check(not pilot.forks.paired,"Reject uneven carriage")
	await hold(KEY_K,23)
	tap(KEY_TAB)
	tap(KEY_TAB)
	check(pilot.forks.paired,"Re-pair aligned carriage")
	press(KEY_I,true)
	await ticks(6)
	remove_arm(parts[17])
	await ticks(18)
	press(KEY_I,false)
	trace("Right detached")
	check(not pilot.forks.paired and not pilot.forks.active,"Missing tine ends synchronized jog")
	check(not parts[17].fastened and parts[17].get_meta(&"oem_rig").input.is_zero_approx(),"Detached mast passive")
	tap(KEY_V)
	press(KEY_SHIFT,true)
	var initial := Fork.position(blade)
	await hold(KEY_I,40)
	press(KEY_SHIFT,false)
	var travel := Fork.position(blade).y-initial.y
	print("Single fine travel ",travel)
	check(travel>.015 and travel<.035,"Fine single operation")
	remove_arm(blade)
	await ticks(12)
	tap(KEY_V)
	check(not pilot.forks.available() and not pilot.forks.active and not "Fork lift" in world.machines.describe(vc).capabilities,"Physical removal revokes controls")

func remove_arm(part: VehicleModule) -> void:
	var graph: FasteningSystem = world.fastening
	check(graph.remove(graph.incident(part)[0].bolts[0]),"Remove actual cartridge bolt")
