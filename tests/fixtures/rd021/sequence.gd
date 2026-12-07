extends "res://tests/fixtures/world_restart.gd"
## Reuses real menu/CRT input, seven shop-stock pieces and the mechanical
## fixture from the cross-version test. Each process starts a new SceneTree.
var rng := RandomNumberGenerator.new()
var actions: Array[String] = []
var cr: BridgeCrane
var actor: OtisController
var shop: WorkshopEquipment
var generation := int(OS.get_environment("RD_SEQUENCE_GENERATION"))
var starting_file: Dictionary
var output_error := ""
var load_delta := 0.0

func checkpoint(label: String) -> bool:
	var result := WorldPersistence.save(scene)
	actions.append(label)
	if not check(result.ok, label + ": " + String(result.get("error",""))):
		return false
	var read := WorldPersistence.load_candidate()
	return check(read.ok, "Published bytes validate: " + label)

func full_trips() -> void:
	cr.adjust_hook_steps(95, false)
	await frames(720)
	for i in cr.maintenance.impact_threshold:
		if i > 0:
			cr.set_controls(-1, 0, false)
			await frames(200)
		cr.set_controls(1, 0, false)
		await frames(780 if i == 0 else 420)
		check(cr.maintenance.impact_count == (i+1) % cr.maintenance.impact_threshold, "One qualifying physical endstop impact per trip")
	cr.clear_controls()
	check(cr.maintenance.events.size() == 1 and not cr.maintenance.motion_allowed(&"trolley",1),"High-speed operator travel damaged trolley")
	for part in cr.maintenance.components.values():
		if part.condition != MaintenanceComponent.Condition.OPERATIONAL:
			part.repair()
	# Return the overhead outlet to the fabrication team's standard pick point.
	for tick in 1100:
		var err := -1.5 - cr.trolley.position
		if absf(err) < 0.012 and absf(cr.trolley.velocity) < 0.03:
			break
		cr.set_controls(clampf(err * 1.3, -1,1),0,false)
		await frames(1)
	cr.clear_controls()
	cr.adjust_hook_steps((5.75-cr.suspension.target)/cr.hoist_step,false)
	await frames(540)
	check(absf(cr.trolley.position+1.5)<0.04,"Returned to assembly rigging station")

func damage(axis: StringName, side: int) -> void:
	for part in cr.maintenance.components.values():
		if part.condition != MaintenanceComponent.Condition.OPERATIONAL:
			part.repair()
	var before := cr.maintenance.events.size()
	for i in cr.maintenance.impact_threshold:
		if cr.maintenance.events.size() > before:
			break
		cr.maintenance.register_impact(axis, side, 1.28)
	check(cr.maintenance.events.size() == before+1 and not cr.maintenance.motion_allowed(axis,side), "Additional incident breaks selected axis")

