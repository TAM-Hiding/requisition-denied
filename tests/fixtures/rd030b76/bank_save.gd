extends "res://tests/fixtures/rd030b76/contacts.gd"
## Two processes sharing only a disposable XDG profile. The fixture fabricates
## the deck. The second process presses Continue on the production menu.
const SAVE := "user://rd030b76-bank.json"

func run() -> void:
	if "--restore" in OS.get_cmdline_user_args():
		await restore_bank()
	else:
		await start()
		await save_bank()
	if current_scene: current_scene.queue_free()
	await process_frame
	print("B.7.6 receiver checkpoint · %d checks · %d failures" % [checks,failures])
	quit(int(failures!=0))

func save_bank() -> void:
	center = world.get_node("EngineeringTestHall").to_global(Vector3(1,.028,6))
	var plate := stock("flat_plate_750mm",Vector3.DOWN*.009)
	var vc := stock("veh_cluster",Vector3(-.185,.008,-.09)) as VehicleModule
	bolt(vc,plate,Vector3(-.108,.019,0))
	var packs := []
	for row in [[2,-.185,.112,.115,.073],[3,.162,-.09,.145,.098],[1,.162,.118,.085,.053]]:
		var at := Vector3(row[1],0,row[2])
		var tray := stock("oem_bs_%02d" % row[0],at) as VehicleModule
		bolt(tray,plate,Vector3(row[3],.027,row[4]))
		if row[0]==1: continue
		var cell := stock("oem_bp_%02d" % row[0],at+Vector3.UP*.062) as VehicleModule
		var issue := service.insert(tray,cell)
		check(issue.is_empty(),"Latch "+cell.name+" "+issue)
		if issue: return
		packs.append(cell)
	var loose := stock("oem_bp_01",Vector3(.8,0,0)) as VehicleModule
	# Genuine direct mount on independent stock, using the original BP-I
	# datum, flange, bolt heads, capacity and connector-free wiring.
	var other := stock("flat_plate_500mm",Vector3(.92,-.009,-.6))
	var direct := stock("veh_battery_1",Vector3(.92,.008,-.6)) as VehicleModule
	bolt(direct,other,Vector3(.128,.027,.108))
	for tick in 75: await physics_frame
	var bank: Dictionary = world.machines.describe(vc)
	check(bank.controlled and bank.batteries.size()==2 and bank.available_w==7000.,"Two live sources, third tray empty")
	MachinePower.draw(bank,7000.,2.)
	MachinePower.draw(world.machines.describe(direct),400.,36.)
	loose.charge_wh = 73.25
	loose.peak_used_s = 4.25
	check(is_equal_approx(direct.charge_wh,176.),"Direct BP-I debit")
	for pack: VehicleModule in packs:
		check(pack.charge_wh<pack.capacity_wh and is_equal_approx(pack.peak_used_s,2.),"Actual peak exposure")
	var saved := WorldPersistence.save(world,SAVE)
	check(saved.ok,"Save bank "+saved.get("error",""))
	if not saved.ok: return
	var data: Dictionary = saved.data
	check(data.connections.latches.size()==2,"Only physical latches serialized")
	for cell in packs+[loose,direct]:
		var id := WorldEntities.id_for(cell)
		var record: Dictionary = data.entities.records[id]
		print("Saved ",id," ",record.definition," ",record.charge_wh," Wh · peak ",record.get("peak_used_s","n/a"))
		check(cell.charge_wh==record.charge_wh and (cell==direct)==(not record.has("peak_used_s")),"Schema by actual pack model")
	var first := WorldEntities.id_for(packs[0])
	var corrupt := data.duplicate(true)
	corrupt.connections.latches[0].b = WorldEntities.id_for(loose)
	check(not WorldPersistence.validate(corrupt).is_empty(),"Wrong key rejected")
	corrupt = data.duplicate(true)
	var pose: Transform3D = InventoryItem.parse_pose(corrupt.entities.records[first].pose)
	corrupt.entities.records[first].pose = InventoryItem.transform_array(pose.translated_local(Vector3.UP*.002))
	check(not WorldPersistence.validate(corrupt).is_empty(),"Unseated contact rejected")
	corrupt = data.duplicate(true)
	corrupt.connections.latches[1].b = first
	check(not WorldPersistence.validate(corrupt).is_empty(),"Shared pack rejected")
	for pair in [[first,5.01],[first,-.01],[first,"2"],[WorldEntities.id_for(vc),0.],[WorldEntities.id_for(direct),1.]]:
		corrupt = data.duplicate(true)
		corrupt.entities.records[pair[0]].peak_used_s = pair[1]
		check(not WorldPersistence.validate(corrupt).is_empty(),"Invalid peak exposure rejected on "+pair[0])

