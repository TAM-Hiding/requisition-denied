extends "res://tests/fixtures/rd027b/complex.gd"
## Exercise the live mechanical graph using a radial test rig. Run a
## second process with -- --restore and the same disposable user directory.
const SAVE := "user://rd029-rig.json"

func run() -> void:
	if "--restore" in OS.get_cmdline_user_args():
		await restore_rig()
		if not failures:
			for suffix in ["", ".bak"]:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	else:
		var world := preload("res://scenes/facility.tscn").instantiate()
		world.world_save_path = SAVE
		root.add_child(world)
		current_scene = world
		for tick in 120:
			await physics_frame
			if world.world_ready: break
		if check(world.world_ready, "Facility ready"): await build_rig(world)
	if current_scene != null: current_scene.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("RD-030A cold robotics: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func build_rig(world: Node) -> void:
	var kit := OemPlatform.assemble(world.scrap_supply,6)
	if not check(kit.ok,kit.error): return
	for i in 70: await physics_frame
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	var optic: VehicleModule = machine.roles[&"camera"][0]
	world.robotics.assign(optic,"Deck watch",10,true)
	var pack: VehicleModule = machine.batteries[0]
	var socket: VehicleModule = world.robotics.latch(pack).a
	var cluster: VehicleModule = machine.cluster
	var vc: VehicleModule = world.robotics.latch(cluster).a
	check(not RoboticsService.accepts(vc,pack),"Reject incompatible flange")
	for module in [pack,cluster]:
		var dock := socket if module == pack else vc
		check(world.robotics.withdraw(module).is_empty(),"Open keeper")
		check(not world.machines.describe(optic).controlled,"No authority from contact")
		await physics_frame
		check(world.robotics.nearest(dock)==module,"Resolve freed module by open face")
		var reason: String = world.robotics.insert(dock,module)
		check(reason.is_empty(),"Reinsert "+reason)
		check(world.machines.describe(optic).controlled,"Recommission")
	var leg: VehicleModule = machine.roles[&"leg"][0]
	check(world.robotics.request_pose(leg,.42).is_empty(),"Start leg movement")
	for i in 50: await physics_frame
	check(is_equal_approx(leg.oem_pose,.42),"Stop at requested travel")
	var result := WorldPersistence.save(world,SAVE)
	if not check(result.ok,"Save "+result.get("error","")): return
	var original := WorldPersistence.load_candidate(SAVE)
	if not check(original.ok,"Load "+original.get("error","")): return
	var id := WorldEntities.id_for(optic)
	for field in ["slot","label","primary","pose","version"]:
		var bad: Dictionary = original.data.duplicate(true)
		bad.entities.records[id].oem[field] = 11
		check(not WorldPersistence.validate(bad).is_empty(),"Reject invalid "+field)
	var forged: Dictionary = original.data.duplicate(true)
	forged.connections.latches[0].b = id
	check(not WorldPersistence.validate(forged).is_empty(),"Reject spoofed pack")
	var digest := FileAccess.get_sha256(SAVE)
	optic.oem_slot = 11
	check(not WorldPersistence.save(world,SAVE).ok and FileAccess.get_sha256(SAVE)==digest,"Reject invalid live assignment without replacing checkpoint")
	optic.oem_slot = 10

func restore_rig() -> void:
	var original := WorldPersistence.load_candidate(SAVE)
	if not check(original.ok, "Cold checkpoint " + original.get("error", "")): return
	var digest := FileAccess.get_sha256(SAVE)
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	menu.save_path = SAVE
	root.add_child(menu)
	current_scene = menu
	for button in menu.find_children("*", "Button", true, false):
		if button.text == "Continue saved world":
			button.pressed.emit()
			break
	for tick in 120:
		await physics_frame
		if current_scene != null and current_scene != menu and current_scene.world_ready: break
	var world := current_scene
	if not check(world != null and world != menu and world.world_ready, "Cold Continue"): return
	var seen := 0
	for row in original.data.connections.latches:
		var dock := WorldEntities.resolve(world,row.a) as VehicleModule
		var module := WorldEntities.resolve(world,row.b) as VehicleModule
		var edge: FastenerConnection = world.robotics.latch(dock)
		if not check(edge and edge.b == module and edge.id == row.group,"Restored keeper and serial"): return
		var machine: Dictionary = world.machines.describe(dock)
		check(machine.controlled and machine.oem_powered,"Power and authority derived")
		var camera: VehicleModule = OemOptics.registry(machine).get(10)
		check(camera and camera.oem_primary and camera.oem_label == "Deck watch","Primary and slot")
		for leg in machine.roles[&"leg"]:
			if is_equal_approx(leg.oem_pose,.42): seen += 1
	check(seen == 2,"One posed leg on both socket paths")
	var saved := WorldPersistence.save(world,SAVE)
	check(saved.ok,"Re-save "+saved.get("error",""))
	check(FileAccess.get_sha256(SAVE+".bak") == digest,"First generation retained")
