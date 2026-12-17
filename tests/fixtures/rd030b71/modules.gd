extends "res://tests/fixtures/rd030a/platform.gd"
const Facility := preload("res://scenes/facility.tscn")
var world: Node
var supply: ScrapSupply
var graph: FasteningSystem
var parts := {}
var saved := {}
var detached := {}
var ids := {}

func run() -> void:
	world = Facility.instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	supply = world.scrap_supply
	graph = world.fastening
	for i in 12: await physics_frame
	await articles()
	if failures==0: exercise()
	world.queue_free()
	await process_frame
	if not saved.is_empty(): await restore()
	if not detached.is_empty(): await restore_detached()
	print("B.7.1 modules · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func articles() -> void:
	var panel: ScrapPanel = world.robotics_session.scrap_panel
	var deliveries := []
	supply.delivered.connect(func(item): deliveries.append(item))
	panel._tabs[4].pressed.emit()
	check(panel.stock.item_count==5,"All equipment listed")
	for i in 5:
		panel.select_stock(i)
		panel.dispense_button.pressed.emit()
		check(deliveries.size()==i+1,"Terminal delivery %s" % panel.feedback.text)
		if deliveries.size()!=i+1: return
		var key: String = supply.equipment_catalog[i].recipe
		parts[key] = deliveries.back()
		ids[key] = WorldEntities.id_for(deliveries.back())
		panel.dispense_button.pressed.emit()
		check(deliveries.size()==i+1,"Same-frame lock")
		await physics_frame

func place(piece: InteractableObject,pose: Transform3D) -> void:
	piece.global_transform = pose
	piece.linear_velocity = Vector3.ZERO
	piece.angular_velocity = Vector3.ZERO
	graph.sync_body_transform(piece)

func join(piece: InteractableObject,at: Vector3) -> InstalledFastener:
	var bolt := graph.create_round(FasteningTool.GRADES[1])
	var issue := graph.install(bolt,piece.to_global(at),Vector3.DOWN,.115)
	check(issue.is_empty(),"Bolt through real faces "+issue)
	return bolt

func exercise() -> void:
	var rack: PhysicalContainer = parts.equip_rack
	var rail: WorkshopWearable = parts.equip_rail
	var dock: PhysicalContainer = parts.equip_dock
	var bin: PhysicalContainer = parts.equip_bin
	var tool: FasteningTool = parts.equip_tool
	var base := Transform3D(Basis.IDENTITY,rail.global_position+Vector3.UP*2)
	place(rail,base)
	place(dock,base.translated_local(Vector3(0,.019,-.14)))
	place(rack,base.translated_local(Vector3(0,.034,.205)))
	place(bin,base.translated_local(Vector3(.6,0,0)))
	var bolt := join(dock,Vector3(0,.016,.06))
	var rack_bolt := join(rack,Vector3(0,.03,0))
	if failures: return
	var carrier := rail.assembly_root() as RigidBody3D
	var gross := carrier.mass
	var com := carrier.center_of_mass
	check(is_equal_approx(gross,9.45),"Unloaded carrier mass "+str(gross))
	check(tool.rounds.size()==20 and rack.rounds.size()==60,"Real finite magazines")
	var ticket: InstalledFastener = rack.rounds[0]
	tool.recovered.append(tool.rounds.pop_back())
	check(rack.withdraw(tool)==1 and tool.rounds.back()==ticket and rack.rounds.size()==59,"Conserved transfer")
	check(rack.withdraw(tool)==0,"Full magazine")
	var shim := WorldEntities.resolve(world,"RD016B-SHIM") as InteractableObject
	var origin := shim.storage_owner
	origin.commit_remove(shim)
	origin.changed.emit()
	var equipment: EquipmentController = world.get_node("Otis").equipment
	equipment.restore_world(shim,base,true,world)
	check(not dock.storage.admission(shim).is_empty(),"Reject incorrect item")
	check(bin.storage.insert(shim).is_empty(),"Pack existing shim")
	check(is_equal_approx(bin.mass,1.9+shim.mass),"Bin gross")
	var old_order := bin.storage.records()
	bin.storage.commit_remove(shim)
	equipment.restore_world(shim,base,true,world)
	bin.storage.rollback_remove(shim,old_order)
	check(bin.storage.records()[0]==old_order[0] and bin.storage.contains(shim),"Rejected draw restores exact record")
	var plate := supply.create_article(supply.catalog.filter(func(entry): return entry.recipe=="flat_plate_500mm")[0],
		supply.next_id,bin.global_transform.translated_local(Vector3.DOWN*.059))
	graph.sync_body_transform(plate)
	ids.plate = WorldEntities.id_for(plate)
	var edge := bin.to_global(Vector3(.09,-.05,0))
	var seam := graph.weld(bin,plate,edge,edge+Vector3.BACK*.01,Vector3(1,1,0).normalized())
	check(seam.is_empty(),"Weld bin to steel "+seam)
	check(is_equal_approx(bin.assembly_root().mass,plate.definition.mass_kg+1.9+shim.mass),"Welded cargo counted once")
	var camera := equipment.actor.camera
	var previous := camera.global_transform
	camera.global_position = bin.global_position+Vector3.UP*.6
	var search: ContainerSearch = world.get_node("InteractionUI").container_search
	check(search.reachable(bin,true),"Otis can search mounted bin from above")
	var lid := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.185,.020,.245)
	shape.shape = box
	lid.add_child(shape)
	world.add_child(lid)
	lid.global_transform = bin.global_transform.translated_local(Vector3.UP*.061)
	graph.sync_body_transform(lid)
	camera.global_position = bin.global_position+Vector3(.6,.07,0)
	check(not search.reachable(bin,true),"A plate over the bin blocks side access")
	world.remove_child(lid)
	lid.free()
	camera.global_position = bin.global_position+Vector3.DOWN*.6
	check(not search.reachable(bin,true),"Otis cannot reach through bin floor")
	camera.global_transform = previous
	check(not bin.storage.admission(tool).is_empty(),"Reject oversize tool")
	var issue := dock.storage.insert(tool)
	check(issue.is_empty(),"Stow gun "+issue)
	check(is_equal_approx(carrier.mass,gross+3.) and carrier.center_of_mass.z<com.z,"Mass and COM follow secured gun")
	check(is_equal_approx(graph.uncombined_mass(dock),5.25),"Dock tare plus gun")
	var lift := LiftMassProperties.new()
	var loaded := lift.resolve(dock)
	check(is_equal_approx(loaded.mass_kg,carrier.mass) and loaded.local_center.distance_to(carrier.center_of_mass)<.00001,"Crane agrees with loaded compound body")
	check(graph.remove(bolt),"Detach dock")
	check(tool.storage_owner==dock.storage and dock.storage.contains(tool) and is_equal_approx(dock.mass,5.25),"Detached contents")
	check(is_equal_approx(rail.assembly_root().mass,gross-2.25),"Split mass")
	check(is_equal_approx(dock.center_of_mass.y,.121*3./5.25),"Free dock carries tool moment")
	place(dock,base.translated_local(Vector3(0,.019,-.14)))
	join(dock,Vector3(0,.016,.06))
	var pouch := WorldEntities.resolve(world,"RD016B-SEARCH-POUCH") as WorkshopWearable
	check(equipment.pick_up(pouch).ok,"Pick up loose pouch")
	check(rail.operate(equipment,false).contains("No clear"),"Reject blocked rail cells")
	check(graph.remove(rack_bolt),"Release rack for clip access")
	place(rack,base.translated_local(Vector3(-.6,0,0)))
	var result: String = rail.operate(equipment,false)
	check(rail.mounts.has(pouch) and not equipment.held_item(),"Rail mount "+result)
	check(is_equal_approx(rail.assembly_root().mass,gross+3.-2.4+pouch.mass),"Attached pouch weight")
	ids.ticket = ticket.id
	ids.shim = WorldEntities.id_for(shim)
	var snapshot := WorldPersistence.capture(world)
	issue = WorldPersistence.validate(snapshot.data) if snapshot.ok else String(snapshot.error)
	check(issue.is_empty(),"Module snapshot "+issue)
	if issue.is_empty():
		saved = JSON.parse_string(JSON.stringify(snapshot.data,"",true,true))
		var invalid := saved.duplicate(true)
		invalid.entities.records[ids.equip_rack].ammo.reserve[0].id = ticket.id
		check(not WorldPersistence.validate(invalid).is_empty(),"Duplicate round denied")
		var group := graph.between(dock,rail)
		check(group and graph.remove(group.bolts[0]),"Release loaded dock before save")
		place(dock,base.translated_local(Vector3(0,0,-.8)))
		snapshot = WorldPersistence.capture(world)
		check(snapshot.ok,"Detached snapshot "+str(snapshot.get("error","")))
		if snapshot.ok: detached = snapshot.data

