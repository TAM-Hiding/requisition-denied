extends "res://tests/fixtures/rd030b71/tools.gd"
## Unit fixture for genuine service timing. A horizontal arrangement of AUX/01's
## access mount is the bench. Nothing is repositioned after taking the tool.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = int(OS.get_environment("TRIAL"))
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 24: await physics_frame
	await spanner()
	world.queue_free()
	await process_frame
	print("B.7.1 wrench · %d checks, %d failures" % [checks, failures])
	quit(int(failures>0))

func spanner() -> void:
	var kit := OemPlatform.assemble(world.scrap_supply,0)
	check(kit.ok,kit.error)
	if not kit.ok: return
	var pilot: OemPilot = world.optics.pilot
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	check(pilot.start(machine.cluster).is_empty(),"Pilot MA-2 bench")
	for i in 96: await physics_frame
	var palm: Marker3D = pilot.arm.get_meta(&"oem_rig").datum
	var forward := palm.global_basis.y.slide(Vector3.UP).normalized()
	var pose := Basis.looking_at(forward)
	var tool: InteractableObject = world.get_node("Wrench")
	var assembly: MechanicalAssembly = world.generator.get_node("Assembly")
	var mount := assembly.mount(&"access_panel")
	var cover := mount.occupant
	var panel := cover.service_panel
	panel.configure(1)
	var bolt := panel.bolts[1]
	var origin := palm.global_position+forward*.196
	var basis := Basis(pose.z,pose.x,pose.y)
	var point := origin+forward*.116-Vector3.UP*.041
	var target := Transform3D(basis,point-basis*Vector3(.32,-.32,.04))
	mount.global_transform = target * cover.transform.affine_inverse()
	world.fastening.sync_body_transform(cover)
	var rest := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.125,.018,.17)
	collider.shape = box
	rest.add_child(collider)
	world.add_child(rest)
	rest.global_transform = Transform3D(pose,origin-Vector3.UP*.05-forward*.078)
	world.fastening.sync_body_transform(rest)
	tool.global_transform = Transform3D(pose,origin)
	tool.linear_velocity = Vector3.ZERO
	tool.angular_velocity = Vector3.ZERO
	world.fastening.sync_body_transform(tool)
	for i in 24: await physics_frame
	await grip()
	for i in 8: await physics_frame
	check(pilot.held==tool,"Physical wrench grip "+pilot.readout())
	if pilot.held!=tool: return
	click(MOUSE_BUTTON_LEFT,true)
	for i in 60: await physics_frame
	print("engage ",pilot.readout()," t ",bolt.elapsed)
	check(bolt.elapsed>.9 and bolt.effort==0.,"Seating requires 1.1 seconds")
	for i in 400:
		if bolt.condition!=ServiceFastener.Condition.SEIZED: break
		var event := InputEventMouseMotion.new()
		event.relative = Vector2(-bolt.balance/.005,0.)
		world.optics.route(event)
		await physics_frame
	click(MOUSE_BUTTON_LEFT,false)
	print("finish ",pilot.readout()," elapsed ",bolt.elapsed)
	check(bolt.condition==ServiceFastener.Condition.LOOSE and bolt.elapsed>7.29,"Stock seized bolt loosened with normal effort")
	click(MOUSE_BUTTON_LEFT,true)
	await physics_frame
	check(bolt.condition==ServiceFastener.Condition.REMOVED,"Remove loosened bolt")
	click(MOUSE_BUTTON_LEFT,false)
	press(KEY_ESCAPE)
