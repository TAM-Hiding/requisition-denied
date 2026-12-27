extends "res://tests/fixtures/rd030b71/carrier.gd"
## Dispatch the Hall order and pilot keys. Replay the free FS-15 through a
## right-hand corner, then Continue the locked, fully loaded checkpoint.
const Fork := preload("res://scripts/robotics/fork.gd")
const Bay := preload("res://scripts/scrap/fork_carrier.gd")
const SAVE := "user://rd030b77_fork.json"
var vc: VehicleModule
var blade: VehicleModule
var pallet: InteractableObject
var pilot: OemPilot
var start: Transform3D
var serials := PackedStringArray()
var pose: Vector3
var cargo: InteractableObject
var marks: Node3D
var exercise := ""

func ticks(n: int) -> void:
	for i in n: await physics_frame

func hold(code: Key,n: int) -> void:
	press(code,true)
	await ticks(n)
	press(code,false)

func trace(label: String) -> void:
	var machine: Dictionary = world.vehicle_drive.configuration(vc)
	var pos := start.affine_inverse()*vc.global_transform
	print(label," vc ",pos.origin," yaw ",snappedf(rad_to_deg(pos.basis.get_euler().y),.01)," speed ",machine.root.linear_velocity.length()," W ",machine.power_w," pallet ",start.affine_inverse()*pallet.global_position," · ",Fork.inspect_tine(blade)," pair ",pilot.forks.paired)