func restore() -> void:
	world = Facility.instantiate()
	world.pending_world = saved
	root.add_child(world)
	current_scene = world
	var issue: String = await world.world_restored
	check(issue.is_empty(),"Module restore "+issue)
	if issue.is_empty():
		var rail := WorldEntities.resolve(world,ids.equip_rail) as WorkshopWearable
		var dock := WorldEntities.resolve(world,ids.equip_dock) as PhysicalContainer
		var bin := WorldEntities.resolve(world,ids.equip_bin) as PhysicalContainer
		var rack := WorldEntities.resolve(world,ids.equip_rack) as PhysicalContainer
		var tool := WorldEntities.resolve(world,ids.equip_tool) as FasteningTool
		var pouch := WorldEntities.resolve(world,"RD016B-SEARCH-POUCH") as WorkshopWearable
		check(rail.mounts.has(pouch) and rail.assembly_root()==dock.assembly_root(),"Rail ownership and graph")
		check(bin.assembly_root()==WorldEntities.resolve(world,ids.plate),"Welded bin restore")
		check(dock.storage.contains(tool) and tool.rounds.back().id==ids.ticket and tool.recovered.size()==1,"Gun identity and ammunition")
		check(bin.storage.contains(WorldEntities.resolve(world,ids.shim)) and rack.rounds.size()==59,"Secured contents")
		var equipment: EquipmentController = world.get_node("Otis").equipment
		rail.operate(equipment,true)
		check(equipment.held_item()==pouch and rail.mounts.is_empty(),"Remove existing pouch")
		check(is_equal_approx(rail.assembly_root().mass,10.05),"Restored carrier mass")
	world.queue_free()
	await process_frame

