extends "res://tests/fixtures/rd030b76/refit.gd"
## Same N workpiece. This time a keyed powered collet must do the work.
func trial() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await wait_ticks(12)
	var plan := refit(world.scrap_supply,true,reverse_hand)
	for item in world.scrap_supply.oem_catalog:
		if item.recipe==("oem_arm_ta1_left" if reverse_hand else "oem_arm_ta1_right"):
			plan[2 if reverse_hand else 4].entry = item
	var kit := OemPlatform.assemble_plan(world.scrap_supply,plan,Bay.bounds(),[PI/2,-PI/2])
	check(kit.ok,"Flat pack N order "+kit.error)
	if kit.ok:
		parts.assign(kit.parts)
		Bay.mark(parts[Bay.PANEL],0)
		Bay.mark(parts[Bay.BRACKET],1)
		var machine: Dictionary = world.machines.describe(parts[0])
		var tech := parts[2 if reverse_hand else 4] as VehicleModule
		check(tech in machine.roles.arm and tech.power_w==210. and tech.rated_capacity_kg==6.,"TA-1 mounted and wired")
		await work()
		check(pilot.arm==tech,"Uni-Bolt ran on technician arm")
		tap(KEY_ESCAPE)
	world.queue_free()
	await process_frame
