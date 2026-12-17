extends "res://tests/fixtures/rd030b71/carrier.gd"
const Service := preload("res://scripts/scrap/service_carrier.gd")

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 12: await physics_frame
	var supply: ScrapSupply = world.scrap_supply
	var plan := OemPlatform.preview(14)
	var stock := {}
	for row in supply.catalog + supply.equipment_catalog: stock[row.recipe] = row
	plan[5].pose.origin = Vector3(-.228,VehicleReference.MODULE_Y,.040)
	plan[6].pose.origin = Vector3(.237,VehicleReference.MODULE_Y,.040)
	plan[7].pose.basis = Basis(Vector3.UP,deg_to_rad(166.))
	plan[7].pose.origin.z = -.110
	var y := VehicleReference.DECK_Y
	plan.append({"entry":stock.flat_bar_650mm,
		"pose":Transform3D(Service.SPINE,Vector3(.048,y-.018,.21)),
		"bolt":Vector3(-.05,0,-.017),"drill":Vector3.BACK})
	plan.append({"entry":stock.flat_plate_750mm,"pose":Transform3D(Basis.IDENTITY,Vector3(0,y,.43)),
		"bolt":Vector3(.048,.018,0),"backing":9})
	plan.append({"entry":stock.equip_dock,"pose":Transform3D(Basis.IDENTITY,Vector3(.22,y+.019,.445)),
		"bolt":Vector3(0,.019,.105),"backing":10})
	plan.append({"entry":stock.solid_block_220mm,
		"pose":Transform3D(Service.PLATE,Vector3(-.22,.110,-.93))})
	plan.append({"entry":stock.equip_tool,
		"pose":Transform3D(Basis(Vector3.UP,-.32),Vector3(-.22,.331,-.93))})
	Service.new()._target(plan,stock,-.15,-2.07)
	var result := OemPlatform.assemble_plan(supply,plan,AABB(Vector3(-.69,0,-2.28),Vector3(1.38,1.1,3.)),[PI/2,-PI/2])
	check(result.ok,"Assemble rear socket carrier "+result.error)
	if result.ok:
		parts.assign(result.parts)
		Service.mark_plate(parts[14],1)
		for i in 75: await physics_frame
		await play()
	world.queue_free()
	await process_frame
	print("B.7.2 rear socket · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func play() -> void:
	var machine: Dictionary = world.machines.describe(parts[0])
	if not await pilot_from_menu(machine): return
	var pilot: OemPilot = world.optics.pilot
	var dock := parts[11] as PhysicalContainer
	var tool := parts[13] as FasteningTool
	await point_at(tool.global_position)
	tap(KEY_E)
	for i in 35: await physics_frame
	check(pilot.equipped==tool,"Alternate approach "+pilot.readout())
	if not pilot.equipped: return
	var mark := parts[14].to_global(Service.MARKS[1])
	mouse(MOUSE_BUTTON_RIGHT,true)
	await point_at(mark)
	for i in 75: await physics_frame
	var round_id := tool.rounds.back() as InstalledFastener
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	for i in 6: await physics_frame
	var joint: FastenerConnection = world.fastening.between(parts[14],parts[15])
	check(joint and round_id in joint.bolts,"Custom install "+pilot.readout())
	if joint:
		print("Custom pad error %.2f mm" % [1000.*round_id.head().distance_to(mark)])
		tap(KEY_R)
		for i in 24: await physics_frame
		mouse(MOUSE_BUTTON_LEFT,true)
		mouse(MOUSE_BUTTON_LEFT,false)
		for i in 6: await physics_frame
		check(round_id in tool.rounds,"Custom removal "+pilot.readout())
	mouse(MOUSE_BUTTON_RIGHT,false)
	tap(KEY_1)
	for i in 45: await physics_frame
	check(dock.fastened and dock.storage.items()==[tool] and not pilot.held,"Rear socket stow")
	tap(KEY_C)
	tap(KEY_2)
	for i in 30: await physics_frame
	check(pilot.equipped==tool and not pilot.engineering,"Chase draw without jogging")
	tap(KEY_X)
	check(not pilot.held and not tool.storage_owner and not tool.has_meta(&"equipped_arm") and not tool.freeze,"X returns loose tool "+pilot.readout())
	tap(KEY_ESCAPE)