func restore_detached() -> void:
	world = Facility.instantiate()
	world.pending_world = detached
	root.add_child(world)
	current_scene = world
	var issue: String = await world.world_restored
	check(issue.is_empty(),"Detached module restore "+issue)
	if issue.is_empty():
		var rail := WorldEntities.resolve(world,ids.equip_rail) as WorkshopWearable
		var dock := WorldEntities.resolve(world,ids.equip_dock) as PhysicalContainer
		var tool := WorldEntities.resolve(world,ids.equip_tool) as FasteningTool
		var rack := WorldEntities.resolve(world,ids.equip_rack) as PhysicalContainer
		check(not dock.fastened and not rail.fastened and not rack.fastened,"No fabricated connections appeared")
		check(tool.storage_owner==dock.storage and dock.storage.contains(tool) and tool.rounds.back().id==ids.ticket,"Detached gun and rounds retained")
		world.scrap_supply.clear_loose()
		check(not dock.is_queued_for_deletion() and not rail.is_queued_for_deletion() and not rack.is_queued_for_deletion(),"Loaded modules survive loose scrap cleanup")
		var snapshot := WorldPersistence.capture(world)
		check(snapshot.ok,"Capture after Continue "+str(snapshot.get("error","")))
	world.queue_free()
	await process_frame