func run() -> void:
	if OS.get_cmdline_user_args().size(): exercise = OS.get_cmdline_user_args()[0]
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await ticks(12)
	var panel: ScrapPanel = world.robotics_session.scrap_panel
	panel._tabs[3].pressed.emit()
	if exercise=="department":
		panel.select_stock(16)
		panel.dispense_button.pressed.emit()
		check(world.has_node("GrappleLane"),"Q first · "+panel.feedback.text)
		await ticks(30)
	world.scrap_supply.delivered.connect(func(part): parts.append(part))
	panel.select_stock(17)
	panel.dispense_button.pressed.emit()
	print("Hall R · ",panel.feedback.text," · ",parts.size())
	check(parts.size()==25,"Fork delivery")
	if parts.size()==25:
		for part in parts: serials.append(WorldEntities.id_for(part))
		vc = parts[14]
		blade = parts[16]
		pallet = parts[23]
		cargo = parts[24]
		pilot = world.optics.pilot
		marks = vc.get_node("R_Marks")
		await play()
	world.queue_free()
	await process_frame
	if not saved.is_empty(): await restore()
	print("B77 forks · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func link_up() -> bool:
	var issue := pilot.start(vc)
	check(issue.is_empty(),"Pilot API · "+issue)
	if issue: return false
	await ticks(8)
	tap(KEY_V)
	await ticks(5)
	check(pilot.forks.active and pilot.forks.paired and not pilot.arm,"Paired, no virtual hand")
	tap(KEY_Y)
	tap(KEY_C)
	return true

func enter() -> void:
	var at := pallet.global_position
	await hold(KEY_U,111)
	await ticks(10)
	check(Fork.position(blade).x>.09 and Fork.position(parts[17]).x<-.09,"Both blades between runners")
	await hold(KEY_W,160)
	await ticks(100)
	trace("Entered")
	check(pallet.global_position.distance_to(at)<.02,"Approach leaves skid on floor")
	for member in [blade,parts[17]]:
		var tip: Marker3D = member.get_meta(&"oem_rig").datum
		var point := pallet.to_local(tip.global_position)
		check(point.x>.30 and absf(point.z)<.245 and point.y<.023,"Tine actually under load "+str(point))

func play() -> void:
	await ticks(85)
	start = vc.global_transform
	var machine: Dictionary = world.machines.describe(vc)
	print("Mass ",pallet.mass," kg + ",cargo.mass," kg · ",machine.mass_kg," kg · berth ",marks.to_global(Bay.BERTH))
	check(machine.wheels.size()==8 and machine.roles.fork.size()==2 and "Fork lift" in machine.capabilities,"Mounted pair and drive")
	check(not pallet.fastened and not cargo.fastened and not pallet.freeze and not cargo.freeze,"Skid and plate free")
	if not await link_up(): return
	var y := pallet.global_position.y
	await enter()
	press(KEY_I,true)
	await ticks(45)
	trace("Raising")
	var demand := float(world.vehicle_drive.configuration(vc).power_w)
	check(demand>=1900. and demand<2000.,"Charge both lift motors")
	await ticks(45)
	press(KEY_I,false)
	await ticks(60)
	trace("Held")
	check(pallet.global_position.y-y>.16 and Fork.position(blade).y>.24,"Free 127.86 kg lift")
	await hold(KEY_J,20)
	await ticks(20)
	tap(KEY_E)
	await ticks(10)
	trace("Locked")
	pose = Fork.position(blade)
	check(pose.z>.044 and pallet.global_position.y-y>.21,"Heel tilt raises the tips")
	for item in [blade,parts[17]]: check(item.get_meta(&"oem_rig").pinned,"Working position physically locked")
	var snapshot := WorldPersistence.save(world,SAVE)
	check(snapshot.ok,"Loaded save · "+snapshot.get("error",""))
	if snapshot.ok:
		saved = snapshot.data
		var corrupt := saved.duplicate(true)
		corrupt.entities.records[serials[16]].oem.fork_locked = 1
		check(not WorldPersistence.validate(corrupt).is_empty(),"Lock is strictly boolean")
		corrupt = saved.duplicate(true)
		corrupt.entities.records[serials[16]+"-L0"].pose = saved.entities.records[serials[24]].pose
		check(not WorldPersistence.validate(corrupt).is_empty(),"Detached tine refused")
	var lowest := INF
	press(KEY_W,true)
	press(KEY_R,true)
	for i in 290:
		await physics_frame
		lowest = minf(lowest,pallet.global_position.y-y)
		if i%72==71: trace("Corner")
	press(KEY_R,false)
	await ticks(86)
	press(KEY_W,false)
	await ticks(130)
	trace("Stopped")
	var degrees := rad_to_deg(start.basis.z.signed_angle_to(vc.global_basis.z,Vector3.UP))
	var target := marks.to_global(Bay.BERTH)
	var miss := (pallet.global_position-target).slide(Vector3.UP).length()
	print("Turn ",degrees,"° · closest floor ",lowest," m · berth error ",miss," m")
	check(absf(degrees+90.)<6. and miss<.22,"Turn into marked berth")
	check(world.vehicle_drive.configuration(vc).root.linear_velocity.length()<.04,"Stop before release")
	check(lowest>.17 and not pallet.fastened and not cargo.fastened,"No dragging or welding")
	check(Fork.position(blade).distance_to(pose)<.005,"Working position stays locked")
	tap(KEY_E)
	await hold(KEY_L,20)
	await hold(KEY_K,100)
	await ticks(75)
	trace("Set down")
	print("Berth ",marks.get_node("Berth").text," · skid ",pallet.linear_velocity.length()," · plate ",cargo.linear_velocity.length())
	check("WITHDRAW" in marks.get_node("Berth").text,"Bay sees both loose articles and inserted tines")
	check(absf(pallet.global_position.y-y)<.012,"Skid back on floor")
	var position_before := pallet.global_position
	await hold(KEY_S,190)
	await ticks(100)
	trace("Clear")
	check("DELIVERED" in marks.get_node("Berth").text,"Visible completion with no tines under pallet")
	var cargo_pose := pallet.to_local(cargo.global_position)
	check(cargo_pose.distance_to(Vector3.UP*.079)<.055 and not cargo.fastened,"Plate stays loose on skid")
	check(pallet.global_position.distance_to(position_before)<.025,"No towing during withdrawal")
	for member in [blade,parts[17]]:
		var tip: Marker3D = member.get_meta(&"oem_rig").datum
		check(pallet.to_local(tip.global_position).x<-.98,"Fork entirely withdrawn")
	check(not Bay.order(world.scrap_supply).ok,"Rig occupying the pickup refuses reset")
	# Turn away from the delivered skid and drive out of the pickup area.
	await hold(KEY_R,244)
	await ticks(48)
	await hold(KEY_W,286)
	await ticks(90)
	trace("Return")
	var repeat := Bay.order(world.scrap_supply)
	check(repeat.ok and repeat.parts.size()==2,"Reset supplies only a fresh loaded skid · "+repeat.error)
	if repeat.ok:
		await ticks(25)
		var replacement: InteractableObject = repeat.parts[0]
		check(replacement.global_position.distance_to(marks.global_transform*Bay.PICKUP.origin+Vector3.UP*.11)<.01,"Same pickup site")
		check(pallet.global_position.distance_to(position_before)<.025,"First delivery remains intact")
		check(not Bay.order(world.scrap_supply).ok,"Occupied pickup refuses second reset")

func restore() -> void:
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	menu.save_path = SAVE
	root.add_child(menu)
	current_scene = menu
	for button in menu.find_children("*","Button",true,false):
		if button.text=="Continue saved world":
			button.pressed.emit()
			break
	for tick in 160:
		await physics_frame
		if current_scene and current_scene!=menu and current_scene.world_ready: break
	check(current_scene and current_scene!=menu and current_scene.world_ready,"Restore FL-3 checkpoint")
	if not current_scene or current_scene==menu: return
	world = current_scene
	parts.clear()
	for id in serials: parts.append(WorldEntities.resolve(world,id))
	vc = parts[14]
	blade = parts[16]
	pallet = parts[23]
	pilot = world.optics.pilot
	await ticks(70)
	trace("Continue")
	check(vc.has_node("R_Marks/Berth"),"Berth reconstructed after Continue")
	check(not Bay.order(world.scrap_supply).ok,"Loaded checkpoint blocks unsafe resupply")
	check(not pilot.control and not pilot.forks.active,"No stale drive or mode")
	for member in [blade,parts[17]]:
		var locked: Dictionary = member.get_meta(&"oem_rig")
		check(locked.locked and locked.pinned and locked.input.is_zero_approx(),"Independent lock restored")
	check(pose.distance_to(Fork.position(blade))<.007,"Retain actual lift, width and tilt")
	check(pallet.global_position.y>.3 and not pallet.fastened,"Free load remains supported")
	if await link_up():
		await hold(KEY_K,16)
		check(pose.distance_to(Fork.position(blade))<.007,"Lock denies movement")
		tap(KEY_E)
		press(KEY_I,true)
		await ticks(20)
		var before := Fork.position(blade)
		check(before.y>pose.y+.04,"Unlock permits movement")
		parts[13].charge_wh = 0.
		await ticks(80)
		trace("Loss")
		check(not pilot.control and not pilot.forks.active and not world.machines.describe(vc).controlled,"Loss cancels ownership")
		check(before.distance_to(Fork.position(blade))<.015 and pallet.global_position.y>.3,"Passive brake with suspended load")
	world.queue_free()
	await process_frame
