extends "res://tests/fixtures/rd029/seam.gd"

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	var supply: ScrapSupply = world.scrap_supply
	var recipes := {}
	for entry in supply.oem_catalog: recipes[entry.recipe] = entry
	var graph: FasteningSystem = world.fastening
	for i in 2:
		var location := Transform3D(Basis(Vector3.UP,.38),center+Vector3.RIGHT*i*2)
		var frame := supply.create_article(recipes["oem_frame_%d" % (i+1)],supply.next_id,location)
		graph.sync_body_transform(frame)
		var height: float = [.39,.62][i]
		var adapter := supply.create_article(recipes["oem_adapter_%d%d" % [i+1,i+2]],supply.next_id,location.translated_local(Vector3.UP*height))
		graph.sync_body_transform(adapter)
		var from := adapter.to_global(Vector3(.039 if i==0 else .0624,.078,.039 if i==0 else .0624))
		var issue := graph.install(graph.create_round(FasteningTool.GRADES[1]),from,-adapter.global_basis.y,.13)
		check(issue.is_empty(),"Adapter on frame crown "+issue)
		var arm := supply.create_article(recipes["oem_arm_%d_left" % (i+2)],supply.next_id,adapter.global_transform.translated_local(Vector3.UP*.060))
		graph.sync_body_transform(arm)
		var corner := .0624 if i==0 else .0858
		issue = graph.install(graph.create_round(FasteningTool.GRADES[1]),arm.to_global(Vector3(corner,.026,-corner)),-arm.global_basis.y,.10)
		check(issue.is_empty() and graph.connected_members(arm).has(frame),"Larger arm on smaller frame "+issue)
	for stage in [1,2,3]:
		var site := Transform3D(Basis(Vector3.RIGHT,.25),center+Vector3.FORWARD*stage)
		var tray := supply.create_article(recipes["oem_socket_bp_%d" % stage],supply.next_id,site) as VehicleModule
		var pack := supply.create_article(VehicleCatalog.by_recipe("veh_battery_%d" % stage),supply.next_id,site.translated_local(Vector3.UP*.105)) as VehicleModule
		graph.sync_body_transform(tray)
		graph.sync_body_transform(pack)
		var charge := pack.charge_wh
		var issue: String = world.robotics.insert(tray,pack)
		check(issue.is_empty(),"BP-%d fit %s" % [stage,issue])
		check(pack.global_transform.is_equal_approx(site * OemFrames.INSERT),"Align pack with tray datum")
		check(world.machines.describe(tray).available_w == VehicleCatalog.BATTERY_W[stage-1],"Stage rating")
		check(world.robotics.withdraw(pack).is_empty() and pack.charge_wh == charge and world.machines.describe(tray).available_w == 0,"Stage withdrawal")
	var kit := OemPlatform.assemble(supply,4)
	check(kit.ok,kit.error)
	if kit.ok:
		for tick in 60: await physics_frame
		var actor: OtisController = world.get_node("Otis")
		var ui := world.get_node("InteractionUI")
		var machine: Dictionary = world.machines.describe(kit.parts[0])
		var pack: VehicleModule = machine.batteries[0]
		var lens: VehicleModule = machine.roles[&"camera"][0]
		actor.global_position = lens.global_position + Vector3(0,-.32,-.80)
		for tick in 6: await physics_frame
		for action in [&"release_latch",&"insert_module",&"assign_camera",&"view_onboard"]:
			var target := pack if action in [&"release_latch",&"insert_module"] else lens
			actor.camera.look_at(target.global_position + Vector3.UP*(.05 if target==pack else .37))
			ui.open_menu(target)
			check(ui.menu_open and ui.menu_actions.has(action),"Physical menu "+action)
			if not ui.menu_open: continue
			ui.perform_action(action)
			if action == &"assign_camera":
				var dialog: ConfirmationDialog = world.robotics.editing
				if is_instance_valid(dialog):
					dialog.find_children("*","LineEdit",true,false)[0].text = "Lookout"
					dialog.get_ok_button().pressed.emit()
					await process_frame
				check(lens.oem_label=="Lookout","Apply via dialog")
			elif target == pack:
				check(world.machines.describe(lens).controlled == (action == &"insert_module"),"Power via service action")
			else:
				check(world.optics.active(),"Enter viewpoint using action menu")
				world.optics.finish()
			await physics_frame
	print("RD-030A interface fit: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
