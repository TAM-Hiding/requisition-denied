extends "res://tests/validate_moving_platforms.gd"
## Run the same Engineering Test Hall shot on either checkout, using a real
## graphical display and the same viewport, renderer and frame pacing.
func run() -> void:
	facility=preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed=42
	root.add_child(facility)
	current_scene=facility
	actor=facility.get_node("Otis")
	hall=facility.get_node("EngineeringTestHall")
	var size:=Vector3(1.4,1.25,.32)
	var stock:=new_stock("Frame sample",size,28,PAD+Vector3.UP*.63)
	var mesh:=BoxMesh.new()
	mesh.size=size
	var visual:=MeshInstance3D.new()
	visual.mesh=mesh
	stock.add_child(visual)
	await frames(20)
	stand_over(stock.to_global(Vector3(0,-.625,.64)))
	await frames(10)
	actor.camera.look_at(stock.to_global(Vector3(0,.595,.16)))
	var held: bool="--hold" in OS.get_cmdline_user_args()
	if held:
		var grip: Variant=actor.get("physical_grip")
		if not grip or not grip.begin(actor.target_hit(false)):
			push_error("Graphical timing fixture could not latch grip")
			quit(1)
			return
	for i in 40:
		await process_frame
	var elapsed: Array[float]=[]
	var physics: Array[float]=[]
	var then:=Time.get_ticks_usec()
	for i in 120:
		await process_frame
		var now:=Time.get_ticks_usec()
		elapsed.append((now-then)/1000.0)
		physics.append(1000.0*Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
		then=now
	elapsed.sort()
	physics.sort()
	print("RD-024 frame cost ",JSON.stringify({"held":held,"frames":elapsed.size(),"viewport":str(root.get_visible_rect().size),
		"render_device":RenderingServer.get_video_adapter_name(),"frame_median_ms":elapsed[60],"frame_p95_ms":elapsed[113],
		"physics_median_ms":physics[60],"physics_p95_ms":physics[113]}))
	facility.queue_free()
	await frames(3)
	quit()
