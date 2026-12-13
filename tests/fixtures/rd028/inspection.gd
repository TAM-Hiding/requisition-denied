extends "res://tests/validate_vehicle_operation.gd"
## A physical crosshair and the normal context menu. Headless runs cannot
## capture the mouse, so enter the same tap-E handler as belt acquisition.

func run() -> void:
	root.size = Vector2i(1280,720)
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.load_approved_layout = false
	root.add_child(facility)
	current_scene = facility
	actor = facility.get_node("Otis")
	op = facility.vehicle_operation
	ui = facility.get_node("InteractionUI")
	await frames(8)
	rig = VehicleReference.build(facility.scrap_supply)
	check(rig.ok, "Reference jig failed: " + str(rig.error))
	if rig.ok:
		await frames(50)
		await inspect_module(rig.cluster, 0.55)
		await inspect_module(rig.batteries[0], -0.55)
		await ownership(rig.cluster, rig.batteries[0], rig.seat)
	facility.queue_free()
	await frames(4)
	print("RD-028 machine inspection and ownership: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func inspect_module(item: VehicleModule, side: float) -> void:
	target(item, Vector3(side,0,-1.2), Vector3(0,0.10,0))
	await frames(3)
	check(ui.target == item, "Physical target")
	ui.interact_with_target(false)
	await frames(3)
	check(ui.menu_open, "Context opens menu")
	if not ui.menu_open: return
	check(ui.menu_items.visible, "Reopening shows controls")
	var index: int = ui.menu_actions.find(&"vehicle_diagnostics")
	check(index >= 0, "Inspection action")
	if index >= 0:
		var button: Button = ui.menu_items.get_child(index)
		check(button.text == "Machine Diagnostics" and not button.disabled, "Enabled inspection action")
		button.pressed.emit()
		await frames(3)
		check(root.get_visible_rect().encloses(ui.panel.get_rect()), "No clipped panel at 1280 × 720")
		check(WorldEntities.id_for(rig.cluster) in ui.information.text, "Cluster identity")
		check("Delivered" in ui.information.text and "Ground locomotion" in ui.information.text, "Machine overview")
		if item.module_kind == &"battery": check("This pack" in ui.information.text, "Individual pack details")
	ui.close_menu()

func ownership(cluster: VehicleModule, battery: VehicleModule, seat: VehicleModule) -> void:
	check(facility.machines.describe(cluster).owner == "Idle", "No initial operator")
	op.assign(cluster,"follow")
	await frames(5)
	check(facility.machines.describe(cluster).owner == "Follow Otis", "Active route")
	battery.charge_wh = 0
	await frames(3)
	check(facility.machines.describe(cluster).owner == "None", "No authority on depletion")
	battery.charge_wh = battery.capacity_wh
	await frames(3)
	check(facility.machines.describe(cluster).owner == "Idle", "No hidden motion after recharge")
	check(op.assignments[cluster].paused, "Route remains paused")
	op.select_parking(cluster,true)
	await frames(35)
	target(seat, Vector3(1.0,0,0.1), Vector3(0,0.36,0))
	check(op.mount(seat).is_empty(), "Seat occupied")
	await frames(3)
	check(facility.machines.describe(cluster).owner == "Otis", "Physical owner")
	key(KEY_W,true)
	await frames(3)
	battery.charge_wh = 0
	await frames(3)
	check(op.keys.is_empty() and facility.machines.describe(cluster).owner == "None", "Lost power clears keys")
	battery.charge_wh = battery.capacity_wh
	await frames(3)
	check(facility.vehicle_drive.configuration(cluster).translation.is_zero_approx(), "No retained drive")
	key(KEY_W,false)
	# The front deck keeps the battery, VC-1 and two wheels even after
	# leaving the frame. A viable drive must not inherit the old route.
	op.select_parking(cluster,true)
	await frames(35)
	check(op.dismount().is_empty(), "Operator leaves before unbolting")
	op.assign(cluster,"follow")
	var before: Dictionary = facility.machines.describe(cluster)
	check(before.owner == "Follow Otis", "Route active on original frame")
	var joint = facility.fastening.between(rig.plates[0],rig.spine)
	check(joint != null and facility.fastening.remove(joint.bolts[0]), "Unbolt powered front deck")
	var after: Dictionary = facility.machines.describe(cluster)
	check(after.machine_id != before.machine_id and "Ground locomotion" in after.capabilities, "Split changes chassis without losing drive capability")
	check(after.owner == "Idle" and op.capture().assignments[0].paused, "New chassis cannot inherit command even before a tick")
	await frames(4)
	check(op.assignments[cluster].paused, "Split pauses live route")
