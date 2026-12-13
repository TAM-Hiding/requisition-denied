extends "res://tests/validate_vehicle_operation.gd"
## Render with --fixed-fps 24 --write-movie. Only key events actuate the chassis.
func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed=22
	root.add_child(facility)
	current_scene=facility
	actor=facility.get_node("Otis")
	op=facility.vehicle_operation
	ui=facility.get_node("InteractionUI")
	while not facility.world_ready:
		await physics_frame
	rig=VehicleReference.build(facility.scrap_supply)
	if not rig.ok:
		push_error(rig.error)
		quit(1)
		return
	await frames(45)
	var seat: VehicleModule=rig.seat
	var cluster: VehicleModule=rig.cluster
	var body: RigidBody3D=facility.fastening.physics_root(cluster)
	target(seat,Vector3(1.0,0,0.1),Vector3(0,0.36,0))
	ui.open_menu(seat)
	ui.perform_action(&"mount_seat")
	await frames(5)
	if not actor.vehicle_seated:
		push_error("Seat interaction did not mount Otis")
		quit(1)
		return
	var origin:=seat.global_position
	var forward:=-cluster.global_basis.z.normalized()
	key(KEY_W,true)
	key(KEY_SHIFT,true)
	await frames(70)
	var fine_mps:=body.linear_velocity.slide(Vector3.UP).length()
	key(KEY_SHIFT,false)
	await frames(75)
	var full_mps:=body.linear_velocity.slide(Vector3.UP).length()
	key(KEY_W,false)
	key(KEY_SPACE,true)
	await frames(120)
	key(KEY_SPACE,false)
	key(KEY_S,true)
	key(KEY_SHIFT,true)
	var ticks:=0
	while (seat.global_position-origin).dot(forward)>0.42 and ticks<650:
		ticks+=1
		await physics_frame
	key(KEY_S,false)
	key(KEY_SPACE,true)
	await frames(130)
	key(KEY_SPACE,false)
	key(KEY_SHIFT,false)
	var offset:=(seat.global_position-origin).slide(Vector3.UP).length()
	print("Graphical key trial: precision %.3f m/s, released %.3f m/s, return offset %.3f m, final %.3f m/s" % [fine_mps,full_mps,offset,body.linear_velocity.length()])
	check(fine_mps>0.45 and full_mps>fine_mps+0.3,"Actual Shift press/release changes translation")
	check(ticks<650 and offset<0.17 and body.linear_velocity.length()<0.02,"Precision reverse docks on the departure mark")
	facility.queue_free()
	await frames(2)
	quit(int(failures>0))
