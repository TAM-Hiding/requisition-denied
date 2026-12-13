extends "res://tests/fixtures/rd027b/complex.gd"
## Exercise the live mechanical graph using a custom Stage II cart. Run a
## second process with -- --restore and the same disposable user directory.
const SAVE := "user://rd029-welds.json"
const INCH := 0.0254
const CHARGE := 317.25

func run() -> void:
	if "--restore" in OS.get_cmdline_user_args():
		await restore_welds()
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
		if check(world.world_ready, "Facility ready"): await build_welds(world)
	if current_scene != null: current_scene.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("RD-029 welded machine: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func build_welds(world: Node) -> void:
	var fixture := Builder.new()
	var hall: Node3D = world.get_node("EngineeringTestHall")
	var cart := await fixture.build(world, hall.to_global(Vector3(2, .015, 5)))
	if not check(cart.ok, "Fabricate vehicle " + cart.error): return
	var system := fixture.fastener
	var battery: VehicleModule = cart.batteries[0]
	var plate: InteractableObject = cart.plates[2]
	var cluster: VehicleModule = cart.cluster
	var wheel: VehicleModule = cart.wheels[0]
	var beam: InteractableObject = cart.frame[2]
	var frame_id: String = world.machines.describe(plate).machine_id
	battery.charge_wh = CHARGE
	var joint := system.between(battery, plate)
	if not check(system.remove(joint.bolts[0]), "Remove pack bolt"): return
	check(not world.machines.describe(plate).controlled, "A touching battery is isolated")
	# Underside pack sits upside-down. Its +X flange runs along the deck.
	var start := battery.to_global(Vector3(.19575, -.008, -.05))
	var step := Vector3.BACK * (INCH / 3.0)
	var normal := (Vector3.DOWN + Vector3.RIGHT).normalized()
	var before := battery.global_transform
	var issue := system.weld(battery, plate, start, start, normal)
	check(not issue.is_empty() and not battery.fastened, "A stationary point grants no joint")
	for i in 3:
		issue = system.weld(battery, plate, start + i * step, start + (i + 1) * step, normal)
		if not check(issue.is_empty(), "Deposit pack seam %d %s" % [i, issue]): return
		joint = system.between(battery, plate)
		if not check(joint != null and joint.welds.size() == i + 1 and joint.bolts.is_empty(), "Incremental weld-only edge"): return
	check(battery.global_transform.is_equal_approx(before), "Welding does not draw the pack into a new pose")
	var rating := 0.0
	for bead in joint.welds: rating += bead.strength()
	check(absf(rating - FasteningTool.GRADES[0].strength) < .02, "One inch has standard bolt capacity")
	issue = system.weld(plate, battery, start + step, start, normal)
	check(not issue.is_empty() and joint.welds.size() == 3, "Reverse pass cannot duplicate strength")
	var live: Dictionary = world.machines.describe(plate)
	check(live.controlled and live.available_w == battery.power_w and live.batteries == [battery], "One fused pack energizes the frame once")
	var center := start + 1.5 * step
	system.apply_structural_load(battery, center, Vector3.DOWN * rating * .90)
	check(system.failed_welds.is_empty() and battery.fastened, "Subcritical direct loading")
	system.apply_structural_load(battery, center, Vector3.DOWN * rating * 1.1)
	if not check(system.failed_welds.size() == 3 and not battery.fastened, "Overload separates the welded battery"): return
	live = world.machines.describe(plate)
	check(not live.controlled and live.available_w == 0.0 and battery.charge_wh == CHARGE, "Fracture revokes supply without consuming Wh")
	check(system.physics_root(battery) != system.physics_root(plate) and not battery.freeze, "Released pack has independent motion")
	start = battery.to_global(Vector3(-.19575, -.008, -.08))
	issue = system.weld(battery, plate, start, start + step, (Vector3.DOWN + Vector3.LEFT).normalized())
	if not check(issue.is_empty(), "Reconnect at opposite flange " + issue): return

	var front: InteractableObject = cart.plates[0]
	if not check(system.remove(system.between(cluster, front).bolts[0]), "Unbolt controller"): return
	live = world.machines.describe(plate)
	check(live.powered and not live.controlled, "Frame retains energy without authority")
	start = cluster.to_global(Vector3(.125, -.008, -.05))
	issue = system.weld(cluster, front, start, start + step, (Vector3.RIGHT + Vector3.UP).normalized())
	if not check(issue.is_empty(), "Weld VC-1 flange " + issue): return
	check(world.machines.describe(plate).cluster == cluster, "Weld grants authority to the same VC-1")

	# Retain one mixed edge. Remove the other wheel bolt after welding.
	for i in 2:
		wheel = cart.wheels[i]
		var sign_x := 1.0 if i == 0 else -1.0
		start = wheel.to_global(Vector3(sign_x * .115 * wheel.wheel_radius / .17, .270, -.01))
		issue = system.weld(wheel, beam, start, start + step, (Vector3.DOWN + Vector3.RIGHT * sign_x).normalized())
		if not check(issue.is_empty(), "Wheel mounting plate %d %s" % [i, issue]): return
		joint = system.between(wheel, beam)
		check(joint.welds.size() == 1 and joint.bolts.size() == 1, "Weld and bolt coexist on a single physical edge")
		if i == 0:
			var bolt := joint.bolts[0]
			check(system.remove(bolt) and not system.remove(bolt) and wheel.fastened and joint.welds.size() == 1,
				"Uni-Bolt withdrawal cannot erase a weld")
		else:
			# The grade 8 bolt can carry 150 units alone. Its weld cannot.
			var retained := joint.bolts[0]
			system.apply_structural_load(wheel, retained.head(), Vector3.DOWN * 150, false, beam)
			if not check(joint.welds.is_empty() and joint.bolts == [retained] and wheel.fastened,
					"Local weld failure leaves the surviving bolt and wheel in service"): return
			start += .025 * Vector3.BACK
			issue = system.weld(wheel, beam, start, start + step, (Vector3.DOWN + Vector3.LEFT).normalized())
			if not check(issue.is_empty(), "Separate weld on surviving mixed group " + issue): return
	live = world.machines.describe(plate)
	check(live.machine_id == frame_id and live.wheels.size() == 4 and "Ground locomotion" in live.capabilities, "Mixed cart commissioned")
	world.welder.held = true
	var busy := WorldPersistence.capture(world)
	check(not busy.ok and busy.get("retryable", false) and "LF-01" in busy.error, "Handpiece must be docked before checkpointing")
	world.welder.held = false
	world.welder.handling = true
	busy = WorldPersistence.capture(world)
	check(not busy.ok and busy.get("retryable", false) and "LF-01" in busy.error, "Release the handle before checkpointing")
	world.welder.handling = false
	world.welder.global_position += Vector3.RIGHT * .25
	world.welder.parked = false
	var saved := WorldPersistence.save(world, SAVE)
	if not check(saved.ok, "Save mixed machine " + saved.get("error", "")): return
	var digest := FileAccess.get_sha256(SAVE)
	var bead := joint.welds[0]
	var end := bead.end
	bead.end = bead.start
	check(not WorldPersistence.save(world, SAVE).ok and FileAccess.get_sha256(SAVE) == digest, "Invalid live bead cannot replace a good checkpoint")
	bead.end = end
	var stripped: Dictionary = saved.data.duplicate(true)
	stripped.connections.erase("welding")
	check(not WorldPersistence.validate(stripped).is_empty(), "Missing welding extension cannot silently discard joints")
	var overlapping: Dictionary = saved.data.duplicate(true)
	var table: Dictionary = overlapping.connections.welding
	var extra: Dictionary = table.welds[0].duplicate(true)
	extra.id = table.next_weld
	table.next_weld += 1
	for prefix in ["", "back_"]:
		var u := WorldEntities.vector(extra[prefix+"start"])
		var v := WorldEntities.vector(extra[prefix+"end"])
		extra[prefix+"end"] = InventoryItem.vector_array(u.lerp(v, .7))
	table.welds.append(extra)
	check("overlaps" in WorldPersistence.validate(overlapping), "Reject a second serial overlapping part of a live seam")
	for key in ["handpiece", "id"]:
		var detached: Dictionary = saved.data.duplicate(true)
		detached.connections.welding.cart[key] = "LF-02"
		check(not WorldPersistence.validate(detached).is_empty(), "Reject wrong cart field " + key)
	for key in ["id", "a", "end", "normal", "group"]:
		var bad: Dictionary = saved.data.duplicate(true)
		var rows: Array = bad.connections.welding.welds
		var row: Dictionary = rows[0]
		row[key] = {"id":rows[1].id, "a":row.b, "end":row.start, "normal":[0,0,0], "group":-1}[key]
		check(not WorldPersistence.validate(bad).is_empty(), "Reject invalid weld field " + key)

func restore_welds() -> void:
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
	var system: FasteningSystem = world.fastening
	var welding: Dictionary = original.data.connections.welding
	var pose: Transform3D = InventoryItem.parse_pose(welding.cart.pose)
	check(not world.welder.parked and not world.welder.held and not world.welder.handling and world.welder.global_position.distance_to(pose.origin) < .01, "Restored cart pose, stowed tool and released brake")
	var members := {}
	var mixed := 0
	for joint in system.connections:
		if not joint.welds.is_empty() and not joint.bolts.is_empty(): mixed += 1
		for bead in joint.welds: members[bead.id] = bead
	check(mixed == 1 and members.size() == 4 and system.failed_welds.size() == 4, "One mixed group, three pure welds and four broken segments")
	for bead in system.failed_welds: members[bead.id] = bead
	var cluster: VehicleModule
	for row in welding.welds:
		var bead = members.get(int(row.id))
		if not check(bead != null and bead.broken == row.broken and bead.group_id == row.group, "Segment identity and condition"): return
		check(is_instance_valid(bead.visual) and bead.visual.get_parent() == bead.a, "Bead or fracture remains visible on workpiece")
		check(WorldEntities.id_for(bead.a) == row.a and WorldEntities.id_for(bead.b) == row.b, "Stable welded endpoints")
		if bead.a is VehicleModule and bead.a.module_kind == &"cluster": cluster = bead.a
	if not check(cluster != null, "Resolve original controller"): return
	var live: Dictionary = world.machines.describe(cluster)
	if not check(live.controlled and live.cluster == cluster and live.wheels.size() == 4 and live.batteries.size() == 1, "Welded machine restored"): return
	check(live.available_w == 1200.0 and absf(live.charge_wh - CHARGE) < .001, "One Stage II supply")
	var saved := WorldPersistence.save(world, SAVE)
	if not check(saved.ok, "Re-save " + saved.get("error", "")): return
	check(FileAccess.get_sha256(SAVE + ".bak") == digest, "Original generation retained")
	var second := WorldPersistence.load_candidate(SAVE)
	if not check(second.ok, "Reopen second generation"): return
	compare_bolts(original.data, second.data)
	var after: Dictionary = second.data.connections.welding
	check(after.next_weld == welding.next_weld and after.cart.id == welding.cart.id and after.cart.handpiece == welding.cart.handpiece, "Serial allocator, cart and handpiece survive")
	var rows := {}
	for row in after.welds: rows[row.id] = row
	for row in welding.welds: check(rows.get(row.id) == row, "Preserve complete seam record %d" % row.id)
	var start := cluster.global_position
	for tick in 80:
		world.vehicle_drive.command(cluster, Vector2(0, .5), 0)
		await physics_frame
	check(cluster.global_position.slide(Vector3.UP).distance_to(start.slide(Vector3.UP)) > .15 and live.batteries[0].charge_wh < CHARGE - .01,
		"Restored welded cart moves under power")
