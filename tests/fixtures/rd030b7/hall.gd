extends "res://tests/fixtures/rd030b6/mobility.gd"
## Order through the terminal and restore into a different facility.
const Facility := preload("res://scenes/facility.tscn")

func run() -> void:
	for id in [9,10,11]:
		world = Facility.instantiate()
		root.add_child(world)
		current_scene = world
		while not world.world_ready: await physics_frame
		for i in 12: await physics_frame
		await order(id)
		world.queue_free()
		await process_frame
	world = Facility.instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await table_trial()
	world.queue_free()
	await process_frame
	if not table_save.is_empty():
		await reinstall()
	print("B.7 Hall restore · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func order(id: int) -> void:
	var panel: ScrapPanel = world.robotics_session.scrap_panel
	var parts := []
	world.scrap_supply.delivered.connect(func(part): parts.append(part))
	panel._tabs[3].pressed.emit()
	panel.select_stock(id)
	panel.dispense_button.pressed.emit()
	var count := parts.size()
	print("Hall ",id," ",panel.feedback.text," parts ",count)
	check(count>=6,"Dispense stock")
	if count<6: return
	panel.dispense_button.pressed.emit()
	check(parts.size()==count,"Reject duplicate in same tick")
	var ids := parts.map(func(part): return WorldEntities.id_for(part))
	var pilot: OemPilot = world.optics.pilot
	var machine: Dictionary = world.machines.describe(parts[0])
	check(pilot.start(machine.cluster).is_empty(),"Power and pilot")
	preload("res://tests/fixtures/rd030b71/engineering.gd").enter(world.optics)
	for i in 60: await physics_frame
	key(KEY_C)
	key(KEY_Y)
	if id==10:
		key(KEY_G)
		await physics_frame
		key(KEY_TAB)
		key(KEY_G)
		await physics_frame
		check(pilot.grips.values().filter(func(g): return g.held!=null).size()==2,"Snapshot double hold")
	else:
		key(KEY_F)
		await physics_frame
		check(pilot.aim_assist,"Active reach")
	var snapshot := WorldPersistence.capture(world)
	var issue := WorldPersistence.validate(snapshot.data) if snapshot.ok else String(snapshot.error)
	check(issue.is_empty(),"Validate active snapshot "+issue)
	if not issue.is_empty(): return
	check(world.optics.external and pilot.control==machine.cluster,"Capture preserves session")
	var links: int = world.fastening.connections.size()
	world.queue_free()
	await process_frame
	world = Facility.instantiate()
	world.pending_world = snapshot.data
	root.add_child(world)
	current_scene = world
	issue = await world.world_restored
	check(issue.is_empty(),"Restore jig "+issue)
	if not issue.is_empty(): return
	var view: OemOptics = world.optics
	check(not view.active() and not view.external and not view.camera_relative and not view.pilot.control and view.pilot.grips.is_empty() and not view.pilot.aim_assist and view.pilot.move==Vector2.ZERO,"No stale remote session")
	check(world.fastening.connections.size()==links,"All connections")
	var restored := ids.map(func(uid): return WorldEntities.resolve(world,uid))
	check(not restored.has(null),"Restore every article")
	if restored.has(null): return
	check(world.machines.describe(restored[0]).oem_powered,"Restored powered rig")
	if id==9:
		for i in 2:
			var foot: InteractableObject = restored[1+i].get_meta(&"oem_rig").joints.back()
			check(restored[8+i].assembly_root()==foot.assembly_root(),"Plate on correct foot")
	if id==10:
		check(restored[8].assembly_root()==restored[-1].assembly_root() and restored[8].assembly_root()!=restored[0].assembly_root(),"Freestanding welded frame")

func reinstall() -> void:
	world = Facility.instantiate()
	world.pending_world = table_save
	root.add_child(world)
	current_scene = world
	var issue: String = await world.world_restored
	check(issue.is_empty(),"Table restore "+issue)
	if issue.is_empty():
		var graph: FasteningSystem = world.fastening
		var table := WorldEntities.resolve(world,table_id) as PhysicsBody3D
		var plate := WorldEntities.resolve(world,plate_id) as PhysicsBody3D
		var origin := plate.global_position + Vector3.UP*.015
		for group in graph.connections.duplicate():
			for bolt in group.bolts.duplicate():
				if bolt.a==plate and bolt.b==table:
					check(graph.remove(bolt),"Remove restored fastener")
		check(not graph.structural_anchor(plate),"Free stock")
		var replacement := graph.create_round(FasteningTool.GRADES[1])
		issue = graph.install(replacement,origin,Vector3.DOWN,.12)
		check(issue.is_empty() and graph.structural_anchor(plate)==table,"Reinstall "+issue)
	world.queue_free()
	await process_frame
