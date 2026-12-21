extends "res://tests/fixtures/rd030b74/steering.gd"
## Fresh Hall N, default pilot mode, real input dispatch. Extra timing
## samples exercise the actuator ceiling independently of the parity route.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await wait_ticks(15)
	optic = world.optics
	pilot = optic.pilot
	var order := Bay.new().order(world.scrap_supply)
	check(order.ok,"Order N "+order.error)
	if order.ok:
		parts.assign(order.parts)
		await wait_ticks(65)
		vc = world.machines.describe(parts[0]).cluster
		check(pilot.start(vc).is_empty(),"Pilot Hall N")
		if pilot.control:
			await wait_ticks(30)
			var ticks := 45
			var args := OS.get_cmdline_user_args()
			if not args.is_empty(): ticks = clampi(args[0].to_int(),1,90)
			await sweep(ticks)
			await controls()
			optic.finish()
	world.queue_free()
	await process_frame
	print("B.7.5 Locked · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func eye() -> Vector3:
	return -optic.camera.global_basis.z.slide(Vector3.UP).normalized()

func sweep(ticks: int) -> void:
	check(optic.steering.is_locked() and not optic.precision_walk,"Fresh build defaults to Locked travel")
	var start := heading()
	var gaze := eye()
	var first := -1
	var body := -1
	var camera := -1
	var peak := 0.
	for i in 180:
		if i<ticks: look(90./ticks)
		await physics_frame
		var angle := turn_from(start)
		var aim := -rad_to_deg(gaze.signed_angle_to(eye(),Vector3.UP))
		if first<0 and optic.steering.command>.005: first=i+1
		if camera<0 and aim>=89.: camera=i+1
		if body<0 and angle>=89.: body=i+1
		peak=maxf(peak,angle)
	print("Locked sweep ticks ",ticks," intent ",first," camera ",camera," chassis ",body," peak ",peak," finish ",turn_from(start))
	check(first==1,"First tick yaw request")
	check(camera>0 and body>0 and absf(turn_from(start)-90.)<2.,"Chassis reaches and settles near the commanded heading")
	if ticks==45:
		check(absi(camera-ticks)<=4 and absi(body-ticks)<=4,"90 degree sweep within 10 percent of Otis")

func controls() -> void:
	shift_key(KEY_C)
	look(42.,12.)
	await wait_ticks(4)
	check(optic.external and optic.shoulder_view and optic.steering.command==0.,"Shoulder orbit sends no turn")
	tap(KEY_C)
	tap(KEY_T)
	look(-60.,-22.)
	await wait_ticks(4)
	check(optic.world.get_node("InteractionUI").inventory.construct_pilot==pilot and optic.steering.command==0.,"Pointer motion cannot steer")
	tap(KEY_T)
	await wait_ticks(6)
	check(optic.steering.command==0.,"No delayed rotation after inventory")
	press(KEY_W,true)
	await wait_ticks(2)
	var initial := optic._travel_heading
	for i in 10:
		look(2.)
		await physics_frame
	check(not initial.is_zero_approx() and initial.angle_to(optic._travel_heading)>deg_to_rad(15.),"Held view-relative W follows live yaw")
	press(KEY_W,false)
	await wait_ticks(55)
	check(vc.global_basis.y.y>.95,"Frame settles after a short walking turn")
	for i in 3:
		var mode: int = optic.steering.mode
		shift_key(KEY_Y)
		check(optic.precision_walk and optic.camera_relative and optic.steering.mode==mode,"Precision walk independent of Z and Y")
		shift_key(KEY_Y)
		check(not optic.precision_walk and optic.camera_relative and optic.steering.mode==mode,"Return to travel")
		tap(KEY_Z)
	shift_key(KEY_Z)
	check(vc.pilot_steering==-1 and optic.steering.is_locked(),"Clear explicit preference")
