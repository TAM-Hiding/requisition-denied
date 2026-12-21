extends "res://tests/fixtures/rd030b73/stride.gd"
const Requests := preload("res://scripts/character/limb_requests.gd")
const Bay := preload("res://scripts/scrap/walking_bay.gd")

func run() -> void:
	var a := Node3D.new()
	var b := Node3D.new()
	var owners := Requests.new()
	for claim in [&"swing",&"contact",&"crawl",&"equipment",&"draw",&"grip",&"climb"]:
		check(owners.request(a,claim,Vector3.LEFT),"Claim "+claim)
		check(not owners.request(a,&"idle",Vector3.RIGHT) and owners.target(a)==Vector3.LEFT,"No overwrite")
	check(owners.request(b,&"swing") and owners.owner(a)==&"climb","Independent arm")
	check(not owners.request(b,&"draw",Vector3.INF),"Reject invalid contact")
	owners.begin()
	check(owners.owner(a)==&"" and owners.owner(b)==&"","No lingering target")
	a.free()
	b.free()
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	var plan := Bay.layout(world.scrap_supply)
	plan.resize(8)
	plan.remove_at(4)
	var kit := OemPlatform.assemble_plan(world.scrap_supply,plan,Bay.bounds(),[PI/2,-PI/2])
	check(kit.ok,"One-arm build "+kit.error)
	if kit.ok:
		var machine: Dictionary = world.machines.describe(kit.parts[0])
		var pilot: OemPilot = world.optics.pilot
		check(machine.roles.arm.size()==1 and pilot.start(machine.cluster).is_empty(),"Pilot one arm")
		var part := pilot.arm
		for i in 60: await physics_frame
		send(KEY_TAB,true)
		send(KEY_TAB,false)
		check(pilot.arm==part and pilot.owners.owner(part)==&"idle","Tab retains sole arm")
		send(KEY_M,true)
		send(KEY_M,false)
		send(KEY_J,true)
		for i in 6: await physics_frame
		check(pilot.owners.owner(part)==&"manual","Manual jog owns motors")
		send(KEY_J,false)
		send(KEY_M,true)
		send(KEY_M,false)
		var origin: Vector3 = machine.root.global_position
		send(KEY_W,true)
		for i in 90: await physics_frame
		send(KEY_W,false)
		var dx: Vector3 = machine.root.global_position-origin
		print("One-arm ",machine.mass_kg," kg displacement ",dx)
		check(dx.slide(Vector3.UP).length()>.20 and machine.root.global_basis.y.y>.90,"Asymmetric start")
		for cell in machine.batteries: cell.charge_wh = 0.
		for i in 10: await physics_frame
		check(not pilot.control and pilot.owners.owner(part)==&"","Power loss clears claims")
	world.queue_free()
	await process_frame
	print("Limb ownership · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))
