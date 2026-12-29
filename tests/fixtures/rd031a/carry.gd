extends "res://tests/validate_storage_cells.gd"
const Runtime = preload("res://scripts/builder/runtime.gd")
const Library = preload("res://scripts/builder/library.gd")
const Plan = preload("res://scripts/builder/plan.gd")

## Align the actual 1.25 m stock across the travel direction in a copy
## of the trial. Keep the same grip through the physical door.
func run() -> void:
	var doc := Library.example()
	var bar := Plan.get_record(doc,"bar")
	bar.yaw=PI/2
	bar.x=4.
	bar.y=0.
	bar.z=0.
	var spawn := Plan.get_record(doc,"lower")
	spawn.x=3.2
	spawn.z=0.
	facility=Runtime.create(doc,"lower")
	root.add_child(facility)
	current_scene=facility
	var err:String=await facility.world_restored
	if err!="":
		push_error(err)
		quit(1)
		return
	otis=facility.get_node("Otis")
	if DisplayServer.get_name()=="headless":
		otis.locomotion.free()
		otis.locomotion=HeadlessLocomotion.new()
		otis.add_child(otis.locomotion)
	var load_body=facility.builder_items.bar
	var id:=WorldEntities.id_for(load_body)
	var door=facility.builder_doors.freight
	check(door.toggle(),"Open freight")
	await frames(88)
	otis.camera.look_at(load_body.global_position)
	check(otis.placement.begin_world(load_body),"Precision grip · "+otis.placement.last_grab_feedback)
	otis.camera.rotation.x=-.22
	await frames(60)
	Input.action_press("move_forward")
	for i in 225:
		await physics_frame
		if otis.position.x>7.1: break
	Input.action_release("move_forward")
	await frames(8)
	print("Carried ",load_body.mass," kg · ",load_body.global_position," Otis ",otis.position)
	check(otis.placement.is_grabbing() and otis.position.x>6.5 and load_body.global_position.x>6.5,"Carry real stock across")
	check(id==WorldEntities.id_for(load_body) and facility.location_at(load_body.global_position).room_id=="store","Retain serial and resolve room")
	otis.placement.cancel()
	await frames(55)
	check(load_body.global_position.x>6.4 and load_body.global_position.y>0,"Set down in store")
	facility.queue_free()
	await frames(8)
	print("RD-031A carry · ",checks," checks · ",failures," failures")
	quit(1 if failures else 0)
