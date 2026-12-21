extends "res://tests/fixtures/rd030b71/motion.gd"
## Run this script by absolute path against #53 and the candidate.
## The fixture dispenses and bolts regular stock before entering Pilot.
const Bay := preload("res://scripts/scrap/walking_bay.gd")
var view: OemOptics
var frame: Node3D
var rig := {}
var label := ""
var gait: OemGait
var reference := {}
var trace := OS.has_environment("DRIVE_TRACE")

func run() -> void:
	for kind in ["stock","paired","mixed","derated","heavy","sustained"]:
		if OS.get_cmdline_user_args().size() and not kind in OS.get_cmdline_user_args(): continue
		label = kind
		view = null
		rig = {}
		if label=="stock":
			world = preload("res://scenes/locomotion_validation.tscn").instantiate()
			root.add_child(world)
			current_scene = world
			configure_actor()
			for node in world.get_children():
				if node is StaticBody3D and node.name!="Floor": node.queue_free()
			frame = actor
			print("MASS stock ",actor.supporting_load_kg()," kg walk ",actor.movement_speed," acceleration ",actor.acceleration)
		else:
			world = preload("res://scenes/facility.tscn").instantiate()
			root.add_child(world)
			current_scene = world
			while not world.world_ready: await physics_frame
			var plan := build_plan(world.get("scrap_supply"))
			plan.resize(8)
			if label=="mixed":
				plan[3].entry = OemPlatform.preview(10)[3].entry
			var kit := OemPlatform.assemble(world.get("scrap_supply"),11) if label=="heavy" else OemPlatform.assemble_plan(world.get("scrap_supply"),plan,AABB(Vector3(-.575,0,-.75),Vector3(1.15,2.1,1.31)),delivery_headings())
			check(kit.ok,"Build "+label+" "+kit.error)
			if not kit.ok:
				quit(1)
				return
			var machine: Dictionary = world.get("machines").describe(kit.parts[0])
			if label=="derated": machine.batteries[0].power_w = 400.
			frame = machine.cluster
			view = world.get("optics")
			gait = world.get("robotics").gait
			rig = machine.roles.leg[0].get_meta(&"oem_rig")
			check(view.pilot.start(machine.cluster).is_empty(),"Pilot "+label)
			print("MASS ",label," ",machine.mass_kg," kg ",frame.global_position," pack W ",machine.batteries[0].power_w," mode ",view.steering.label())
		await frames(90)
		await straight(&"move_forward")
		if label!="sustained":
			await corner()
			await straight(&"move_right")
		if view: view.finish()
		release_actions()
		world.queue_free()
		await process_frame
	print("Frame drive · %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

func heading(node: Node3D) -> Vector3:
	return -node.global_basis.z.slide(Vector3.UP).normalized()

func straight(action: StringName) -> void:
	var start := frame.global_position
	var axis := heading(frame)
	if action==&"move_right": axis = axis.cross(Vector3.UP)
	var slip := 0.
	var plants := 0
	var low := 1.
	var previous := Vector3.ZERO
	if view: previous = rig.datum.global_position
	var first := 0.
	var cruise := 0.
	var course := 0.
	var stride := 0.
	var last := 0.
	send(view,action,true)
	var duration := 181 if label=="sustained" else 72
	var acceleration := 0.
	for i in duration:
		await physics_frame
		low = minf(low,frame.global_basis.y.y)
		var at := (frame.global_position-start).dot(axis)
		if i==14:
			first=at
			acceleration=(at-course)*60./.25
		if i>=duration-24: cruise += at-course
		course = at
		var phase := gait._phase/TAU if view else movement.step_phase
		if i>0: stride += wrapf(phase-last,-.5,.5)
		last = phase
		if view:
			var point: Vector3 = rig.datum.global_position
			if rig.joints.back().get_contact_count()>0:
				slip += (point-previous).slide(Vector3.UP).length()
				plants += 1
			previous = point
			if trace:
				var watts := 0.
				for joint in rig.joints: watts += joint.commanded_w
				print("DRIVE ",label," ",action," ",i," intent ",view.pilot.move," eye ",heading(view.camera),
					" frame ",frame.global_position," phase ",phase," foot ",point," contacts ",rig.joints.back().get_contact_count(),
					" ",gait.status," torque ",gait.last_torque," angles ",rig.angles," target ",rig.targets," leg W ",watts)
		elif trace:
			print("DRIVE stock ",action," ",i," intent ",movement.intent.move," eye ",heading(actor.camera),
				" frame ",frame.global_position," phase ",phase," grounded ",actor.is_on_floor())
	var end := frame.global_position
	send(view,action,false)
	var max_stop := 0.
	for tick in 96:
		await physics_frame
		max_stop = maxf(max_stop,(frame.global_position-end).dot(axis))
	var brake := frame.global_position-end
	print("TRAVEL ",label," ",action," distance ",course," speed ",cruise*2.5," first .25s ",first," start acceleration ",acceleration," stop ",max_stop," settled ",brake.dot(axis)," slip ",str(slip*60./plants) if plants else "N/A"," stride ",course/maxf(stride,.01)," up ",low," finish ",frame.global_basis.y.y," ",frame.global_position)
	if label in ["paired","stock","sustained"]:
		check(low>.85 and frame.global_basis.y.y>.90,"Stay upright "+label+" "+action)
		check(course>.25 and cruise>.08,"Move along command "+label+" "+action)
		compare(action+" speed",cruise*2.5)
		compare(action+" stop",max_stop)

func compare(metric: String,value: float) -> void:
	if label=="stock":
		reference[metric] = value
	elif label=="paired" and reference.has(metric):
		var within: bool = absf(value-reference[metric])<=.10*reference[metric]
		print("PARITY ",metric," ","PASS" if within else "MISS"," stock ",reference[metric]," pair ",value)
		if OS.get_environment("PARITY_STRICT")=="1":
			check(within,"Physical parity "+metric)

func corner() -> void:
	var start := heading(frame)
	var origin := frame.global_position
	var radius := 0.
	var intent := -1
	var body := -1
	var optic := -1
	var eye: Camera3D = view.camera if view else actor.camera
	var gaze := heading(eye)
	for i in 180:
		if i<45:
			var ev := InputEventMouseMotion.new()
			ev.relative = Vector2(deg_to_rad(2.)/(view.actor.mouse_sensitivity if view else actor.mouse_sensitivity),0.)
			ev.screen_relative = ev.relative
			if view: view.route(ev)
			else: actor._unhandled_input(ev)
		await physics_frame
		if intent==-1 and (not view or view.steering.command>.001): intent = i+1
		if body==-1 and -rad_to_deg(start.signed_angle_to(heading(frame),Vector3.UP))>=89.: body = i+1
		if optic==-1 and -rad_to_deg(gaze.signed_angle_to(heading(eye),Vector3.UP))>=89.: optic = i+1
		radius = maxf(radius,(frame.global_position-origin).slide(Vector3.UP).length())
		if trace and view: print("YAW ",i," ",view.steering.command," ",rad_to_deg(view.steering.residual)," ",gait.status," ",frame.global_basis.y," ",-rad_to_deg(start.signed_angle_to(heading(frame),Vector3.UP)))
	print("PIVOT ",label," intent ",intent," optic ",optic," body ",body," degrees ",-rad_to_deg(start.signed_angle_to(heading(frame),Vector3.UP))," radius ",radius)
	if label in ["stock","paired"]:
		compare("body yaw",body)
		compare("camera yaw",optic)
		if label=="paired" and view.steering.label()=="Locked":
			check(intent==1 and absi(body-45)<=4 and absi(optic-45)<=4,"First-tick yaw and matched turn")

func build_plan(source: ScrapSupply) -> Array[Dictionary]:
	return Bay.layout(source)

func delivery_headings() -> Array:
	return [0.0]
