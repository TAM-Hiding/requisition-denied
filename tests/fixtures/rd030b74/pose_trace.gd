extends "res://tests/validate_locomotion.gd"
## Run by absolute path from either imported checkout. Freeze Otis at the
## same level-ground origin and sample visual FK independently of Jolt.
func run() -> void:
	world = preload("res://scenes/locomotion_validation.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	configure_actor()
	await reset()
	var rig := actor.get_node("ICF01_Wayfarer") as WayfarerRig
	rig.set_process(false)
	for hz in [30,60,120]:
		var ankle := INF
		var knee := INF
		var split := 0.
		var rise := 0.
		var samples := 0
		var usec := 0
		rig.gait_phase = 0.
		actor.velocity = Vector3.ZERO
		movement.request_posture(OtisLocomotion.Posture.STANDING)
		rig.animate(1.,false,false)
		for phase in [1,2,2,1,0]:
			var walking: bool = phase==2 and movement.posture==2
			check(movement.request_posture(phase),"Pose "+str(phase))
			var phase_low := INF
			var start := actor.to_local(rig.core.global_position).y
			actor.velocity.z = -actor.movement_speed*movement.tuning.crawl_multiplier if walking else 0.
			for i in hz:
				var before := Time.get_ticks_usec()
				rig.animate(1./hz,false,false)
				usec += Time.get_ticks_usec()-before
				samples += 1
				if phase==2 and not walking:
					rise = maxf(rise,actor.to_local(rig.core.global_position).y-start)
				if walking:
					split = maxf(split,absf(rig.limbs[0].hand.global_position.y-rig.limbs[1].hand.global_position.y))
				for limb in rig.limbs:
					phase_low = minf(phase_low,mesh_clearance(limb.foot))
					ankle = minf(ankle,phase_low)
					knee = minf(knee,actor.to_local(limb.shin.global_position).y)
			if hz==60: print("Phase ",phase," moving ",walking," low mm ",phase_low*1000.)
		print("Trace %d Hz · sole %.2f mm · knee %.2f mm · split %.2f mm · rise %.2f mm · %.1f µs" %
			[hz,ankle*1000.,knee*1000.,split*1000.,rise*1000.,float(usec)/samples])
	world.queue_free()
	await frames(3)
	quit(int(failures>0))
