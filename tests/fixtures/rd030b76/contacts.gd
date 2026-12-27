extends "res://tests/fixtures/rd029/seam.gd"
## Scripted placement isolates the receiver and graph. exchange.gd covers
## reticle operation on a moving machine with the ordinary equipment UI.
var supply: ScrapSupply
var graph: FasteningSystem
var service: RoboticsService
var parts := {}

func start() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	supply = world.scrap_supply
	graph = world.fastening
	service = world.robotics
	for row in supply.catalog+supply.oem_catalog+supply.vehicle_catalog: parts[row.recipe] = row

func stock(code: String, offset: Vector3) -> InteractableObject:
	var body := supply.create_article(parts[code],supply.next_id,Transform3D(Basis.IDENTITY,center+offset))
	graph.sync_body_transform(body)
	return body

func bolt(face: InteractableObject, plate: InteractableObject, land: Vector3) -> InstalledFastener:
	var round := graph.create_round(FasteningTool.GRADES[1])
	var issue := graph.install(round,face.to_global(land),-face.global_basis.y,.10)
	check(issue.is_empty() and round.a==face and round.b==plate,"True mounting surfaces · "+issue)
	return round

func run() -> void:
	await start()
	probe()
	world.queue_free()
	await process_frame
	print("B.7.6 receiver contacts · %d checks · %d failures" % [checks,failures])
	quit(int(failures!=0))

func probe() -> void:
	var deck := stock("flat_plate_750mm",Vector3.DOWN*.009)
	var socket := stock("oem_bs_02",Vector3.ZERO) as VehicleModule
	var mount := bolt(socket,deck,Vector3(.115,.027,.073))
	var pack := stock("oem_bp_02",Vector3.UP*.115) as VehicleModule
	pack.charge_wh = 58.5
	var legacy := stock("veh_battery_1",Vector3.LEFT) as VehicleModule
	var micro := stock("oem_bp_01",Vector3.RIGHT) as VehicleModule
	check(not service.accepts(socket,legacy) and not service.accepts(socket,micro),"Identical service class cannot bypass keying")
	check(not service.insert(socket,micro).is_empty(),"Wrong article refused")
	check(world.machines.describe(socket).available_w==0 and world.machines.describe(pack).available_w==0,"No power from proximity")
	check(world.machines.describe(legacy).available_w==0,"Loose legacy pack does not power an assembly")
	var base := stock("flat_plate_280mm",Vector3(1,-.009,0))
	bolt(micro,base,Vector3(.064,.019,0))
	check(world.machines.describe(base).available_w==0,"A structural bolt into the casing cannot bypass the keyed contacts")
	var start_pose := pack.global_transform
	pack.global_basis = Basis(Vector3.UP,PI)
	graph.sync_body_transform(pack)
	check(service.insert(socket,pack).contains("arrows"),"Reverse polarity rejected")
	pack.global_transform = start_pose.translated_local(Vector3.RIGHT*.045)
	graph.sync_body_transform(pack)
	check(service.insert(socket,pack).contains("Centre"),"Outside rails rejected")
	pack.global_transform = start_pose
	pack.linear_velocity = Vector3.DOWN*2.
	graph.sync_body_transform(pack)
	check(service.insert(socket,pack).contains("settle"),"Reject flying pack")
	pack.linear_velocity = Vector3.ZERO
	# An off-axis strip between the two clear poses misses a centre ray.
	var strip := stock("flat_plate_280mm",Vector3(.202,.087,0))
	check(service.insert(socket,pack)=="Clear the socket bay","Swept flange rejected an occluded edge")
	check(not pack.fastened and pack.global_transform==start_pose and service.latch(socket)==null and pack.charge_wh==58.5,
		"Blocked transfer leaves ownership, pose, charge and latch untouched")
	strip.global_position += Vector3.BACK
	graph.sync_body_transform(strip)
	deck.linear_velocity = Vector3(.32,0,.04)
	deck.angular_velocity = Vector3(.1,.3,.04)
	var motion := deck.linear_velocity
	var issue := service.insert(socket,pack)
	check(issue.is_empty(),"Clear moving insertion "+issue)
	if issue: return
	check(graph.physics_root(pack)==deck and deck.linear_velocity==motion,"No carrier launch on retention")
	var link := service.latch(socket)
	check(link!=null and link.b==pack and pack.fastened and not graph.compatible(pack),"Exclusive physical retention")
	check(not service.insert(socket,pack).is_empty() and graph.incident(pack).size()==1,"No double latch")
	# Abort the physical menu transaction by looking away before pressing
	# the button. The revalidated eye ray must prevent any state transition.
	var otis: OtisController = world.get_node("Otis")
	var ui := world.get_node("InteractionUI")
	otis.global_position = center + Vector3(0,-.65,.68)
	otis.camera.look_at(pack.to_global(Vector3.UP*.04))
	ui.open_menu(pack)
	check(ui.menu_open and ui.menu_actions.has(&"release_latch"),"Access actual latch release")
	otis.camera.look_at(otis.camera.global_position + Vector3.RIGHT)
	ui.perform_action(&"release_latch")
	check(service.latch(pack)==link and pack.fastened,"Interrupted targeting keeps pack connected")
	ui.close_menu()
	var live: Dictionary = world.machines.describe(deck)
	check(live.available_w==2000. and live.batteries==[pack],"Visible to correct live bank once")
	var seated := pack.global_transform
	pack.global_position += Vector3.UP*.004
	check(world.machines.describe(deck).available_w==0,"Contact separation opens circuit")
	MachinePower.draw(live,1000.,.1)
	check(pack.charge_wh==58.5,"Invalidated contact cannot drain cached bank")
	pack.global_transform = seated
	socket.definition.condition = "broken"
	check(world.machines.describe(deck).available_w==0,"Damaged socket opens circuit")
	socket.definition.condition = "working"
	deck.set_meta(CraneRigging.ATTACHED_META,true)
	check(not service.withdraw(pack).is_empty() and service.latch(pack)==link and pack.fastened,"Interrupted release retains the same pack and pawls")
	deck.remove_meta(CraneRigging.ATTACHED_META)
	var before := deck.linear_velocity+deck.angular_velocity.cross(
		pack.to_global(pack.definition.properties.center_of_mass_local)-deck.to_global(deck.center_of_mass))
	check(service.withdraw(socket).is_empty() and not pack.fastened,"Open latch from receiver")
	check(deck.linear_velocity==motion and pack.linear_velocity.distance_to(before)<.0001 and pack.angular_velocity==deck.angular_velocity,
		"Pack leaves with inherited motion at COM")
	check(pack.global_transform.origin.distance_to(seated.origin)<.0001 and pack.charge_wh==58.5 and not pack.freeze,
		"Interrupted lift leaves real loose article in tray")
	check(world.machines.describe(deck).available_w==0 and world.machines.describe(pack).available_w==0,"Open contacts stay dead")
	check(service.insert(socket,pack).is_empty() and world.machines.describe(deck).available_w==2000.,"Reseat without recharge")
	check(graph.remove(mount) and service.latch(pack)!=null,"Break tray mount, preserve keeper")
	check(world.machines.describe(deck).available_w==0 and world.machines.describe(socket).available_w==0,"Detached tray has no live output")
	check(service.withdraw(pack).is_empty() and service.latch(pack)==null,"Recover detached cell")
	print("Release velocity ",before," · retained ",pack.charge_wh," Wh")
