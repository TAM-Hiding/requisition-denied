extends "res://tests/fixtures/rd030b75/sprint.gd"
## Use the same stock-and-bolt plan as the speed trial. Retain an ordinary
## loose BP-II and LW-2 alongside the assembled high-output machine.
var expected := {}
var checkpoint := {}
var unit_id := ""
var pack_id := ""
var stock_id := ""
var stock_leg_id := ""

func run() -> void:
	await start_facility()
	probe_tray()
	world.queue_free()
	await process_frame
	await start_facility()
	await save_walker()
	world.queue_free()
	await process_frame
	if not checkpoint.is_empty():
		await continue_walker()
		world.queue_free()
		await process_frame
	print("B.7.5 Sprint supply · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func start_facility() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame

func probe_tray() -> void:
	var source: ScrapSupply = world.scrap_supply
	var site := Transform3D(Basis(Vector3.RIGHT,.25),Vector3(4,30,2))
	var row: Dictionary = source.oem_catalog.filter(func(e): return e.recipe=="oem_socket_bp_2").front()
	var tray := source.create_article(row,source.next_id,site) as VehicleModule
	var pack := source.create_article(VehicleCatalog.by_recipe(VehicleCatalog.SPRINT),source.next_id,site.translated_local(Vector3.UP*.105)) as VehicleModule
	world.fastening.sync_body_transform(tray)
	world.fastening.sync_body_transform(pack)
	var issue: String = world.robotics.insert(tray,pack)
	check(issue.is_empty(),"BP-II S fit "+issue)
	if issue: return
	check(pack.global_transform.is_equal_approx(site*OemFrames.INSERT),"Align pack with tray datum")
	var bank: Dictionary = world.machines.describe(tray)
	check(bank.available_w==7000.0,"Tray supply")
	var records := {
		"a":{"definition":"oem_socket_bp_2","pose":InventoryItem.transform_array(tray.global_transform)},
		"b":{"definition":"battery_sprint","pose":InventoryItem.transform_array(pack.global_transform)}}
	var latches := [{"a":"a","b":"b","group":1,"broken":false,"gone_a":false,"gone_b":false}]
	check(WorldRobotics.validate_latches(latches,records,[]).is_empty(),"Checkpoint accepts keyed Sprint tray")
	records.a.definition = "oem_socket_bp_3"
	check(not WorldRobotics.validate_latches(latches,records,[]).is_empty(),"Checkpoint rejects wrong tray")
	for i in 60: MachinePower.draw(bank,7000.,1./60.)
	print("Energy after 1 s ",pack.charge_wh," Wh")
	check(absf(pack.charge_wh-(720.-7000./3600.))<.0001,"Conserve charge under rated load")
	var charge := pack.charge_wh
	check(world.robotics.withdraw(pack).is_empty() and pack.charge_wh==charge and world.machines.describe(tray).available_w==0,"Withdrawal clears supply")

func remember(part: InteractableObject) -> String:
	var id := WorldEntities.id_for(part)
	expected[id] = part.get_meta(&"stock_recipe")
	return id

func save_walker() -> void:
	var source: ScrapSupply = world.scrap_supply
	var kit := preload("res://scripts/scrap/handling_jig.gd").new().order(source,14)
	check(kit.ok,"Stock Sprint build "+kit.error)
	if not kit.ok: return
	for part in kit.parts: remember(part)
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	unit_id = WorldEntities.id_for(machine.cluster)
	var pack: VehicleModule = machine.batteries[0]
	pack_id = WorldEntities.id_for(pack)
	check(expected[pack_id]==VehicleCatalog.SPRINT and machine.available_w==7000.,"Installed Sprint battery")
	# Account for prior use through the ordinary bank debit path.
	for i in 180: MachinePower.draw(machine,7000.,1.)
	await physics_frame
	# The ordinary pad puts the spare in the first half metre of travel.
	# Spawn the loose controls beside the lane, away from the active soles.
	var stock := source.create_article(VehicleCatalog.by_recipe("veh_battery_2"),source.next_id,
		Transform3D(Basis.IDENTITY,Vector3(2,.02,16))) as VehicleModule
	var left: Dictionary = source.oem_catalog.filter(func(e): return e.recipe=="oem_leg_lw2_left").front()
	var leg := source.create_article(left,source.next_id,
		Transform3D(Basis.IDENTITY,Vector3(3,.02,16))) as VehicleModule
	check(stock!=null and leg!=null,"Loose stock controls")
	if not stock or not leg: return
	stock_id = remember(stock)
	stock_leg_id = remember(leg)
	check(expected[stock_id]=="veh_battery_2" and expected[stock_leg_id]=="oem_leg_lw2_left","Legacy BP-II and LW-2 remain distinct")
	await frames(90)
	var snapshot := WorldPersistence.capture(world)
	var issue := WorldPersistence.validate(snapshot.data) if snapshot.ok else String(snapshot.error)
	check(issue.is_empty(),"Capture Sprint "+issue)
	if issue: return
	checkpoint = JSON.parse_string(JSON.stringify(snapshot.data,"",false,true))
	check(absf(checkpoint.entities.records[pack_id].charge_wh-pack.charge_wh)<.0001 and pack.charge_wh>360. and pack.charge_wh<371.,"Preserve partial charge")
	var invalid := checkpoint.duplicate(true)
	invalid.entities.records[pack_id].charge_wh = 721.
	check(not WorldPersistence.validate(invalid).is_empty(),"Reject overcharged Sprint pack")

func continue_walker() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.pending_world = checkpoint
	root.add_child(world)
	current_scene = world
	var issue: String = await world.world_restored
	check(issue.is_empty(),"Continue Sprint "+issue)
	if issue: return
	var actual := {}
	for part in world.find_children("*","RigidBody3D",true,false):
		if part is VehicleModule and part.has_meta(&"stock_recipe"):
			var id := WorldEntities.id_for(part)
			check(not actual.has(id),"Unique serial "+id)
			actual[id] = part.get_meta(&"stock_recipe")
	check(actual==expected,"Original serial and recipe set")
	if actual!=expected: return
	var stock := WorldEntities.resolve(world,stock_id) as VehicleModule
	var stock_leg := WorldEntities.resolve(world,stock_leg_id) as VehicleModule
	var pack := WorldEntities.resolve(world,pack_id) as VehicleModule
	check(stock.power_w==1200. and stock.charge_wh==720. and not stock.fastened,"Loose BP-II unchanged")
	check(stock_leg.get_meta(&"oem_rig").family=="LW-2" and not stock_leg.fastened,"Loose LW-2 unchanged")
	var saved_wh: float = checkpoint.entities.records[pack_id].charge_wh
	check(absf(pack.charge_wh-saved_wh)<.001 and pack.power_w==7000. and pack.fastened,"Sprint energy and installation restored")
	var machine: Dictionary = world.machines.describe(WorldEntities.resolve(world,unit_id))
	check(machine.batteries==[pack] and machine.available_w==7000. and machine.controlled,"One active source")
	check(machine.roles.leg.size()==2 and machine.roles.leg.all(func(p): return p.get_meta(&"oem_rig").family=="LW-2H"),"Restore high-output leg pair")
	view = world.optics
	check(not view.active() and view.pilot.start(machine.cluster).is_empty(),"Pilot restored Sprint")
	if not view.pilot.control: return
	await frames(90)
	frame = machine.cluster
	var start := frame.global_position
	var ahead := heading(frame)
	send(view,&"move_forward",true)
	await frames(60)
	send(view,&"move_forward",false)
	var travel := (frame.global_position-start).dot(ahead)
	print("SPRINT Continue · saved Wh ",saved_wh," finish Wh ",pack.charge_wh," travel ",travel," m")
	check(travel>.25 and frame.global_basis.y.y>.90,"Restored walker advances upright")
	check(pack.charge_wh<saved_wh and stock.charge_wh==720.,"Only the wired source supplies motion")
	view.finish()
