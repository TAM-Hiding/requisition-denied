extends "res://tests/fixtures/rd030b75/sprint_pedestal.gd"
## Same Hall N stands and #54 endpoint assertions. Bolt a BS-04 on the RF-II
## service plate and latch an actual BP-04. Pass dual to match the
## original 24 kg and 7 kW using a side-by-side pair of Service packs.
static func refit(source: ScrapSupply, fitting: bool, left: bool) -> Array[Dictionary]:
	var plan := Bay.layout(source)
	if not fitting: plan.resize(8)
	var stock := {}
	for row in source.oem_catalog: stock[row.recipe] = row
	plan[1].entry = stock.oem_leg_lw2h_left
	plan[3].entry = stock.oem_leg_lw2h_right
	if left:
		for i in 10:
			plan[i].pose = plan[i].pose.rotated(Vector3.UP,.14)
		for index in [15,Bay.GUN]: plan[index].pose.origin.x *= -1.
		plan[15].bolt.x *= -1.
	var rear: Transform3D = plan[5].pose.translated_local(Vector3.DOWN*.008)
	if "dual" in OS.get_cmdline_user_args():
		for side: float in [-1.,1.]:
			var seat := rear.translated_local(Vector3.RIGHT*side*.120).rotated_local(Vector3.UP,PI*.5)
			var tray := {"entry":stock.oem_bs_03,"pose":seat,"bolt":Vector3(.145,.027,side*.098)}
			var index := 5 if side<0. else plan.size()
			if side<0.: plan[5] = tray
			else: plan.append(tray)
			plan.append({"entry":stock.oem_bp_03,"pose":seat.translated_local(Vector3.UP*.016),"socket":index})
		return plan
	plan[5] = {"entry":stock.oem_bs_04,"pose":rear,"bolt":Vector3(.185,.027,.123)}
	plan.append({"entry":stock.oem_bp_04,"pose":rear.translated_local(Vector3.UP*.016),"socket":5})
	return plan

func trial() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await wait_ticks(12)
	var plan := refit(world.scrap_supply,true,reverse_hand)
	var kit := OemPlatform.assemble_plan(world.scrap_supply,plan,Bay.bounds(),[PI/2,-PI/2])
	check(kit.ok,"Flat pack N order "+kit.error)
	if kit.ok:
		parts.assign(kit.parts)
		Bay.mark(parts[Bay.PANEL],0)
		Bay.mark(parts[Bay.BRACKET],1)
		var machine: Dictionary = world.machines.describe(parts[0])
		if "dual" in OS.get_cmdline_user_args():
			check(machine.batteries.size()==2 and machine.continuous_w==7000. and is_equal_approx(machine.mass_kg,137.65),"Two Service packs and trays")
		else:
			check(machine.batteries==[parts.back()] and machine.continuous_w==8000. and is_equal_approx(machine.mass_kg,140.85),"Real tray, charge and load")
		print("Sprint N retrofit ",machine.mass_kg," kg · ",machine.continuous_w," W")
		await work()
		tap(KEY_ESCAPE)
	world.queue_free()
	await process_frame