func restore_bank() -> void:
	var original := WorldPersistence.load_candidate(SAVE)
	check(original.ok,"Read checkpoint "+original.get("error",""))
	if not original.ok: return
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	menu.save_path = SAVE
	root.add_child(menu)
	current_scene = menu
	for button in menu.find_children("*","Button",true,false):
		if button.text=="Continue saved world":
			button.pressed.emit()
			break
	for tick in 120:
		await physics_frame
		if current_scene and current_scene!=menu and current_scene.world_ready: break
	check(current_scene and current_scene!=menu and current_scene.world_ready,"Continue restores machine")
	if failures: return
	world = current_scene
	service = world.robotics
	graph = world.fastening
	var seen := {}
	var data: Dictionary = original.data
	for id in data.entities.records:
		var row: Dictionary = data.entities.records[id]
		if row.source!="stock" or row.kind!="vehicle_module": continue
		var part := WorldEntities.resolve(world,id) as VehicleModule
		check(part and part.get_meta(&"stock_recipe")==row.definition,"Same article and serial "+id)
		if not part: continue
		seen[row.definition] = part
		if not row.has("charge_wh"): continue
		# The menu transition may run one standby debit and one cooling tick.
		print("Restored ",id," ",row.definition," ",part.charge_wh," Wh · peak ",part.peak_used_s)
		check(absf(part.charge_wh-row.charge_wh)<.0001,"Actual charge "+id)
		check(absf(part.peak_used_s-row.get("peak_used_s",0.))<.002,"Peak allowance "+id)
		var pose: Transform3D = InventoryItem.parse_pose(row.pose)
		check(pose.origin.distance_to(part.global_position)<.001 and pose.basis.y.dot(part.global_basis.y)>.9999,"Pose "+id)
	if failures: return
	var bank: Dictionary = world.machines.describe(seen.veh_cluster)
	check(bank.controlled and bank.available_w==7000. and bank.batteries.size()==2 and bank.batteries.has(seen.oem_bp_02) and bank.batteries.has(seen.oem_bp_03),"Recover unequal sources exactly once")
	check(not service.latch(seen.oem_bs_01) and seen.oem_bs_01.fastened and seen.oem_bs_01.get_node("EmptyTray").visible,"Empty mounted receiver")
	check(not seen.oem_bp_01.fastened and seen.oem_bp_01.charge_wh==73.25 and world.machines.describe(seen.oem_bp_01).available_w==0,"Loose, disconnected spare")
	check(not service.latch(seen.veh_battery_1) and seen.veh_battery_1.fastened and world.machines.describe(seen.veh_battery_1).available_w==400.,"Direct BP-I unchanged")
	for row in data.connections.latches:
		var tray := WorldEntities.resolve(world,row.a) as VehicleModule
		var link := service.latch(tray)
		check(link and link.b==WorldEntities.resolve(world,row.b) and link.id==row.group and not tray.get_node("EmptyTray").visible,"Same keeper, serial and occupancy")
	for row in data.connections.bolts:
		var mount := graph.between(WorldEntities.resolve(world,row.a),WorldEntities.resolve(world,row.b))
		check(mount and mount.bolts.size()==1 and mount.bolts[0].id==row.id and
			mount.bolts[0].local_a.distance_to(InventoryItem.parse_pose(row.head).origin)<.00001 and
			mount.bolts[0].local_b.distance_to(WorldEntities.vector(row.back))<.00001,"Retain both bolt anchors and serial")
	check(service.withdraw(seen.oem_bp_02).is_empty() and world.machines.describe(seen.veh_cluster).available_w==5000.,"Operate restored bank")
	if not failures:
		for suffix in ["",".bak"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE+suffix))
