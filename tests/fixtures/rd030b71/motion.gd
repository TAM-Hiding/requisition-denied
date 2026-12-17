extends "res://tests/validate_locomotion.gd"
## Same action names, timings and free floor. Otis uses the normal headless
## pointer adapter. Each machine uses its default mounted optic and pilot.
func run() -> void:
	world = preload("res://scenes/locomotion_validation.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	configure_actor()
	for body in world.get_children():
		if body is StaticBody3D and body.name!="Floor": body.queue_free()
	await reset(Vector3(-3.8,.03,4.5))
	await movement_cycle(actor,null,"Otis")
	release_actions()
	world.queue_free()
	await process_frame
	for id in [10,11]:
		world = preload("res://scenes/facility.tscn").instantiate()
		world.chassis_seed = int(OS.get_environment("TRIAL"))
		root.add_child(world)
		current_scene = world
		while not world.world_ready: await physics_frame
		var kit := OemPlatform.assemble(world.get("scrap_supply"),id)
		check(kit.ok,kit.error)
		if kit.ok:
			var machine: Dictionary = world.get("machines").describe(kit.parts[0])
			var view: OemOptics = world.get("optics")
			check(view.pilot.start(machine.cluster).is_empty(),"Pilot")
			await frames(90)
			check(not view.pilot.engineering and view.camera_relative,"Default view-relative player mode")
			await movement_cycle(machine.cluster,view,"LS-2" if id==10 else "LD-3")
			await spring(machine.cluster,view)
			view.finish()
		world.queue_free()
		await process_frame
	print("Embodied movement · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func send(view: OemOptics, action: StringName,down: bool) -> void:
	if view:
		var press := InputEventAction.new()
		press.action = action
		press.pressed = down
		view.route(press)
	elif down: Input.action_press(action)
	else: Input.action_release(action)

func movement_cycle(frame: Node3D,view: OemOptics,label: String) -> void:
	for action in [&"move_forward",&"move_back",&"move_right"]:
		var forward := -frame.global_basis.z.slide(Vector3.UP).normalized()
		var direction := forward if action==&"move_forward" else (-forward if action==&"move_back" else forward.cross(Vector3.UP))
		var start := frame.global_position
		send(view,action,true)
		var highest := start.y
		var lowest := start.y
		var rise_time := 0.
		for i in 90:
			await physics_frame
			highest = maxf(highest,frame.global_position.y)
			lowest = minf(lowest,frame.global_position.y)
			if rise_time==0. and (frame.global_position-start).dot(direction)>.1: rise_time = (i+1)/60.
		send(view,action,false)
		var travel := (frame.global_position-start).dot(direction)
		var stop := frame.global_position
		await frames(90)
		var drift := frame.global_position
		await frames(30)
		print("MOTION ",label," ",action," %.3f m | first 0.1 m %.3f s | heave %.3f m | overrun %.3f m | late drift %.5f m" % [
			travel,rise_time,highest-lowest,(drift-stop).dot(direction),frame.global_position.distance_to(drift)])
		check(travel>.12 and rise_time>0.,"Positive requested travel "+label+action)
		check(frame.global_position.distance_to(drift)<.04,"Settled "+label+action)

func spring(frame: Node3D,view: OemOptics) -> void:
	var neutral := frame.global_position.y
	send(view,&"locomotion_posture",true)
	await frames(95)
	send(view,&"locomotion_posture",false)
	var lowered := neutral-frame.global_position.y
	check(view.pilot.crouch and lowered>.025,"Long Alt stays in crouch")
	send(view,&"locomotion_posture",true)
	send(view,&"locomotion_posture",false)
	await frames(90)
	check(not view.pilot.crouch and absf(frame.global_position.y-neutral)<.03,"Stand again")
	var gait: OemGait = world.get("robotics").gait
	var peak := 0.
	var airborne := 0
	var fired := 0
	var wait := 0.
	var origin := frame.global_position.y
	send(view,&"locomotion_jump",true)
	for tick in 100:
		await physics_frame
		if gait._jump_wait>wait: fired += 1
		wait = gait._jump_wait
		if not gait.supported:
			airborne += 1
			if airborne==2:
				send(view,&"locomotion_jump",false)
				send(view,&"locomotion_jump",true)
		peak = maxf(peak,frame.global_position.y-origin)
	send(view,&"locomotion_jump",false)
	print("JUMP crouch ",lowered," rise ",peak," airborne ",airborne," impulses ",fired)
	check(peak>.04 and airborne>0 and fired==1 and gait.supported>0,"Single takeoff, no airborne boost")
