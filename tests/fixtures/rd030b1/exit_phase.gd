extends "res://tests/fixtures/rd030b/gait.gd"
## Release during single and double support on the same floor.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for id in [10,11,12,15]:
		var planted := {}
		for ticks in [36,53,70,87]:
			var kit := OemPlatform.assemble(world.scrap_supply,id)
			check(kit.ok,"Kit %d %s" % [id,kit.error])
			if not kit.ok: break
			var machine: Dictionary = world.machines.describe(kit.parts[0])
			var vc: VehicleModule = machine.cluster
			check(world.optics.pilot.start(vc).is_empty(),"Pilot %d" % id)
			for i in 60: await physics_frame
			key(KEY_W,true)
			for i in ticks: await physics_frame
			var n: int = world.robotics.gait.supported
			planted[n] = true
			world.optics.finish()
			var duty := 0
			var low := 1.
			for i in 160:
				await physics_frame
				low = minf(low,vc.global_basis.y.y)
				if world.robotics.balancing(vc): duty += 1
			print("Kit %d · exit at %d ticks · %d planted · minimum up %.4f · powered %d/160" % [id,ticks,n,low,duty])
			check(duty>90 and low>.90 and world.robotics.balancing(vc),"Recover after release")
			check(machine.root.linear_velocity.length()<.15,"Machine stopped")
			for part in kit.parts: part.queue_free()
			for i in 3: await physics_frame
		check(planted.has(1) and planted.has(2),"Exercise both one-foot and two-foot release on %d" % id)
	world.queue_free()
	await process_frame
	print("Pilot exit phases · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
