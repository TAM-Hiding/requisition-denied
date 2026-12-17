extends "res://tests/fixtures/rd030b6/mobility.gd"

var saved := {}
var dock_id := ""
var tool_id := ""
var rack_id := ""
var recovered_id := 0
var parts: Array[InteractableObject] = []

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = int(OS.get_environment("TRIAL"))
	root.add_child(world)
	current_scene=world
	while not world.world_ready: await physics_frame
	for i in 12: await physics_frame
	var panel: ScrapPanel = world.robotics_session.scrap_panel
	world.scrap_supply.delivered.connect(func(part): parts.append(part))
	panel._tabs[3].pressed.emit()
	panel.select_stock(12)
	panel.dispense_button.pressed.emit()
	print("Hall M · ",panel.feedback.text," · ",parts.size())
	check(parts.size()==19,"Service carrier delivery")
	if parts.size()==19: await play()
	world.queue_free()
	await process_frame
	if not saved.is_empty(): await restore()
	print("B.7.1 carrier · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func press(code: Key,down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event,true)

func tap(code: Key) -> void:
	press(code,true)
	press(code,false)

func mouse(button: MouseButton,down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	root.push_input(event,true)

func pilot_from_menu(machine: Dictionary) -> bool:
	var actor: OtisController = world.get_node("Otis")
	var ui: Node = world.get_node("InteractionUI")
	# Stage only Otis beside the delivered VC, looking at its top cover.
	var look: Vector3 = machine.cluster.to_global(Vector3.UP*.08)
	var foot: Vector3 = look + machine.cluster.global_basis.x*.95
	foot.y = .015
	actor.global_position = foot
	actor.velocity = Vector3.ZERO
	actor.global_rotation.y = atan2(foot.x-look.x,foot.z-look.z)
	world.fastening.sync_body_transform(actor)
	actor.camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for i in 14: await physics_frame
	actor.camera.look_at(look)
	for i in 3: await physics_frame
	# Headless DisplayServer cannot capture a mouse. Enter through the
	# same E context dispatcher with its live, range-checked reticle.
	if DisplayServer.get_name()=="headless" and not ui.gameplay_input_allowed():
		ui.interact_with_target(false)
	else:
		tap(KEY_E)
	for i in 4: await physics_frame
	check(ui.menu_open and ui.menu_target==machine.cluster,"E opens physical VC menu")
	if not ui.menu_open: return false
	var index: int = ui.menu_actions.find(&"pilot_machine")
	check(index>=0 and not ui.menu_items.get_child(index).disabled,"Pilot available on the installed cluster")
	if index<0: return false
	ui.menu_items.get_child(index).pressed.emit()
	for i in 6: await physics_frame
	check(world.optics.pilot.control==machine.cluster,"Pilot")
	return world.optics.pilot.control==machine.cluster

func play() -> void:
	for i in 120: await physics_frame
	var dock := parts[11] as PhysicalContainer
	var tool := parts[13] as FasteningTool
	var pilot: OemPilot = world.optics.pilot
	var graph: FasteningSystem = world.fastening
	var machine: Dictionary = world.machines.describe(parts[0])
	print("Machine mass ",machine.mass_kg," stored ",dock.storage.items())
	if not await pilot_from_menu(machine): return
	var actor: OtisController = world.get_node("Otis")
	var previous := actor.equipment.held_item()
	var belt := actor.equipment.workshop.belt
	for i in 30: await physics_frame
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(20,49)
	motion.screen_relative = motion.relative
	root.push_input(motion,true)
	for i in 24: await physics_frame
	tap(KEY_E)
	for i in 6: await physics_frame
	print("Inspect ",pilot.readout()," aim ",world.optics.aim_hit(8.))
	check(actor.knowledge.has_inspected(parts[14].definition.object_id),"E inspects real front plate through gimbal")
	tap(KEY_T)
	for i in 5: await physics_frame
	var ui: Node = world.get_node("InteractionUI")
	check(pilot.loadout.visible,"T opens machine storage")
	check(ui.mounted.sheet.visible and ui.mounted.row.get_child_count()==1,"Visible sheet and hotbar")
	check(pilot.loadout.mounted_slots==[dock],"Only dock contributes an item slot")
	tap(KEY_T)
	tap(KEY_1)
	for i in 60: await physics_frame
	check(pilot.held==tool and tool.state==InteractableObject.State.WORLD and not tool.freeze and dock.storage.items().is_empty(),"Draw from dock · "+pilot.readout())
	if pilot.held!=tool: return
	var empty: Dictionary = world.machines.describe(parts[0])
	print("Mass stowed ",machine.mass_kg," drawn ",empty.mass_kg)
	check(absf(machine.mass_kg-empty.mass_kg-tool.mass)<.001,"Item mass exactly once")
	mouse(MOUSE_BUTTON_RIGHT,true)
	for i in 10: await physics_frame
	check(pilot.tool.aiming,"RMB sight")
	var shot: InstalledFastener = tool.rounds.back()
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	for i in 8: await physics_frame
	var joint := graph.between(parts[14],parts[15])
	print("Install ",pilot.readout()," joint ",joint)
	check(joint!=null and shot in joint.bolts and tool.rounds.size()==19,"Fire the real round into plate pair")
	tap(KEY_B)
	for i in 5: await physics_frame
	var rack := parts[12] as ScrapSupply.EquipmentStock
	check(rack.rounds.size()==59 and tool.rounds.size()==20,"Reach finite rack and replenish")
	tap(KEY_R)
	for i in 2: await physics_frame
	check(tool.removing,"R arms removal")
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	for i in 8: await physics_frame
	print("Remove ",pilot.readout())
	check(shot in tool.recovered and not graph.between(parts[14],parts[15]),"Recover original round")
	recovered_id = shot.id
	mouse(MOUSE_BUTTON_RIGHT,false)
	tap(KEY_1)
	for i in 45: await physics_frame
	check(not pilot.held and tool.storage_owner==dock.storage and dock.storage.items()==[tool],"Restow · "+pilot.readout())
	check(absf(world.machines.describe(parts[0]).mass_kg-machine.mass_kg)<.001,"Restore loaded mass")
	check(actor.equipment.held_item()==previous and actor.equipment.workshop.belt==belt and world.bolt_tool!=tool,"No Otis equipment transfer")
	var start: Vector3 = machine.root.global_position
	press(KEY_S,true)
	for i in 40: await physics_frame
	press(KEY_S,false)
	for i in 60: await physics_frame
	var travel: float = machine.root.global_position.distance_to(start)
	print("Loaded wheel travel ",travel)
	check(travel>.025 and machine.root.global_basis.y.y>.94,"Reverse with stowed tool")
	tap(KEY_ESCAPE)
	for i in 8: await physics_frame
	check(not world.optics.active() and not pilot.loadout.visible and pilot.loadout.mounted_slots.is_empty() and actor.controls_enabled,"Exit clears hotbar")
	dock_id = WorldEntities.id_for(dock)
	tool_id = WorldEntities.id_for(tool)
	rack_id = WorldEntities.id_for(rack)
	var snapshot := WorldPersistence.capture(world)
	var issue := WorldPersistence.validate(snapshot.data) if snapshot.ok else String(snapshot.error)
	check(issue.is_empty(),"Save carrier "+issue)
	if issue.is_empty(): saved = snapshot.data

func restore() -> void:
	var fresh := preload("res://scenes/facility.tscn").instantiate()
	fresh.pending_world = saved
	root.add_child(fresh)
	current_scene = fresh
	var issue: String = await fresh.world_restored
	check(issue.is_empty(),"Restore carrier "+issue)
	if issue.is_empty():
		var dock := WorldEntities.resolve(fresh,dock_id) as PhysicalContainer
		var tool := WorldEntities.resolve(fresh,tool_id) as FasteningTool
		var rack := WorldEntities.resolve(fresh,rack_id) as ScrapSupply.EquipmentStock
		check(is_instance_valid(dock) and dock.fastened and dock.storage.items()==[tool] and tool.storage_owner==dock.storage,"One stored identity after reload")
		check(is_instance_valid(tool) and tool.rounds.size()==20 and tool.recovered.size()==1 and tool.recovered[0].id==recovered_id,"Magazine and recovered serial after reload")
		check(is_instance_valid(rack) and rack.rounds.size()==59,"Rack after reload")
		world = fresh
		await access(fresh,dock,tool)
	fresh.queue_free()
	await process_frame

func access(fresh: Node,dock: PhysicalContainer,tool: FasteningTool) -> void:
	var graph: FasteningSystem = fresh.fastening
	var machine: Dictionary = fresh.machines.describe(dock)
	var pilot: OemPilot = fresh.optics.pilot
	var rail: InteractableObject
	for member in machine.members:
		if member.get_meta(&"machine_module","")=="equip_rail": rail = member
	var link := graph.between(dock,rail)
	check(is_instance_valid(link),"Restored rail connection")
	if not link: return
	for i in 45: await physics_frame
	check(fresh.robotics.act(machine.cluster,&"pilot_machine").is_empty(),"Resume carrier")
	for i in 10: await physics_frame
	# A second ordinary dock on the rear plate is well outside the jaw plane.
	var deck: InteractableObject
	for member in machine.members:
		if member.get_meta(&"stock_recipe","")=="flat_plate_750mm":
			if deck==null or machine.cluster.to_local(member.global_position).z>machine.cluster.to_local(deck.global_position).z:
				deck = member
	var supply: ScrapSupply = fresh.scrap_supply
	var extra := supply.create_article(supply.equipment_catalog[1],supply.next_id,deck.global_transform.translated_local(Vector3(.22,.019,.015))) as PhysicalContainer
	graph.sync_body_transform(extra)
	var bolt := graph.create_round(FasteningTool.GRADES[0])
	var issue := graph.install(bolt,extra.to_global(Vector3(0,.019,.105)),-extra.global_basis.y,.1)
	check(issue.is_empty(),"Bolt rear dock "+issue)
	var spare := supply.create_article(supply.equipment_catalog[4],supply.next_id,extra.global_transform*ScrapSupply.EquipmentStock.DOCK_POSE)
	check(extra.storage.insert(spare).is_empty(),"Rear dock loaded")
	for i in 4: await physics_frame
	check(pilot.loadout.mounted_slots==[dock,extra],"Two real slots")
	swap_slots()
	for i in 3: await physics_frame
	check(pilot.loadout.mounted_slots==[extra,dock],"Slot reassignment follows hardware")
	tap(KEY_1)
	for i in 130: await physics_frame
	check(not pilot.held and extra.storage.contains(spare),"Unreachable tool stays secured")
	print("Back slot ",pilot.readout())
	tap(KEY_2)
	for i in 55: await physics_frame
	check(pilot.held==tool,"Reassigned primary dock still draws")
	tap(KEY_1)
	for i in 3: await physics_frame
	check(pilot.held==tool and extra.storage.items()==[spare] and not pilot.loadout.working(pilot.arm),"Full dock refuses second tool without displacing occupant")
	tap(KEY_2)
	for i in 50: await physics_frame
	check(dock.storage.contains(tool),"Reassigned hotkey returns tool to original dock")
	check(graph.remove(bolt),"Detach loaded rear dock")
	for i in 4: await physics_frame
	check(pilot.loadout.mounted_slots==[dock] and extra.storage.contains(spare),"Detached inventory stays with physical dock")
	# A solid obstruction inside the volume the tool would occupy.
	var wall := StaticBody3D.new()
	var blocker := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.05,.035,.04)
	blocker.shape = shape
	wall.add_child(blocker)
	fresh.add_child(wall)
	wall.global_transform = dock.global_transform.translated_local(Vector3.UP*.165)
	graph.sync_body_transform(wall)
	tap(KEY_1)
	for i in 70: await physics_frame
	check(not pilot.held and dock.storage.contains(tool),"Blocked draw keeps exact identity")
	print("Blocked ",pilot.readout())
	wall.queue_free()
	for i in 5: await physics_frame
	tap(KEY_1)
	for i in 60: await physics_frame
	check(pilot.held==tool,"Restored tool remains drawable "+pilot.readout())
	if pilot.held!=tool: return
	check(graph.remove(link.bolts[0]),"Detach while independent grip is loaded")
	for i in 5: await physics_frame
	check(pilot.held==tool and pilot.loadout.mounted_slots.is_empty(),"No ghost slot or transfer on detach")
	tap(KEY_1)
	for i in 4: await physics_frame
	check(pilot.held==tool and not dock.storage.contains(tool),"Nearby loose dock cannot accept stow")
	for battery in machine.batteries: battery.charge_wh=0.
	for i in 8: await physics_frame
	check(not fresh.optics.active() and not pilot.held and tool.storage_owner==null and tool.state==InteractableObject.State.WORLD,"Power loss returns free tool to world")

	var second := preload("res://scripts/scrap/service_carrier.gd").new().order(supply)
	check(second.ok,"Second carrier alongside first")
	if not second.ok: return
	for i in 45: await physics_frame
	var other: Dictionary = fresh.machines.describe(second.parts[0])
	check(fresh.robotics.act(other.cluster,&"pilot_machine").is_empty(),"Independent second control")
	for i in 6: await physics_frame
	check(pilot.loadout.mounted_slots==[second.parts[11]],"No shared hotkeys across machines")
	tap(KEY_1)
	for i in 60: await physics_frame
	check(pilot.held==second.parts[13] and extra.storage.contains(spare) and tool.storage_owner==null,"Only second machine draws its own tool")
	tap(KEY_ESCAPE)

func swap_slots() -> void:
	for code in [KEY_1,KEY_2]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.shift_pressed = true
		event.pressed = true
		root.push_input(event,true)
		event.pressed = false
		root.push_input(event,true)
