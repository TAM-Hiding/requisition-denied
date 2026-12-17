extends "res://tests/fixtures/rd030b6/mobility.gd"

const Service := preload("res://scripts/robotics/manipulator_tool.gd")
var saved := {}
var serial := 0
var plate_names := PackedStringArray()

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 30: await physics_frame
	await tool_trial()
	world.queue_free()
	await process_frame
	if not saved.is_empty(): await verify_tool()
	print("B.7 service tool: %d checks, %d failures" % [checks, failures])
	quit(int(failures>0))

func tool_trial() -> void:
	var kit := preload("res://scripts/scrap/handling_jig.gd").new().order(world.scrap_supply,11)
	check(kit.ok,kit.error)
	if not kit.ok: return
	var tool: FasteningTool = world.bolt_tool
	check(tool.state == InteractableObject.State.WORLD and tool.global_position.distance_to(kit.parts[0].global_position)>2.,"Jig leaves original tool in chamber")
	for i in 180: await physics_frame
	var view: OemOptics = world.optics
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	check(view.pilot.start(machine.cluster).is_empty(),"Arm pilot")
	preload("res://tests/fixtures/rd030b71/engineering.gd").enter(view)
	for i in 96: await physics_frame
	var pilot := view.pilot
	var rig: Dictionary = pilot.arm.get_meta(&"oem_rig")
	var palm: Marker3D = rig.datum
	print("palm ",palm.global_transform, " base ",kit.parts[0].global_transform," angles ",rig.angles)
	var graph: FasteningSystem = world.fastening
	# Stage the existing tool between the loose guide tubes. The front
	# edge of the bounding box sits one millimeter short of the stop.
	var stop: InteractableObject = kit.parts[-3]
	var forward := -stop.global_basis.z.slide(Vector3.UP).normalized()
	var origin := stop.global_position - forward*.220
	origin.y = .111
	tool.global_transform = Transform3D(Basis.looking_at(forward),origin)
	tool.linear_velocity = Vector3.ZERO
	tool.angular_velocity = Vector3.ZERO
	tool.lock_rotation = false
	graph.sync_body_transform(tool)
	var plates: Array = kit.parts.slice(-2)
	for i in 20: await physics_frame
	print("Jaw tool ",palm.to_local(tool.global_position)," distance ",tool.to_local(palm.global_position)," plates ",plates[0].global_position)
	key(KEY_G)
	for i in 8: await physics_frame
	check(pilot.held==tool and not tool.freeze and not tool.lock_rotation,"Real tool held "+pilot.status)
	if pilot.held!=tool: return
	var grip = pilot.grips[pilot.arm]
	var jaw := graph.physics_root(rig.joints.back()) as RigidBody3D
	var active: Dictionary = world.machines.describe(pilot.arm)
	check(not Service.can_grip(tool,FasteningTool.MUZZLE),"Barrel contact cannot operate trigger")
	var unpowered := active.duplicate()
	unpowered.oem_powered = false
	check(Service.use(tool,palm,jaw,grip._anchor,grip._offset,unpowered).contains("powered"),"No power")
	check(Service.use(tool,palm,jaw,grip._anchor,grip._offset+Vector3.UP*.05,active).contains("slipping"),"Slip away from trigger")
	var rounds := tool.rounds.duplicate()
	tool.rounds.clear()
	key(KEY_E)
	for i in 3: await physics_frame
	check(pilot.status=="MAGAZINE EMPTY","Empty tool rejected "+pilot.status)
	tool.rounds.assign(rounds)
	var shield := StaticBody3D.new()
	var blocker := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.24,.24,.01)
	blocker.shape = box
	shield.add_child(blocker)
	world.add_child(shield)
	shield.global_transform = tool.global_transform.translated_local(Vector3.FORWARD*.3)
	graph.sync_body_transform(shield)
	key(KEY_E)
	for i in 3: await physics_frame
	check(tool.rounds.size()==rounds.size() and graph.between(plates[0],plates[1])==null,"Shield blocks muzzle")
	shield.queue_free()
	for i in 2: await physics_frame
	key(KEY_E)
	for i in 5: await physics_frame
	var joint := graph.between(plates[0],plates[1])
	serial = rounds.back().id
	print(pilot.status," · remaining ",tool.rounds.size()," · heel ",grip._anchor)
	check(joint!=null and rounds.back() in joint.bolts and tool.rounds.size()==rounds.size()-1,"Actual chambered fastener "+pilot.status)
	check(pilot.held == tool,"Installation retains tool")
	key(KEY_G)
	check(not pilot.held and tool.state==InteractableObject.State.WORLD and not tool.freeze and tool.equipment_owner==null and tool.collision_layer==1,"World release")
	key(KEY_G)
	for i in 4: await physics_frame
	check(pilot.held == tool,"Regrip world tool")
	var active_save := WorldPersistence.capture(world)
	var active_issue := WorldPersistence.validate(active_save.data) if active_save.ok else String(active_save.error)
	check(active_issue.is_empty() and pilot.held==tool,"Capture preserves live grip "+active_issue)
	if active_issue.is_empty(): saved = active_save.data
	key(KEY_ESCAPE)
	check(not pilot.held and not tool.freeze and tool.state==InteractableObject.State.WORLD,"Exit releases held tool")
	for i in 30: await physics_frame
	for plate in plates: plate_names.append(WorldEntities.id_for(plate))
	var snapshot := WorldPersistence.capture(world)
	var issue := WorldPersistence.validate(snapshot.data) if snapshot.ok else String(snapshot.error)
	check(issue.is_empty(),"Save jig and ammunition "+issue)


func verify_tool() -> void:
	var fresh := preload("res://scenes/facility.tscn").instantiate()
	fresh.pending_world = saved
	root.add_child(fresh)
	current_scene = fresh
	var issue: String = await fresh.world_restored
	check(issue.is_empty(),"Restore service jig "+issue)
	if issue.is_empty():
		var first := WorldEntities.resolve(fresh,plate_names[0]) as PhysicsBody3D
		var second := WorldEntities.resolve(fresh,plate_names[1]) as PhysicsBody3D
		var joint: FastenerConnection = fresh.fastening.between(first,second)
		check(joint!=null and joint.bolts.size()==1 and joint.bolts[0].id==serial,"Physical plate connection restored")
		check(fresh.bolt_tool.rounds.size()==FasteningTool.CAPACITY-1 and not fresh.bolt_tool.freeze,"Magazine and loose tool restored")
		check(not fresh.optics.active() and not fresh.optics.pilot.held,"No transient grasp restored")
	fresh.queue_free()
	await process_frame
