extends "res://tests/fixtures/rd030b75/sprint.gd"
const Retrofit := preload("res://tests/fixtures/rd030b76/refit.gd")

func run() -> void:
	# Use the existing instrumented 72-tick run with the new receiver hardware.
	for kind in ["stock","paired"]:
		label = kind
		var packs: Array
		if label=="stock":
			world = preload("res://scenes/locomotion_validation.tscn").instantiate()
			root.add_child(world)
			current_scene = world
			configure_actor()
			for node in world.get_children():
				if node is StaticBody3D and node.name!="Floor": node.queue_free()
			frame = actor
		else:
			world = preload("res://scenes/facility.tscn").instantiate()
			root.add_child(world)
			current_scene = world
			while not world.world_ready: await physics_frame
			var plan := Retrofit.refit(world.scrap_supply,false,false)
			var kit := OemPlatform.assemble_plan(world.scrap_supply,plan,AABB(Vector3(-.575,0,-.75),Vector3(1.15,2.1,1.31)))
			check(kit.ok,"Assemble refit "+kit.error)
			if not kit.ok: break
			var machine: Dictionary = world.machines.describe(kit.parts[0])
			packs = machine.batteries
			frame = machine.cluster
			view = world.optics
			gait = world.robotics.gait
			rig = machine.roles.leg[0].get_meta(&"oem_rig")
			print("Sprint + ",packs.size()," service bay(s) ",machine.mass_kg," kg ",machine.continuous_w," W")
			if "dual" in OS.get_cmdline_user_args():
				check(packs.size()==2 and machine.continuous_w==7000. and is_equal_approx(machine.mass_kg,133.),"Matched mass and continuous supply")
			else:
				check(machine.batteries==[kit.parts.back()] and machine.continuous_w==8000. and is_equal_approx(machine.mass_kg,136.2),"Rated hardware present")
			check(view.pilot.start(frame).is_empty(),"Pilot through cassette bank")
		await frames(90)
		await straight(&"move_forward")
		await corner()
		await straight(&"move_right")
		if view:
			var draw := 0.0
			for pack: VehicleModule in packs:
				draw += pack.capacity_wh-pack.charge_wh
				check(pack.charge_wh < pack.capacity_wh and is_zero_approx(pack.peak_used_s),"Each pack supplies work within its continuous rating")
			print("Charged to traction and auxiliaries ",draw," Wh · peak budget used ",packs[0].peak_used_s," s")
			check(draw > 1.0,"Work debits the battery within continuous rating")
			view.finish()
		release_actions()
		world.queue_free()
		await process_frame
	print("Flat pack drive · %d checks · %d failures"%[checks,failures])
	quit(int(failures>0))
