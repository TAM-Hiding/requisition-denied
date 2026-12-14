extends "res://tests/fixtures/rd029/seam.gd"
## Bolt real optical assemblies to the rear deck. Test projection, the
## live machine boundary and input routing without a display server.
func press(key: Key, ctrl := true, shift := false) -> InputEventKey:
	var event := InputEventKey.new()
	event.pressed = true
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	event.physical_keycode = key
	return event

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready:
		await physics_frame
	var optics: OemOptics = world.optics
	var cart := VehicleReference.build(world.scrap_supply)
	if not cart.ok:
		push_error(cart.error)
		quit(1)
		return
	var deck: InteractableObject = cart.plates[2]
	var supply: ScrapSupply = world.scrap_supply
	var system: FasteningSystem = world.fastening
	var parts: Array[VehicleModule] = []
	var bolts: Array[InstalledFastener] = []
	for entry in OemOptics.entries():
		var mounted: bool = entry.recipe in ["oem_stub","oem_head_2"]
		var x := -.15 if parts.is_empty() else .15
		var at := deck.global_transform*Transform3D(Basis.IDENTITY,Vector3(x,.009,.045))
		if not mounted:
			at = Transform3D(Basis(Vector3.RIGHT,.54),Vector3(parts.size(),30,0))
		var part := supply.create_article(entry,supply.next_id,at) as VehicleModule
		parts.append(part)
		system.sync_body_transform(part)
		check(not optics.start(part).is_empty(),"Detached sensor must refuse control")
		OemOptics.cone(part,true)
		var mesh := part.get_node(OemOptics.FAN) as MeshInstance3D
		var pupil := part.get_node(OemOptics.AXIS) as Node3D
		var h := tan(deg_to_rad(float(OemOptics.FIELD[entry.recipe]))*.5)*.45
		check(mesh.visible and is_equal_approx(mesh.mesh.get_aabb().size.y,h*2),"Projection height at 45 cm")
		OemOptics.cone(part,false)
		OemCatalog.pose(part,2)
		var pan := float(OemOptics.PAN[part.stage-1]) if part.module_kind == &"head" else 0.0
		check(pupil.global_basis.is_equal_approx(part.global_basis*Basis(Vector3.UP,deg_to_rad(pan))),"Pan stop and body roll")
		OemCatalog.pose(part,0)
		if mounted:
			var bolt := system.create_round(FasteningTool.GRADES[0])
			var pad := float(entry.size.z)*.5-.016
			var issue := system.install(bolt,part.to_global(Vector3(pad,.023,pad)),-part.global_basis.y,.12)
			check(issue.is_empty(),"Optical mounting pad "+issue)
			bolts.append(bolt)
	var stub := parts[0]
	var head := parts[3]
	world.robotics.assign(stub,"Port quarter",10,false)
	var machine: Dictionary = world.machines.describe(head)
	check(OemOptics.primary(machine) == head,"Head is default primary")
	world.robotics.assign(stub,stub.oem_label,10,true)
	var issue := optics.start(head)
	check(issue.is_empty(),"Controlled view "+issue)
	if optics.active():
		check(root.get_camera_3d() == optics.camera and optics.camera.global_transform.is_equal_approx(head.get_node(OemOptics.AXIS).global_transform),"Camera follows mounted pupil")
		var target := parts[1]
		var ink: Label3D
		for mark in get_nodes_in_group(&"uv_service_ink"):
			if target.is_ancestor_of(mark):
				ink = mark
		target.global_transform = optics.camera.global_transform
		target.global_position += -target.global_basis.z*4-target.global_basis.y*.37
		optics._physics_process(.016)
		check(not ink.visible,"No illumination outside 3 m range")
		target.global_position += target.global_basis.z*3
		optics._physics_process(.016)
		check(ink.visible and not ink.no_depth_test,"OH-II lamp reveals depth-tested service ink")
		var condition := stub.definition.condition
		stub.definition.condition = "Broken"
		check(optics.route(press(KEY_0)) and optics.selected == head,"Broken view stays unavailable")
		check(OemOptics.primary(world.machines.describe(head)) == head,"Healthy primary fallback")
		stub.definition.condition = condition
		check(optics.route(press(KEY_0)) and optics.selected == stub and optics.status.contains(stub.oem_label),"Named tenth view")
		check(not ink.visible,"Visible-light view conceals ink")
		check(optics.route(press(KEY_1,false,true)) and optics.selected == stub,"Shift reserved")
		check(optics.route(press(KEY_1)) and optics.selected == head,"First free slot")
		check(optics.route(press(KEY_TAB)) and optics.selected == stub,"Explicit primary")
		check(not optics.route(press(KEY_1,false)) and not optics.active(),"Bare belt key passed through")
		optics.start(stub)
		var cell: MachineComponent = cart.batteries[0]
		var energy := cell.charge_wh
		cell.charge_wh = 0.0
		optics._physics_process(.016)
		check(not optics.active() and not optics.start(stub).is_empty(),"Unpowered view drops and refuses reconnect")
		cell.charge_wh = energy
		check(optics.start(stub).is_empty(),"Power restored")
		system.remove(bolts[0])
		optics._physics_process(.016)
		check(not optics.active() and world.get_node("Otis").controls_enabled,"Detach returns control")
	print("RD-030A optics · %d checks · %d failures" % [checks,failures])
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)
