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
	check(parts.size()==28,"Service carrier delivery")
	if parts.size()==28: await play()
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

## Feed actual mouse events with the angular error in the current view.
func point_at(point: Vector3) -> void:
	var camera: Camera3D = world.optics.camera
	for pass_id in 4:
		var dir := camera.to_local(point).normalized()
		var correction := Vector2(atan2(dir.x,-dir.z),-asin(dir.y))
		if correction.length()<.0004: break
		var motion := InputEventMouseMotion.new()
		motion.relative = correction / world.optics.actor.mouse_sensitivity
		if world.optics.pilot.tool.aiming: motion.relative /= .68
		motion.screen_relative = motion.relative
		root.push_input(motion,true)
		for i in 12: await physics_frame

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
	var mark := parts[14].to_global(Vector3(.285,.009,0))
	await point_at(mark)
	tap(KEY_E)
	for i in 6: await physics_frame
	print("Inspect ",pilot.readout()," aim ",world.optics.aim_hit(8.))
	check(actor.knowledge.has_inspected(parts[14].definition.object_id),"E inspects real front plate through gimbal")
	tap(KEY_T)
	for i in 5: await physics_frame
	var ui: Node = world.get_node("InteractionUI")
	check(pilot.loadout.visible,"T opens machine storage")
	check(ui.inventory.active and ui.inventory.panel.visible and ui.inventory.construct_pilot==pilot and ui.mounted.row.get_child_count()==2,"Stock inventory and hands plus dock hotbar")
	check(pilot.loadout.mounted_slots==[dock],"Only dock contributes an item slot")
	tap(KEY_T)
	for i in 4: await physics_frame
	check(dock.storage.items().is_empty() and tool.storage_owner==null,"Empty dock and loose red gun")
	await point_at(tool.global_position)
	tap(KEY_E)
	for i in 25: await physics_frame
	check(pilot.equipped==tool,"E equips the loose tool · "+pilot.readout())
	if pilot.equipped!=tool: return
	await point_at(mark)
	for i in 65: await physics_frame
	tap(KEY_1)
	for i in 12: await physics_frame
	check(dock.storage.items()==[tool] and not pilot.held,"1 stores the same tool")
	var loaded: Dictionary = world.machines.describe(parts[0])
	tap(KEY_2)
	for i in 60: await physics_frame
	check(pilot.equipped==tool and tool.state==InteractableObject.State.WORLD and not tool.freeze and dock.storage.items().is_empty(),"Draw from dock · "+pilot.readout())
	if pilot.equipped!=tool: return
	var empty: Dictionary = world.machines.describe(parts[0])
	print("Mass stowed ",loaded.mass_kg," drawn ",empty.mass_kg)
	check(absf(loaded.mass_kg-empty.mass_kg-tool.mass)<.001,"Item mass exactly once")
	await point_at(mark)
	mouse(MOUSE_BUTTON_RIGHT,true)
	for i in 90: await physics_frame
	check(pilot.tool.aiming,"RMB sight")
	var shot: InstalledFastener = tool.rounds.back()
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	for i in 24: await physics_frame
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
	check(absf(world.machines.describe(parts[0]).mass_kg-loaded.mass_kg)<.001,"Restore loaded mass")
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
	for i in 6: await physics_frame
	check(not pilot.held and extra.storage.contains(spare),"Hands key stays empty")
	tap(KEY_2)
	for i in 35: await physics_frame
	check(pilot.equipped==spare and dock.storage.contains(tool),"Reassigned rear slot draws outside arm reach")
	tap(KEY_1)
	for i in 35: await physics_frame
	check(extra.storage.contains(spare) and not pilot.held,"Return to rear socket")
	tap(KEY_3)
	for i in 55: await physics_frame
	check(pilot.equipped==tool,"Reassigned primary dock still draws")
	pilot.loadout.stow(extra)
	for i in 3: await physics_frame
	check(pilot.equipped==tool and extra.storage.items()==[spare] and not pilot.loadout.working(pilot.arm),"Full dock refuses second tool without displacing occupant")
	tap(KEY_1)
	for i in 50: await physics_frame
	check(dock.storage.contains(tool),"Hands returns tool to original dock")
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
	wall.global_transform = pilot.gun.grip_pose()
	graph.sync_body_transform(wall)
	tap(KEY_2)
	for i in 70: await physics_frame
	check(not pilot.held and dock.storage.contains(tool),"Blocked draw keeps exact identity")
	print("Blocked ",pilot.readout())
	wall.queue_free()
	for i in 5: await physics_frame
	tap(KEY_2)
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

	# A second full firing lane would not fit beside the first. Build a
	# shorter cart with its own rotated cartridge and a bare rear deck.
	var plan := OemPlatform.preview(14)
	var stock := {}
	for entry in supply.catalog: stock[entry.recipe] = entry
	plan[5].pose.origin = Vector3(-.228,VehicleReference.MODULE_Y,.040)
	plan[6].pose.origin = Vector3(.237,VehicleReference.MODULE_Y,.040)
	plan[7].pose.basis = Basis(Vector3.UP,deg_to_rad(166.))
	plan[7].pose.origin.z = -.110
	var y := VehicleReference.DECK_Y
	plan.append({"entry":stock.flat_bar_650mm,
		"pose":Transform3D(Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP),Vector3(.048,y-.018,.21)),
		"bolt":Vector3(-.05,0,-.017),"drill":Vector3.BACK})
	plan.append({"entry":stock.flat_plate_750mm,"pose":Transform3D(Basis.IDENTITY,Vector3(0,y,.43)),
		"bolt":Vector3(.048,.018,0),"backing":9})
	var second := OemPlatform.assemble_plan(supply,plan,AABB(Vector3(-.55,0,-1.21),Vector3(1.10,1.1,1.91)),[PI/2,-PI/2])
	check(second.ok,"Second carrier alongside first "+second.error)
	if not second.ok: return
	var bare: Dictionary = fresh.machines.describe(second.parts[0])
	# Fixture setup moves only the loose loaded socket. Use an ordinary
	# fastener and the original tool, never inject inventory into cart 2.
	extra.global_transform = second.parts[10].global_transform.translated_local(Vector3(.22,.019,.015))
	extra.linear_velocity = Vector3.ZERO
	extra.angular_velocity = Vector3.ZERO
	graph.sync_body_transform(extra)
	issue = graph.install(bolt,extra.to_global(Vector3(0,.019,.105)),-extra.global_basis.y,.1)
	check(issue.is_empty(),"Remount loaded rear dock "+issue)
	for i in 45: await physics_frame
	var other: Dictionary = fresh.machines.describe(second.parts[0])
	check(absf(other.mass_kg-bare.mass_kg-extra.definition.mass_kg-spare.mass)<.001,"Socket and contents add their mass once")
	check(fresh.robotics.act(other.cluster,&"pilot_machine").is_empty(),"Independent second control")
	for i in 6: await physics_frame
	check(pilot.loadout.mounted_slots==[extra],"No shared hotkeys across machines")
	tap(KEY_2)
	for i in 60: await physics_frame
	check(pilot.equipped==spare and extra.storage.items().is_empty() and tool.storage_owner==null,"Only second machine draws its own tool")
	tap(KEY_1)
	for i in 15: await physics_frame
	check(extra.storage.items()==[spare] and not pilot.held,"Second machine stores its own tool")
	tap(KEY_ESCAPE)

func swap_slots() -> void:
	for code in [KEY_2,KEY_3]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.shift_pressed = true
		event.pressed = true
		root.push_input(event,true)
		event.pressed = false
		root.push_input(event,true)
