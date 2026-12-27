extends "res://tests/fixtures/shop_build/collection.gd"
## Replace the stock Mantis pack with a real bolted receiver. Two ordinary
## pilot grips suspend loose steel. Simulate a contact opening at the latch.
func run() -> void:
	root.size = Vector2i(1280,720)
	var world := preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = 0
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 12: await physics_frame
	var shop := Collection.new()
	var kit := shop.order_design(world.scrap_supply,0)
	check(kit.ok, "Build Mantis")
	if kit.ok: await outage(world,shop,kit.parts)
	world.queue_free()
	for i in 4: await physics_frame
	print("B.7.6 suspended outage · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func outage(world: Node, shop, parts: Array) -> void:
	var graph: FasteningSystem = world.fastening
	var prior: VehicleModule = parts[14]
	var vc: VehicleModule = parts[15]
	var deck := graph.incident(prior)[0].other(prior)
	check(graph.remove(graph.incident(prior)[0].bolts[0]),"Remove direct battery")
	prior.global_position = Vector3(3,.02,16)
	graph.sync_body_transform(prior)
	var tray := shop.make_part("oem_bs_02",Vector3(-.153,.554,.43)) as VehicleModule
	var issue: String = shop.fit(tray,deck,Vector3(-.115,.027,.073))
	check(issue.is_empty(),"Receiver drilled to rear deck "+issue)
	if issue: return
	var cell := shop.make_part("oem_bp_02",Vector3(-.153,.620,.43)) as VehicleModule
	issue = world.robotics.insert(tray,cell)
	check(issue.is_empty(),"Seat compact pack "+issue)
	if issue: return
	for i in 120: await physics_frame
	# Measure the existing menu layout with the real diagnostics message.
	var ui = world.get_node("InteractionUI")
	ui.title.text = cell.definition.display_name
	ui.information.text = world.vehicle_operation.diagnostics(cell)
	ui.menu_items.hide()
	ui.panel.show()
	for i in 3: await process_frame
	print("PANEL ",ui.panel.get_rect()," in ",root.get_visible_rect(),"\n",ui.information.text)
	check(root.get_visible_rect().encloses(ui.panel.get_rect()), "Flat pack diagnostics fit at 1280 × 720")
	ui.panel.hide()
	var view: OemOptics = world.optics
	var pilot := view.pilot
	issue = pilot.start(vc)
	check(issue.is_empty(),"Pilot receiver-powered carrier "+issue)
	if issue: return
	preload("res://tests/fixtures/rd030b71/engineering.gd").enter(view)
	var cargo: Array[InteractableObject] = []
	var arms: Array[VehicleModule] = []
	for i in 2:
		var palm: Marker3D = pilot.arm.get_meta(&"oem_rig").datum
		arms.append(pilot.arm)
		cargo.append(specimen(world,palm.global_transform.translated_local(Vector3.UP*.068)))
		key(view,KEY_G)
		key(view,KEY_G,false)
		await physics_frame
		key(view,KEY_TAB)
		key(view,KEY_TAB,false)
	for i in 20: await physics_frame
	var live: Dictionary = world.machines.describe(vc)
	print("HOLD ",live.demand_w," W billed ", live.power_w," W · ",live.mass_kg," kg carrier")
	check(live.batteries==[cell] and live.oem_demand==370. and live.power_w==374., "Two active MA-2 arms, two optics, one controller")
	var starts: Array[Vector3] = []
	var previous: Array[Vector3] = []
	for i in 2:
		var grip = pilot.grips[arms[i]]
		check(grip.held==cargo[i] and grip.load_n>0. and not cargo[i].freeze, "Suspended cargo %d" % i)
		print("BEFORE ",i," mass ",cargo[i].mass," y ",cargo[i].global_position.y," v ",cargo[i].linear_velocity," load N ",grip.load_n)
		starts.append(cargo[i].global_position)
		previous.append(cargo[i].linear_velocity)
	var wh := cell.charge_wh
	var base := vc.global_position
	issue = world.robotics.withdraw(cell)
	check(issue.is_empty() and not world.machines.describe(vc).controlled,"Last contact opens "+issue)
	for i in 2:
		check(cargo[i].linear_velocity.is_equal_approx(previous[i]), "No release impulse")
	for i in 3: await physics_frame
	check(not view.active() and pilot.grips.is_empty() and vc.parking_brake,"Pilot disconnects, grips release, park holds")
	for arm in arms:
		for link in arm.get_meta(&"oem_rig").joints:
			check(link.commanded_w==0., "Joint brake commands zero work")
	for i in 12: await physics_frame
	for i in 2:
		var fall := starts[i].y-cargo[i].global_position.y
		print("AFTER ",i," descent m ",fall," v ",cargo[i].linear_velocity)
		check(fall>.05 and cargo[i].linear_velocity.length()<4. and not cargo[i].fastened, "Free fall without stored impulse")
	check(vc.global_position.distance_to(base)<.025 and cell.charge_wh==wh, "Braked carrier, loose cell isolated")
	issue = world.robotics.insert(tray,cell)
	check(issue.is_empty() and cell.charge_wh==wh,"Reconnect hot cell with exact remaining charge "+issue)
	for i in 8: await physics_frame
	check(world.machines.describe(vc).controlled and not view.active() and pilot.grips.is_empty() and vc.parking_brake,
		"Power returns without remote motion or reacquiring cargo")