func varied() -> void:
	var order: Array[String] = ["belt","pouches","tools","locker","plant","aurora","search","furniture","repair","damage","floor_anchor","wrench"]
	for i in range(order.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var old := order[i]
		order[i] = order[j]
		order[j] = old
	var bench: WorkshopEquipmentBench = scene.equipment_bench
	for action in order:
		match action:
			"belt":
				shop.choose(1)
				var belt := shop.belt
				if check(shop.take_off(true).is_empty(),"Remove loaded belt to world"):
					checkpoint("loose belt")
					check(shop.wear(belt,true).is_empty(),"Re-equip same belt")
				for i in 1500:
					actor.locomotion.try_turn(0.0017)
			"pouches":
				var module: WorkshopWearable = bench.registry[bench.WRENCH_HOLSTER]
				var slot: Vector2i = shop.belt.mounts[module]
				var changed := false
				for i in shop.belt.mounting_cells:
					var cell := (slot.x+i+1)%shop.belt.mounting_cells
					if cell != slot.x and shop.rearrange(module,cell,slot.y).is_empty():
						changed = true
						break
				check(changed,"Rearrange mounted holster")
				check(shop.assign(8,module).is_empty(),"Bind moved holster")
			"tools":
				check(shop.choose(1).is_empty(),"Stow current tool")
				check(shop.choose(2).is_empty(),"Draw Uni-Bolt from thigh")
				var item := actor.equipment.held_item()
				if check(actor.equipment.drop().ok,"Drop held tool"):
					checkpoint("dropped tool")
					check(actor.equipment.pick_up(item).ok,"Retrieve dropped tool")
					check(shop.transfer(item,shop.thigh_socket.storage).is_empty(),"Return tool to socket")
			"locker":
				locker().doors[rng.randi_range(0,1)].toggle()
				await frames(35)
			"plant":
				scene.plant[[&"coolant",&"extractor"][rng.randi_range(0,1)]].toggle_machine()
			"aurora":
				scene.aurora.command(&"follow_me")
				await frames(9)
				scene.aurora.command(&"wait_here")
			"search":
				var box := entity("RD017-TOOLS") as PhysicalContainer
				var ui := scene.get_node("InteractionUI")
				shop.choose(1)
				var previous := box.global_transform
				if check(actor.equipment.pick_up(box).ok,"Take box for inspection"):
					var opened: String = ui.container_search.enter(box,ui.hud)
					if check(opened.is_empty(),"Search carried toolbox: " + opened):
						await frames(5)
						ui.container_search.leave()
					check(actor.equipment.release_to_world(previous,true).ok,"Return searched case")
			"furniture":
				var ws: LayoutWorkspace = scene.get_node("InteractionUI").layout_editor.workspace
				var moved := false
				for row in ws.records():
					if row.type not in ["workbench","table","chair","cart"]:
						continue
					var previous: Vector3 = row.position
					for offset in [Vector3(0.08,0,0),Vector3(-0.08,0,0),Vector3(0,0,0.08),Vector3(0,0,-0.08)]:
						row.position = previous + offset
						if ws.upsert(row).is_empty():
							moved = true
							break
					if moved:
						break
				check(moved,"Move workshop furniture through layout validation")
			"floor_anchor":
				var plate := stock("Medium flat plate",Vector3(-4.4,0.12,1.2 + generation*0.7))
				await frames(55)
				var bolt: InstalledFastener = scene.fastening.create_round(FasteningTool.GRADES[0])
				var issue: String = scene.fastening.install(bolt,plate.global_position+Vector3.UP*0.3,Vector3.DOWN,0.7)
				if check(issue.is_empty() and scene.fastening.structural_anchor(plate)!=null,"Bolt structural plate to Chamber floor: "+issue):
					checkpoint("retained floor anchor")
					check(scene.fastening.remove(bolt) and scene.fastening.structural_anchor(plate)==null,"Remove fixed anchor")
			"wrench":
				service().configure(1)
				var bolt := service().bolts[1]
				for i in 90:
					bolt.turn(1.0/60.0,0.0)
				check(bolt.effort>0.0 and bolt.condition==ServiceFastener.Condition.SEIZED,"Interrupted torque leaves partial seized fastener")
				checkpoint("interrupted generator service")
				service().configure(3)
				for i in 360:
					service().bolts[1].turn(1.0/60.0,1.0)
				service().update_geometry()
			"repair":
				for part in cr.maintenance.components.values():
					if part.condition != MaintenanceComponent.Condition.OPERATIONAL:
						part.repair()
				cr.maintenance.register_impact(&"bridge",-1,1.45)
			"damage":
				damage(&"bridge" if rng.randf()<0.5 else &"trolley", -1)
		await frames(3)
		if not checkpoint(action):
			return

func run() -> void:
	rng.seed = int(OS.get_environment("RD_SEQUENCE_SEED")) + generation
	await frames(5)
	var menu := get_tree().current_scene
	var fresh := generation == 0 and OS.get_environment("RD_INITIAL_WORLD").is_empty()
	if not fresh:
		starting_file = WorldPersistence.load_candidate()
		if not check(starting_file.ok, "Startup saved file validates"):
			finish({})
			return
	if generation == 2:
		await photograph(stage + "-continue")
	if not press(menu,"Engineering Test Hall" if fresh else "Continue saved world"):
		finish({})
		return
	for tick in 360:
		await frames(1)
		if get_tree().current_scene is Node3D and get_tree().current_scene.world_ready:
			break
	scene = get_tree().current_scene as Node3D
	if not check(scene != null and scene.world_ready,"Playable scene restored by menu"):
		finish({})
		return
	actor = scene.get_node("Otis")
	cr = scene.overhead_crane
	cr.maintenance.random.seed = rng.randi()
	shop = actor.equipment.workshop
	RenderingServer.render_loop_enabled = false
	if fresh:
		await full_trips()
		await setup_session()
	else:
		var captured := WorldPersistence.capture(scene)
		if not check(captured.ok, "Cold world recaptures"):
			finish({})
			return
		var old: Dictionary = starting_file.data
		var live: Dictionary = captured.data
		check(old.entities.records.size()==live.entities.records.size(),"No added/lost identities")
		for id in old.entities.records:
			if not check(live.entities.records.has(id),"Unique restored identity "+id):
				continue
			for key in ["owner","where","definition","kind","cell","direction","order"]:
				check(old.entities.records[id].get(key)==live.entities.records[id].get(key),"%s/%s restored"%[id,key])
		check(old.connections.crane.events.size()==live.connections.crane.events.size(),"All historical incidents restored")
		for i in old.connections.crane.events.size():
			var a: Dictionary = old.connections.crane.events[i]
			var b: Dictionary = live.connections.crane.events[i]
			check(String(a.axis)==String(b.axis) and int(a.side)==int(b.side) and is_equal_approx(a.speed,b.speed) and a.fault==b.fault and PackedStringArray(a.components)==PackedStringArray(b.components),"Incident identifiers, direction, speed and component sequence retained")
		for id in old.connections.crane.parts:
			var old_part: Dictionary = old.connections.crane.parts[id]
			var new_part: Dictionary = live.connections.crane.parts[id]
			check(int(old_part.condition)==int(new_part.condition) and old_part.fault==new_part.fault,"Maintenance component condition and fault restored for " + id)
		check(old.connections.crane.impacts==live.connections.crane.impacts,"Partial impact count restored")
		var load_id: String = old.connections.crane.strap.root
		var previous_load: Transform3D = InventoryItem.parse_pose(old.entities.records[load_id].pose)
		load_delta = cr.rigged_body().global_position.distance_to(previous_load.origin)
		check(load_delta<0.10,"Suspended root remains within 10 cm across cold load")
		var slot_records: Dictionary = old.environment.layout
		check(slot_records.records.size()==live.environment.layout.records.size(),"Workshop furniture count retained")
		for row in slot_records.records:
			var matching: Array = live.environment.layout.records.filter(func(candidate):return candidate.id==row.id)
			check(matching.size()==1 and JSON.stringify(matching[0].position)==JSON.stringify(row.position),"Unique furniture placement retained for " + String(row.id))
		check(live.entities.bindings==old.entities.bindings and shop.belt!=null,"Custom belt and hotkeys restored")
		check(live.connections.bolts.size()==old.connections.bolts.size() and cr.rigged_body()==entity("RD-SCRAP-1").assembly_root(),"Unique fabricated assembly and suspended root restored")
	if generation < 2:
		await varied()
		if not failures.is_empty():
			finish({"actions":actions})
			return
		damage(&"trolley", 1 if generation == 0 else -1)
		actor.global_position = TERMINAL_SPOT
		RenderingServer.render_loop_enabled = true
		await detail_photos()
		await terminal_save()
		var primary := FileAccess.get_sha256(WorldPersistence.PATH)
		var backup := FileAccess.get_sha256(WorldPersistence.PATH+".bak")
		# Active placement is an intentionally unsafe snapshot. Exercise the
		# same capture gate as the CRT, then check both published generations.
		shop.choose(1)
		shop.choose(8)
		if check(actor.equipment.begin_placement(),"Start placing carried wrench"):
			var denied := WorldPersistence.save(scene)
			check(not denied.ok,"Capture rejects a real unfinished placement")
			actor.equipment.cancel_placement()
		# Force the same unsafe interval while the checkpoint page owns input
		# so its actual failure and preservation feedback can be inspected.
		await frames(30)
		actor.camera.look_at(scene.get_node("Terminal").global_position)
		await frames(4)
		var terminal: TerminalInteraction = scene.terminal_session
		if check(terminal.enter(),"Reopen terminal to check rejection feedback"):
			await frames(30)
			var screen := terminal.screen_ui
			press(screen,"Checkpoint")
			await frames(2)
			check(actor.equipment.begin_placement(),"Inject unsupported transfer during CRT submission")
			press(screen,"SAVE FACILITY STATE")
			await frames(12)
			output_error = screen.detail.text
			check(output_error.begins_with("SAVE DENIED") and output_error.contains("PREVIOUS CHECKPOINT PRESERVED"),"CRT explicitly denies transient save and confirms preserved checkpoint")
			await photograph(stage+"-rejection")
			actor.equipment.cancel_placement()
			terminal.leave()
		check(primary == FileAccess.get_sha256(WorldPersistence.PATH) and backup == FileAccess.get_sha256(WorldPersistence.PATH+".bak"),"Rejected capture preserved primary and backup bytes")
	if generation == 2 and DisplayServer.get_name() != "headless":
		RenderingServer.render_loop_enabled = true
		var relay := cr.maintenance.access_panel.get_node("trolley_drive_a") as MaintenanceAccessPoint
		var ui := scene.get_node("InteractionUI")
		actor.global_position = scene.get_node("EngineeringTestHall").to_global(Vector3(1.95,0.03,1.45))
		actor.camera.look_at(relay.global_position)
		await frames(4)
		ui.open_menu(relay)
		check(ui.information.text.contains("Broken"),"Restored physical service relay reports the negative trolley fault")
		await photograph(stage+"-relay")
		ui.close_menu()
	var snapshot := {"load_delta_m":load_delta,"actions":actions,"generation":generation,"history":cr.maintenance.events,"failure":output_error,
		"ids":WorldPersistence.load_candidate().data.entities.records.size(),"restored":not fresh,"seed":rng.seed}
	finish(snapshot)
