extends "res://tests/fixtures/rd022a/delivery_sequence.gd"
var boot_at := Time.get_ticks_msec()
func manual() -> void:
	var start := Time.get_ticks_usec()
	save_manual()
	observations.manual_publish_reopen_ms = (Time.get_ticks_usec()-start)/1000.0

func verify_vehicle(d: Dictionary) -> void:
	var body := claimed(d.cluster).assembly_root()
	for id in d.members: check(claimed(id)!=null and claimed(id).assembly_root()==body,"Unique joined fabrication "+id)
	check(not claimed(d.old_wheel).fastened,"Replaced wheel remains independently recoverable")
	check(scene.fastening.installed_count()==int(d.count),"Installed joint count preserved")
	var deck := claimed(d.deck)
	var battery := claimed(d.batteries[0])
	check(deck.to_local(battery.global_position).y < 0 and deck.global_basis.y.dot(battery.global_basis.y)<-0.99,"Inverted battery retains underside mounting")
	var cfg: Dictionary = scene.vehicle_drive.configuration(claimed(d.cluster))
	check(cfg.batteries.has(battery) and cfg.wheels.size()==4,"Structural graph energizes four wheel modules")
	check(not claimed(d.cargo).fastened,"Loose stock remains a separate body")

func vehicle_phase() -> void:
	observations.boot_ms = Time.get_ticks_msec()-boot_at
	var d := journal()
	hall = scene.get_node("EngineeringTestHall") as Node3D
	if stage=="benchmark":
		await profile_scene("legacy_bulk_and_suspended")
		return
	if stage=="construct":
		check(actor.vehicle_seated and crane.rigged_body()!=null,"Genuine occupied RD022A world and existing sling")
		key(KEY_F,true)
		key(KEY_F,false)
		await frames(4)
		actor.global_position = TERMINAL_SPOT
		var fixture := preload("res://tests/fixtures/rd022b/custom_vehicle.gd").new()
		fixture.exercise_grip = true
		var cart: Dictionary = await fixture.build(scene,hall.to_global(Vector3(2,.015,5.0)))
		if not check(cart.ok,"Custom fabrication: "+cart.error): return
		var cluster: VehicleModule = cart.cluster
		var deck: InteractableObject = cart.plates.back()
		await frames(2)
		var cargo := stock("Small solid block",deck.to_global(Vector3(0,.065,0)))
		await frames(90)
		var members := []
		for part in cart.parts:
			if part.fastened: members.append(WorldEntities.id_for(part))
		d = {"members":members,"cluster":WorldEntities.id_for(cluster),"deck":WorldEntities.id_for(deck),
			"seat":WorldEntities.id_for(cart.seat),"eyes":ids(cart.eyes),"batteries":ids(cart.batteries),"old_wheel":cart.groups.old_wheel,
			"cargo":WorldEntities.id_for(cargo),"count":scene.fastening.installed_count()}
		check(cart.groups.wheel_pairs and cart.groups.detached_member and cart.groups.detached_deck,"Independent pairs, removable deck and crossmember")
		check(scene.vehicle_drive.configuration(cluster).grounded==4,"Four Stage II wheels contact the floor")
		check(cart.groups.get("grip",false) and cart.groups.get("active_save_blocked",false),"Actual battery grip and transient save guard")
		check(cart.groups.get("blocked_height",1.0)<0.56 and cart.groups.get("withdrawn_z",0.0)>0.8 and cart.groups.get("released",false),"Obstructed battery stays below deck and withdraws cleanly")
		observations.grip = cart.groups
		print("BATTERY ",cart.groups)
		observations.bolt_install_us = cart.install_usec
		verify_vehicle(d)
		await view(deck.global_position,Vector3(1.8,1.2,1.9),"completed")
		await profile_scene("custom_complete")
		await begin_seat(d)
		check(actor.vehicle_seated,"Occupy custom vehicle")
		write_journal(d)
		manual()
	elif stage=="operate":
		verify_vehicle(d)
		check(actor.vehicle_seated and scene.vehicle_operation.seat==claimed(d.seat),"Cold operator returns to custom seat")
		var initial := claimed(d.cargo).global_position
		var strafe := await drive_input(d,KEY_D,45,"loaded")
		check(strafe.local_m[0]>0.15 and strafe.wheel_contacts==4,"Direct keys drive custom cart")
		check(claimed(d.cargo).global_position.distance_to(initial)>0.15 and claimed(d.deck).to_local(claimed(d.cargo).global_position).length()<0.28,"Independent cargo travels on deck")
		key(KEY_F,true)
		key(KEY_F,false)
		await frames(5)
		actor.global_position = TERMINAL_SPOT
		var cluster := claimed(d.cluster)
		var target := cluster.global_position+Vector3(0,0,-1.3)
		scene.vehicle_operation.assign(cluster,"go",target)
		await frames(200)
		observations.go_remaining_m = target.distance_to(cluster.global_position)
		check(observations.go_remaining_m<1.05,"Physical autonomous approach")
		var parked: Dictionary = scene.vehicle_drive.configuration(cluster)
		observations.go_arrival = {"state":parked.operating_state,"watts":parked.power_w,
			"speed_mps":parked.root.linear_velocity.length(),"status":scene.vehicle_operation.assignments[cluster].status}
		check(observations.go_arrival.status=="Destination reached" and parked.parking_brake and parked.operating_state=="Parked"
			and observations.go_arrival.speed_mps<0.05 and parked.power_w<=VehicleDrive.STANDBY_W+0.01,
			"Restored custom carrier parks at its destination with only standby power")
		scene.vehicle_operation.assignments[cluster].paused=true
		crane.adjust_hook_steps(-25,false)
		await frames(160)
		crane.detach_load()
		actor.global_position = TERMINAL_SPOT
		await attach_bridle(d)
		if not d.has("suspended_root"): return
		d.charge = claimed(d.batteries[0]).charge_wh
		await terminal_save()
		var saved := WorldPersistence.load_candidate()
		if saved.ok: d.suspended_pose = saved.data.entities.records[d.suspended_root].pose
		write_journal(d)
	elif stage=="restore":
		verify_vehicle(d)
		await verify_lift(d)
		await profile_scene("custom_suspended")
		check(absf(claimed(d.batteries[0]).charge_wh-d.charge)<.04,"Underdeck battery charge survives crane restart")
		crane.detach_load()
		await frames(90)
		var chassis := claimed(d.cluster).assembly_root() as RigidBody3D
		chassis.global_basis = Basis(Vector3.FORWARD,PI)*chassis.global_basis
		chassis.global_position.y += 0.88
		scene.fastening.sync_body_transform(chassis)
		chassis.sleeping = false
		await frames(150)
		check(claimed(d.cluster).global_basis.y.y<-.40,"Overturned custom chassis settled before autosave")
		await development_recovery()
	elif stage=="recovery":
		verify_vehicle(d)
		check(crane.rigged_body()==null and claimed(d.cluster).global_basis.y.y<-.40,"Development autosave restores overturned released custom cart")
	elif stage=="backup":
		verify_vehicle(d)
		check(actor.vehicle_seated and scene.vehicle_operation.seat==claimed(d.seat),"Previous generation preserves original custom seated state")
		if OS.get_environment("RD022B_PROFILE")=="1":
			key(KEY_F,true)
			key(KEY_F,false)
			crane.detach_load()
			await frames(60)
			for node in scene.get_tree().get_nodes_in_group(&"vehicle_modules"):
				if node.module_kind=="cluster":
					scene.vehicle_operation.assign(node,"go",node.global_position+Vector3.RIGHT*1.3)
			await profile_scene("three_autonomous_carts")
			var remove := []
			for conn in scene.fastening.connections:
				if conn.a==claimed(d.deck) or conn.b==claimed(d.deck): remove.append_array(conn.bolts)
			for bolt in remove: scene.fastening.remove(bolt)
			await profile_scene("removed_deck_on_frame")

func profile_scene(tag: String) -> void:
	if OS.get_environment("RD022B_PROFILE")=="1":
		await sample(tag)
