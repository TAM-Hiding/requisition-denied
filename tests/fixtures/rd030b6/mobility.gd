extends "res://tests/fixtures/rd030a/platform.gd"

var world: Node
var table_save: Dictionary
var table_id := ""
var plate_id := ""
func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	check(world.optics.route(event),"Route key %s" % code)
	event.pressed = false
	world.optics.route(event)

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 30: await physics_frame
	var rig: WayfarerRig = world.get_node("Otis").view_camera.rig
	check(absf(rig.limbs[0].thigh.get_parent().position.x) >= .12 and absf(rig.limbs[1].thigh.get_parent().position.x) >= .12,"Hip axis moved outboard")
	check(absf(rig.limbs[0].thigh.rotation.z)<.025 and absf(rig.limbs[1].thigh.rotation.z)<.025,"Relaxed legs hang nearly vertical")
	await camera_trial()
	await table_trial()
	await arm_trial()
	world.queue_free()
	await process_frame
	await restore_trial()
	print("B.6 mobility: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func camera_trial() -> void:
	var kit := OemPlatform.assemble(world.scrap_supply,14)
	check(kit.ok,kit.error)
	if not kit.ok: return
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	var view: OemOptics = world.optics
	check(view.pilot.start(machine.cluster).is_empty(),"Pilot")
	key(KEY_C)
	await physics_frame
	check(view.external and view.pilot.control == machine.cluster,"Chase view preserves ownership")
	check(view.camera.global_position.distance_to(machine.cluster.global_position) > .8,"External standoff")
	check(view.camera.is_position_in_frustum(machine.cluster.global_position),"Frame follows machine")
	var start := view.camera.global_position
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(220,0)
	view.route(event)
	for i in 30: await physics_frame
	check(start.distance_to(view.camera.global_position)>.1 and absf(view.pilot.yaw)<.01,"Orbit does not steer chassis")
	key(KEY_C)
	check(not view.external and view.camera.global_position.distance_to(view.selected.get_node(OemOptics.AXIS).global_position)<.001,"Return to optic")
	key(KEY_C)
	key(KEY_ESCAPE)
	check(not view.external and not view.active() and view.actor.controls_enabled,"Exit restores Otis")
	for part in kit.parts: part.queue_free()
	for i in 3: await physics_frame

func table_trial() -> void:
	var workspace: LayoutWorkspace = world.get_node("InteractionUI").layout_editor.workspace
	var table: LayoutPlaceholder
	for item in workspace.items.values():
		if item.get_meta("layout_record").type in LayoutPlaceholder.FASTENABLE_TABLES:
			table = item
			break
	check(is_instance_valid(table),"Authored fabrication table")
	if not table: return
	var surface := table.get_node("PlaceholderCollision") as StaticBody3D
	var top: CollisionShape3D = surface.get_child(0)
	var point := top.to_global(Vector3.UP*top.shape.size.y*.5)
	var supply: ScrapSupply = world.scrap_supply
	var row: Dictionary = supply.catalog[supply.catalog.find_custom(func(r): return r.recipe=="flat_plate_500mm")]
	var plate := supply.create_article(row,supply.next_id,Transform3D(table.global_basis,point+Vector3.UP*.009))
	world.fastening.sync_body_transform(plate)
	var graph: FasteningSystem = world.fastening
	var bolt := graph.create_round(FasteningTool.GRADES[1])
	var issue := graph.install(bolt,point+Vector3.UP*.024,Vector3.DOWN,.12)
	check(issue.is_empty() and bolt.b==surface,"Real plate to table fastener "+issue)
	if not issue.is_empty(): return
	check(graph.structural_anchor(plate)==surface,"Table anchors workpiece")
	check(workspace.has_attachments(table.get_meta("layout_record").id),"Layout refuses moving attached table")
	var snapshot := WorldPersistence.capture(world)
	var error := WorldPersistence.validate(snapshot.data) if snapshot.ok else String(snapshot.error)
	check(error.is_empty(),"Persist table anchor "+error)
	if error.is_empty():
		table_save = snapshot.data
		table_id = WorldEntities.id_for(surface)
		plate_id = WorldEntities.id_for(plate)
	check(graph.remove(bolt),"Remove table fixture")
	plate.queue_free()
	await physics_frame

func arm_trial() -> void:
	var kit := OemPlatform.assemble(world.scrap_supply,0)
	check(kit.ok,kit.error)
	if not kit.ok: return
	var view: OemOptics = world.optics
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	check(view.pilot.start(machine.cluster).is_empty(),"Arm pilot")
	preload("res://tests/fixtures/rd030b71/engineering.gd").enter(view)
	for i in 36: await physics_frame
	var pilot := view.pilot
	var rig: Dictionary = pilot.arm.get_meta(&"oem_rig")
	var palm: Marker3D = rig.datum
	var surface := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.11,.012,.11)
	shape.shape = box
	surface.add_child(shape)
	world.add_child(surface)
	surface.global_transform = palm.global_transform.translated_local(Vector3.UP*.018)
	world.fastening.sync_body_transform(surface)
	key(KEY_G)
	await physics_frame
	check(pilot.held == surface,"Real jaw can grip fixed surface")
	key(KEY_G)
	check(not pilot.held,"Release surface")
	surface.queue_free()
	await physics_frame
	key(KEY_F)
	check(pilot.aim_assist,"Toggle aim assistance")
	# Aim at a real stationary surface offset from the current wrist. The
	# camera is held at a known test ray, not used to teleport the arm.
	var pose := pilot.arm.global_transform
	var axis := Vector3.FORWARD*float(rig.hand)
	for i in rig.angles.size():
		pose *= OemLimbs.anchor(pilot.arm.stage,true,i)
		pose.basis *= Basis(axis,deg_to_rad(rig.angles[i]+(8.0 if i == 0 else 0.0)))
	var desired := pose*Transform3D(Basis.IDENTITY,palm.position)
	var at := desired.origin+desired.basis.y*.025
	var target := StaticBody3D.new()
	var target_shape := CollisionShape3D.new()
	var target_box := BoxShape3D.new()
	target_box.size = Vector3(.045,.018,.045)
	target_shape.shape = target_box
	target.add_child(target_shape)
	world.add_child(target)
	target.global_transform = Transform3D(desired.basis,at)
	world.fastening.sync_body_transform(target)
	view.set_physics_process(false)
	view.camera.global_transform = Transform3D(Basis.looking_at(-desired.basis.y,Vector3.UP if absf(desired.basis.y.y)<.9 else Vector3.BACK),at+desired.basis.y*.6)
	key(KEY_G)
	for i in 151:
		await physics_frame
		if pilot.held: break
	print("Aim reach result: ",pilot.status," · target distance ",target.global_position.distance_to(palm.global_position)," · aim point ",pilot._aim_point," · palm offset ",palm.to_local(target.to_global(pilot._aim_point)))
	check(not rig.targets.is_empty() and pilot.status != "No aim target","Aim ray issues physical setpoints")
	check(pilot.held == target,"Assist reaches a real surface")
	key(KEY_ESCAPE)
	check(not pilot.held and not pilot.aim_assist,"Exit clears grip and aim")
	target.queue_free()
	view.set_physics_process(true)

func restore_trial() -> void:
	if table_save.is_empty(): return
	var fresh := preload("res://scenes/facility.tscn").instantiate()
	fresh.pending_world = table_save
	root.add_child(fresh)
	current_scene = fresh
	var issue: String = await fresh.world_restored
	check(issue.is_empty(),"Restore table snapshot "+issue)
	if issue.is_empty():
		var plate := WorldEntities.resolve(fresh,plate_id) as PhysicsBody3D
		var table := WorldEntities.resolve(fresh,table_id) as PhysicsBody3D
		check(is_instance_valid(plate) and is_instance_valid(table) and fresh.fastening.structural_anchor(plate)==table,"Restore exact anchored table and stock")
	fresh.queue_free()
	await process_frame
