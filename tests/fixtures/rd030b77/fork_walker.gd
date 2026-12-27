extends "res://tests/fixtures/rd030b77/fork.gd"
## Observe the same independently locked FL-3 links on four LW-3 legs.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await ticks(12)
	var panel: ScrapPanel = world.robotics_session.scrap_panel
	world.scrap_supply.delivered.connect(func(part): parts.append(part))
	panel._tabs[3].pressed.emit()
	panel.select_stock(19)
	panel.dispense_button.pressed.emit()
	print("Hall T · ",panel.feedback.text," · ",parts.size())
	check(parts.size()==13,"Walker delivery")
	if parts.size()==13: await play()
	world.queue_free()
	await process_frame
	print("FL-3 walker · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func report(label: String) -> void:
	var machine: Dictionary = world.vehicle_drive.configuration(vc)
	print(label," · ",start.affine_inverse()*vc.global_position," up ",vc.global_basis.y.y," · ",machine.mass_kg," · ",machine.power_w," · ",Fork.inspect_tine(blade)," · ",world.robotics.gait.status)

func play() -> void:
	vc = parts[9]
	blade = parts[11]
	pilot = world.optics.pilot
	start = vc.global_transform
	await ticks(120)
	report("Settled")
	var machine: Dictionary = world.machines.describe(vc)
	check(machine.oem_powered and machine.roles.leg.size()==4 and machine.roles.fork.size()==2 and machine.wheels.is_empty(),"Live four-leg dual-fork carrier")
	check(machine.mass_kg>440. and machine.mass_kg<450.,"Physical tare with tines and feet")
	if not await link_up(): return
	await hold(KEY_I,50)
	tap(KEY_E)
	await ticks(20)
	report("Raised")
	check(world.robotics.gait.supported==4 and world.robotics.gait.capacity_kg>=970.,"Reinforced standing support")
	pose = Fork.position(blade)
	check(pose.y>.13 and pose.y<.15 and parts[12].get_meta(&"oem_rig").pinned,"Lift and lock on walker")
	press(KEY_W,true)
	var upright := 1.
	for i in 180:
		await physics_frame
		upright = minf(upright,vc.global_basis.y.y)
		if i%45==44: report("Forward")
	press(KEY_W,false)
	await ticks(60)
	report("Parked")
	var end := start.affine_inverse()*vc.global_position
	check(end.z< -1. and absf(end.x)<.12 and upright>.98,"Walk carrying locked forks")
	for part in [parts[11],parts[12]]:
		check(part.get_meta(&"oem_rig").pinned and Fork.position(part).distance_to(pose)<.008,"Downrange working pose")
