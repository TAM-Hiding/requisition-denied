extends "res://tests/fixtures/rd022/vehicle_sequence.gd"

func key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	get_viewport().push_input(event,true)

func vehicle_phase() -> void:
	var op: VehicleOperation = scene.vehicle_operation
	var drive: VehicleDrive = scene.vehicle_drive
	var ui := scene.get_node("InteractionUI")
	var witness := journal()
	if stage=="legacy":
		check(actor.vehicle_seated and op.controller!=null,"Published RD022B custom seated cart")
		witness.cluster = WorldEntities.id_for(op.controller)
		witness.seat = WorldEntities.id_for(op.seat)
		write_journal(witness)
	var cluster: VehicleModule = claimed(witness.cluster)
	var body := cluster.assembly_root() as RigidBody3D
	var config := drive.configuration(cluster)
	check(op.keys.is_empty() and config.translation==Vector2.ZERO and config.yaw==0,"Cold start restores no control input")
	if stage in ["legacy","park","neutral"]:
		check(actor.vehicle_seated and WorldEntities.id_for(op.seat)==witness.seat,"Stable operator and custom seat")
	match stage:
		"legacy":
			check(cluster.parking_brake,"Stationary grounded legacy controller defaults to Park")
			key(KEY_P,true)
			key(KEY_P,false)
			await frames(15)
			check(cluster.parking_brake and drive.configuration(cluster).operating_state=="Parked","Seated P physically parks")
			await photograph("parked")
			# Publish during the input edge, before the first drive physics step.
			key(KEY_W,true)
			check(op.keys.has("forward"),"Live held input present before save")
			save_manual()
		"park":
			check(cluster.parking_brake,"Park survives process exit and Continue")
			check(drive.configuration(cluster).operating_state=="Parked","Park status restored")
			key(KEY_ESCAPE,true)
			key(KEY_ESCAPE,false)
			await frames(3)
			press(ui.operator_menu,"Neutral")
			await frames(3)
			check(not cluster.parking_brake,"Seated Neutral button releases parking")
			await photograph("operator-controls-neutral")
			press(ui.operator_menu,"Resume driving")
			await frames(2)
			save_manual()
		"neutral":
			check(not cluster.parking_brake and config.operating_state=="Neutral","Explicit Neutral restored")
			key(KEY_ESCAPE,true)
			key(KEY_ESCAPE,false)
			await frames(3)
			check(ui.operator_menu_message.text.contains("Neutral") and not drive.configuration(cluster).brake,"Opening Esc preserves explicit Neutral")
			press(ui.operator_menu,"Resume driving")
			await frames(3)
			check(drive.configuration(cluster).operating_state=="Neutral","Resume does not brake a towable cart")
			key(KEY_F,true)
			key(KEY_F,false)
			await frames(2)
			check(not actor.vehicle_seated and not cluster.parking_brake,"Explicit Neutral survives ordinary dismount")
			actor.global_position = TERMINAL_SPOT
			body.apply_central_impulse(Vector3.RIGHT*body.mass*0.85)
			await frames(1)
			observations.speed_mps = body.linear_velocity.length()
			check(observations.speed_mps>0.4,"Unoccupied Neutral cart actually moving")
			save_manual()
		"moving":
			observations.speed_mps = body.linear_velocity.length()
			check(not actor.vehicle_seated and not cluster.parking_brake and observations.speed_mps>0.25,"Neutral momentum survives cold restore")
			var saved := WorldPersistence.load_candidate()
			if not check(saved.ok,"Checkpoint integrity"): return
			var corrupt: Dictionary = saved.data.duplicate(true)
			corrupt.entities.records[witness.cluster].parking_brake = 1
			check(not WorldPersistence.validate(corrupt).is_empty(),"Reject nonboolean park state")
			corrupt = saved.data.duplicate(true)
			corrupt.entities.records[witness.seat].parking_brake = true
			check(not WorldPersistence.validate(corrupt).is_empty(),"Reject Park on non-controller")
			op.select_parking(cluster,true)
			check(drive.parking_requested(cluster) and drive.configuration(cluster).operating_state=="Braking","Moving selector requests Park before the mechanical latch")
			await frames(1)
			observations.braking_save_mps = body.linear_velocity.length()
			check(not cluster.parking_brake and observations.braking_save_mps>VehicleDrive.PARK_LINEAR_LIMIT,"Publish while wheels still decelerate")
			save_manual()
			var braking_save := WorldPersistence.load_candidate()
			check(braking_save.data.entities.records[witness.cluster].get("park_after_stop",false),"Checkpoint retains pending selector intent")
			var conflicting: Dictionary = braking_save.data.duplicate(true)
			conflicting.entities.records[witness.cluster].parking_brake = true
			check(not WorldPersistence.validate(conflicting).is_empty(),"Mechanical latch and pending intent cannot both be set")
			conflicting = braking_save.data.duplicate(true)
			conflicting.connections.bolts.clear()
			check(not WorldVehicles.validate(conflicting).is_empty(),"Disconnected cluster cannot publish a pending drive transition")
		"braking":
			observations.resume_mps = body.linear_velocity.length()
			check(not actor.vehicle_seated and drive.parking_requested(cluster) and not cluster.parking_brake,"Restored unoccupied Park request still pending")
			check(config.operating_state=="Braking" and config.translation==Vector2.ZERO and config.yaw==0,"Controlled braking resumes without throttle or steering")
			for tick in 300:
				await frames(1)
				if cluster.parking_brake:
					observations.latch_tick = tick+1
					break
			observations.latch_mps = body.linear_velocity.length()
			observations.latch_radps = body.angular_velocity.length()
			check(cluster.parking_brake and not drive.parking_requested(cluster),"Restored request reaches mechanical Park")
			check(observations.latch_mps<=VehicleDrive.PARK_LINEAR_LIMIT and observations.latch_radps<=VehicleDrive.PARK_ANGULAR_LIMIT,"Both physical speeds low at latch")
