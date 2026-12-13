extends "res://tests/fixtures/rd027b/complex.gd"
## Run in two Godot processes sharing a disposable user profile. Both saves use
## one cart with a replacement controller. Only the second has a broken wheel
## joint and a detached, still charged battery touching the deck.
const COMPLETE := "user://rd028-operational.json"
const PARTIAL := "user://rd028-partial.json"
const ENERGY := 317.25

func run() -> void:
	if "--restore" in OS.get_cmdline_user_args():
		for path in [PARTIAL, COMPLETE]:
			await resume_cart(path)
			if current_scene != null: current_scene.queue_free()
			await process_frame
			if failures: break
		if not failures:
			for path in [COMPLETE, PARTIAL]:
				for suffix in ["", ".bak"]:
					DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	else:
		var world := preload("res://scenes/facility.tscn").instantiate()
		world.world_save_path = COMPLETE
		root.add_child(world)
		current_scene = world
		for tick in 120:
			await physics_frame
			if world.world_ready: break
		if check(world.world_ready, "Facility ready"): await build_cart(world)
		world.queue_free()
		await process_frame
	OS.delay_msec(100)
	await process_frame
	print("RD-028 machine persistence: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func build_cart(world: Node) -> void:
	var hall: Node3D = world.get_node("EngineeringTestHall")
	var fixture := Builder.new()
	var cart := await fixture.build(world, hall.to_global(Vector3(2, .015, 5)))
	if not check(cart.ok, "Build cart " + cart.error): return
	var previous: VehicleModule = cart.cluster
	var frame: InteractableObject = cart.frame[0]
	var first: Dictionary = world.machines.describe(frame)
	check(first.controlled and first.cluster == previous, "Original controller linked")
	check(first.machine_id == WorldEntities.id_for(fixture.parts[0]), "First frame member identifies the machine")
	var replacement := await fixture.collect("veh_cluster", Vector3.ZERO) as VehicleModule
	if not check(replacement != null, "Dispense another cluster " + fixture.error): return
	var system := fixture.fastener
	var pose := previous.global_transform
	var joint := system.between(previous, cart.plates[0])
	if not check(joint != null and system.remove(joint.bolts[0]), "Unbolt original controller"): return
	check(not world.machines.describe(frame).controlled, "Loss of authority on removal")
	previous.global_position = fixture.origin + Vector3(1.8, .035, .35)
	replacement.global_transform = pose
	replacement.freeze = false
	system.sync_body_transform(previous)
	system.sync_body_transform(replacement)
	var site := pose * Vector3(.108, .018, .038) - fixture.origin
	var new_bolt := fixture.connect_parts(replacement, cart.plates[0], site, -pose.basis.y)
	if not check(new_bolt != null, "Bolt replacement to same deck " + fixture.error): return
	var battery: VehicleModule = cart.batteries[0]
	battery.charge_wh = ENERGY
	var live: Dictionary = world.machines.describe(frame)
	check(live.machine_id == first.machine_id and live.cluster == replacement, "Same frame, new controller")
	check(live.controlled and "Ground locomotion" in live.capabilities, "Controller commissioned")
	var published := WorldPersistence.save(world, COMPLETE)
	if not check(published.ok, "Save commissioned cart " + published.get("error", "")): return
	var wheel: VehicleModule = cart.wheels[0]
	system.apply_structural_load(wheel, wheel.global_position, Vector3.DOWN * 1e7)
	check(system.failed.size() == 1 and not wheel.fastened, "Actual wheel fracture")
	joint = system.between(battery, cart.plates[2])
	if not check(joint != null and system.remove(joint.bolts[0]), "Unbolt pack"): return
	var split: Dictionary = world.machines.describe(frame)
	check(split.machine_id == first.machine_id and split.cluster == replacement, "Split preserves frame identity")
	check(not split.powered and not split.controlled and split.wheels.size() == 3, "Detached parts no longer contribute")
	published = WorldPersistence.save(world, PARTIAL)
	check(published.ok, "Save incomplete cart " + published.get("error", ""))

func resume_cart(path: String) -> void:
	var original := WorldPersistence.load_candidate(path)
	if not check(original.ok, "Cold reader " + original.get("error", "")): return
	var digest := FileAccess.get_sha256(path)
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	menu.save_path = path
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
	if not check(world != null and world != menu and world.world_ready, "Menu Continue " + path): return
	var complete := path == COMPLETE
	var records: Dictionary = original.data.entities.records
	var ids: Array[String] = []
	var datum := ""
	var battery: VehicleModule
	var seat: VehicleModule
	for id: String in records:
		match records[id].definition:
			"flat_bar_650mm":
				if datum.is_empty() or WorldEntitySchema.stock_serial(id) < WorldEntitySchema.stock_serial(datum):
					datum = id
			"veh_cluster": ids.append(id)
			"veh_battery_2": battery = WorldEntities.resolve(world, id)
			"veh_seat": seat = WorldEntities.resolve(world, id)
	if not check(ids.size() == 2 and battery != null and seat != null, "Resolve persistent parts"): return
	# The replacement was dispensed after the original cluster.
	ids.sort_custom(func(a, b): return WorldEntitySchema.stock_serial(a) < WorldEntitySchema.stock_serial(b))
	var previous := WorldEntities.resolve(world, ids[0]) as VehicleModule
	var current := WorldEntities.resolve(world, ids[1]) as VehicleModule
	if not check(previous != null and current != null, "Resolve both controllers"): return
	var live: Dictionary = world.machines.describe(seat)
	check(not datum.is_empty() and live.machine_id == datum, "Machine still identified by original frame member")
	check(live.cluster_id == ids[1] and live.cluster == current and live.clusters.size() == 1, "Replacement owns its original assembly")
	var loose: Dictionary = world.machines.describe(previous)
	check(not previous.fastened and not loose.controlled and loose.machine_id == ids[0]
		and loose.cluster_id.is_empty(), "Old controller stays separate with its own identity")
	check(live.powered == complete and live.controlled == complete, "Power and control reconstructed")
	check(("Ground locomotion" in live.capabilities) == complete, "Capability reconstructed")
	check(live.wheels.size() == (4 if complete else 3) and live.batteries.has(battery) == complete, "Only connected components discovered")
	check(absf(battery.charge_wh - ENERGY) < .001, "Stored Wh survives Continue within standby draw")
	check(is_equal_approx(live.available_w, battery.power_w if complete else 0.0), "Power capacity belongs to connected domain")
	var system: FasteningSystem = world.fastening
	check(system.failed.size() == (0 if complete else 1), "Broken joint count")
	if not complete and not system.failed.is_empty():
		var bolt: InstalledFastener = system.failed[0]
		var detached := bolt.b as VehicleModule
		check(detached != null and detached.module_kind == &"wheel" and not live.members.has(detached)
			and not detached.fastened and world.machines.describe(detached).machine_id == WorldEntities.id_for(detached),
			"Failed bolt does not reattach wheel")
		check(live.charge_wh == 0 and not battery.fastened
			and world.machines.describe(battery).machine_id == WorldEntities.id_for(battery),
			"Loose charged pack cannot energize frame")
	var saved := WorldPersistence.save(world, path)
	if not check(saved.ok, "Re-save " + saved.get("error", "")): return
	check(FileAccess.get_sha256(path + ".bak") == digest, "Previous generation retained")
	var reopened := WorldPersistence.load_candidate(path)
	if check(reopened.ok, "Re-open second generation"): compare_bolts(original.data, reopened.data)
	if not complete:
		world.vehicle_drive.command(current, Vector2(0, .5), 0)
		await physics_frame
		await physics_frame
		var isolated: Dictionary = world.machines.describe(seat)
		check(not isolated.powered and isolated.power_w == 0.0 and battery.charge_wh == ENERGY,
			"Cold unpowered command draws nothing from a detached battery")
	else:
		var start := seat.global_position
		for tick in 80:
			world.vehicle_drive.command(current, Vector2(0, .5), 0)
			await physics_frame
		check(seat.global_position.slide(Vector3.UP).distance_to(start.slide(Vector3.UP)) > .15 and battery.charge_wh < ENERGY - .01, "Restored controller drives the cart and consumes pack energy")
