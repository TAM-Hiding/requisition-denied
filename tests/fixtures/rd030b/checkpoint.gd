extends "res://tests/fixtures/rd027b/complex.gd"
## Exercise the live mechanical graph using a fabricated arm platform. Run a
## second process with -- --restore and the same disposable user directory.
const SAVE := "user://rd030b-checkpoint.json"

func run() -> void:
	if "--restore" in OS.get_cmdline_user_args():
		await restore_rig()
		if not failures:
			for suffix in ["", ".bak"]:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	else:
		var world := preload("res://scenes/facility.tscn").instantiate()
		world.world_save_path = SAVE
		root.add_child(world)
		current_scene = world
		for tick in 120:
			await physics_frame
			if world.world_ready: break
		if check(world.world_ready, "Facility ready"): await build_rig(world)
	if current_scene != null: current_scene.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("RD-030B administrative checkpoint: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

var supply: ScrapSupply
var graph: FasteningSystem
var recipes := {}
var center: Vector3

func part(code: String, pos: Vector3, bolt := Vector3.ZERO, yaw := 0.) -> InteractableObject:
	var item := supply.create_article(recipes[code],supply.next_id,Transform3D(Basis(Vector3.UP,yaw),center+pos))
	graph.sync_body_transform(item)
	if bolt != Vector3.ZERO:
		var error := graph.install(graph.create_round(FasteningTool.GRADES[1]),item.to_global(bolt),Vector3.DOWN,.11)
		check(error.is_empty(),code+" bolt "+error)
	return item

func build_rig(world: Node) -> void:
	supply = world.scrap_supply
	graph = world.fastening
	center = world.get_node("EngineeringTestHall").to_global(Vector3(1,.012,6))
	for entry in supply.catalog+supply.vehicle_catalog+supply.oem_catalog:
		recipes[entry.recipe] = entry
	var base := part("flat_plate_750mm",Vector3(0,.009,-.215))
	var extension := part("flat_plate_750mm",Vector3(0,.009,.215))
	for i in range(-16,16):
		var first := center+Vector3(.01*i,.018,0)
		var error := graph.weld(base,extension,first,first+Vector3.RIGHT*.01,Vector3.UP)
		if not check(error.is_empty(),"Bridge "+error): return
	for side: int in [-1,1]:
		var arm := part("oem_arm_2_left" if side<0 else "oem_arm_2_right",Vector3(.25*side,.018,-.215),Vector3(.0624,.026,-.0624),side*PI*.5)
		if side == 1:
			var rig: Dictionary = arm.get_meta(&"oem_rig")
			rig.targets = [-4.,46.,-9.]
			var link: InteractableObject = rig.joints.front()
			var local := Transform3D(Basis(Vector3.BACK,PI*.5),Vector3(0,.15,.052*.86+.009))
			var bar := supply.create_article(recipes["flat_bar_320mm"],supply.next_id,link.global_transform*local)
			graph.sync_body_transform(bar)
			graph.sync_body_transform(link)
			var fault := graph.install(graph.create_round(FasteningTool.GRADES[1]),bar.to_global(Vector3.BACK*.025),-bar.global_basis.z,.09)
			check(fault.is_empty(),"Moving spar shield "+fault)
			var start := link.to_global(Vector3(.0375,.09,.052*.86))
			fault = graph.weld(bar,link,start,start+link.global_basis.y*.01,link.global_basis.z)
			check(fault.is_empty(),"Spar reinforcement "+fault)
	var camera := part("oem_stalk",Vector3(0,.018,-.32),Vector3(.044,.022,-.044))
	world.robotics.assign(camera,"Weld annex",10,true)
	for row in [["oem_socket_bp_1","veh_battery_1",-.181,.171,.144],["oem_socket_vc","veh_cluster",.189,.151,.129]]:
		var at := Vector3(row[2],.018,.215)
		var receiver := part(row[0],at,Vector3(row[3],.026,row[4]))
		var pack := part(row[1],at+Vector3.UP*.024)
		var issue: String = world.robotics.insert(receiver,pack)
		check(issue.is_empty(),"Insert "+row[1]+" "+issue)
		if row[1]=="veh_cluster": pack.forward_quarters = 2
		else: pack.charge_wh = 17.
	for tick in 75: await physics_frame
	if failures: return
	verify_machine(world,camera)
	await publish(world,camera)

func verify_machine(world: Node, camera: VehicleModule) -> void:
	var machine: Dictionary = world.machines.describe(camera)
	if not check(machine.controlled and machine.batteries.size()==1 and machine.roles.get(&"arm",[]).size()==2,"Powered machine with both arms"): return
	check(machine.cluster.forward_quarters==2,"Configured forward direction")
	check(machine.batteries[0].charge_wh > 16. and machine.batteries[0].charge_wh <= 17.,"Partly discharged battery")
	check(camera.oem_primary and camera.oem_slot==10 and camera.oem_label=="Weld annex","Camera assignment")
	check(world.robotics.latch(machine.cluster)!=null and world.robotics.latch(machine.batteries[0])!=null,"Both retained")
	for arm in machine.roles[&"arm"]:
		if arm.get_meta(&"stock_recipe") != "oem_arm_2_right": continue
		var rig: Dictionary = arm.get_meta(&"oem_rig")
		check(rig.targets==[-4.,46.,-9.],"Independent actuator commands")
		var link: InteractableObject = rig.joints.front()
		for body in machine.members:
			if body.get_meta(&"stock_recipe","") == "flat_bar_320mm":
				check(world.fastening.between(body,link)!=null,"Stock fastened on shoulder spar")
				check(world.fastening.physics_root(body)!=world.fastening.physics_root(arm),"Separate moving island")
				return
	check(false,"Right arm with attached shield in complete machine")


func publish(world: Node, camera: VehicleModule = null) -> void:
	var actor: OtisController = world.get_node("Otis")
	actor.global_position = Vector3(0,.01,-4.1)
	for tick in 4: await physics_frame
	actor.camera.look_at(world.get_node("Terminal").global_position)
	var terminal: TerminalInteraction = world.terminal_session
	if not check(terminal.enter(),"Enter administrative terminal"): return
	var screen := terminal.screen_ui
	screen.navigation.get_child(screen.SECTIONS.find("Checkpoint")).pressed.emit()
	if not check(screen.submit_button.text=="SAVE FACILITY STATE","Select Checkpoint"): return
	screen.submit_button.pressed.emit()
	for tick in 10:
		await process_frame
		if not screen.submit_button.disabled: break
	print(screen.detail.text)
	check(screen.detail.text.begins_with("FACILITY STATE SAVED"),"Terminal confirms publication")
	if camera:
		var digest := FileAccess.get_sha256(SAVE)
		camera.oem_slot = 11
		screen.submit_button.pressed.emit()
		for tick in 10:
			await process_frame
			if not screen.submit_button.disabled: break
		camera.oem_slot = 10
		print(screen.detail.text)
		check(screen.detail.text.begins_with("SAVE DENIED") and WorldEntities.id_for(camera) in screen.detail.text and "PREVIOUS CHECKPOINT PRESERVED" in screen.detail.text,"Actionable failure through terminal")
		check(FileAccess.get_sha256(SAVE)==digest,"Denial leaves original bytes intact")
	terminal.leave()

func restore_rig() -> void:
	var original := WorldPersistence.load_candidate(SAVE)
	if not check(original.ok, "Cold checkpoint " + original.get("error", "")): return
	var digest := FileAccess.get_sha256(SAVE)
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	menu.save_path = SAVE
	root.add_child(menu)
	current_scene = menu
	for button in menu.find_children("*", "Button", true, false):
		if button.text == "Continue saved world":
			button.pressed.emit()
			break
	for tick in 120:
		await physics_frame
		if current_scene != null and current_scene != menu and current_scene.world_ready: break
	var world := current_scene
	if not check(world != null and world != menu and world.world_ready, "Cold Continue"): return
	var camera: VehicleModule
	for id in original.data.entities.records:
		if original.data.entities.records[id].definition=="oem_stalk":
			camera = WorldEntities.resolve(world,id)
	if not check(camera!=null,"Camera serial"): return
	verify_machine(world,camera)
	var pilot = world.optics.pilot
	check(pilot.control==null and pilot.move==Vector2.ZERO and pilot.held==null,"No pilot or held input")
	var roots := {}
	for connection in original.data.connections.bolts + original.data.connections.latches:
		roots[connection.a] = connection.root
		roots[connection.b] = connection.root
	var domains := WorldVehicles.control_domains(roots,original.data.entities.records)
	var links := 0
	for id in original.data.entities.records:
		var row: Dictionary = original.data.entities.records[id]
		if row.source=="link":
			links += 1
			var item: Node3D = WorldEntities.resolve(world,id)
			var pose: Transform3D = InventoryItem.parse_pose(row.pose)
			check(item and item.global_position.distance_to(pose.origin)<.01 and item.global_basis.get_rotation_quaternion().angle_to(pose.basis.get_rotation_quaternion())<.06,"Actual link pose "+id)
		if row.definition=="oem_arm_2_right":
			check(domains[roots[id]]==domains[roots[id+"-L0"]],"Authority spans articulated islands")
			reject_forgery(original.data,id)
		if row.definition=="veh_cluster":
			var bad: Dictionary = original.data.duplicate(true)
			bad.entities.records[id].forward_quarters = 4
			check(not WorldPersistence.validate(bad).is_empty(),"Reject impossible forward direction")
	check(links==6,"All moving bodies")
	await publish(world)
	check(FileAccess.get_sha256(SAVE+".bak")==digest,"Backup matches first generation")
	var second := WorldPersistence.load_candidate(SAVE)
	if not check(second.ok,"Reopen admin re-save"): return
	compare_bolts(original.data,second.data)
	check(second.data.connections.welding.welds.size()==33,"Welds retained")

func reject_forgery(data: Dictionary, id: String) -> void:
	var link := id+"-L0"
	var roots := {}
	roots[link] = link
	for member in [id,id+"-L1","fixed:fixture"]:
		roots[member] = link
		check(not WorldRobotics.validate_islands(roots,data.entities.records).is_empty(),"Reject invalid actuator connection "+member)
		roots.erase(member)
	for field in ["cartridge","pivot","mass","pose"]:
		var bad: Dictionary = data.duplicate(true)
		bad.entities.records[link][field] = {"cartridge":link,"pivot":1,"mass":1,"pose":bad.entities.records[id].pose}[field]
		check(not WorldPersistence.validate(bad).is_empty(),"Reject forged link "+field)
	var missing: Dictionary = data.duplicate(true)
	missing.entities.records.erase(link)
	check(not WorldPersistence.validate(missing).is_empty(),"Reject missing spar")
	var out_of_range: Dictionary = data.duplicate(true)
	out_of_range.entities.records[id].oem.targets[1] = 180.
	check(not WorldPersistence.validate(out_of_range).is_empty(),"Reject impossible arm goal")
