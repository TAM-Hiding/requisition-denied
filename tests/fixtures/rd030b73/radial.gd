extends "res://tests/fixtures/rd030b73/stride.gd"

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	var kit := OemPlatform.assemble(world.scrap_supply,4)
	check(kit.ok,"Build four-leg radial "+kit.error)
	if kit.ok:
		var machine: Dictionary = world.machines.describe(kit.parts[0])
		check(machine.roles.leg.size()==4,"Four independent cartridges")
		check(world.optics.pilot.start(machine.cluster).is_empty(),"Pilot radial")
		await drive(machine,"LR-1")
		for leg in machine.roles.leg:
			var rig: Dictionary = leg.get_meta(&"oem_rig")
			check(rig.family=="LR-1" and rig.has("leg_angles"),"Activated lateral axes on "+leg.name)
		world.optics.finish()
	world.queue_free()
	await process_frame
	print("Radial · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))
