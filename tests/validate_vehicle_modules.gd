extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func frames(count := 2) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	var supply: ScrapSupply = facility.scrap_supply
	var panel: ScrapPanel = facility.scrap_session.scrap_panel
	check(panel.stock.item_count == 31, "Original structural stock tab keeps its stable indices")
	panel.show_vehicle_catalog(true)
	check(panel.stock.item_count == 13 and panel.reference_button.visible, "Every module can be ordered at the rack")
	for index in supply.vehicle_catalog.size():
		var entry := supply.vehicle_catalog[index]
		panel.select_stock(index)
		panel.dispense_button.pressed.emit()
		var part := facility.get_node_or_null("Scrap_%d" % (supply.next_id-1)) as VehicleModule
		check(part != null and part.module_kind == StringName(entry.kind) and part.stage == entry.stage,
			"Manufactured article matches %s" % entry.recipe)
		if part == null:
			continue
		check(part.is_in_group(&"vehicle_modules") and part.get_meta(&"stock_recipe") == entry.recipe and
			is_equal_approx(part.mass,entry.mass) and part.get_node_or_null("ChassisHardware") != null,
			"Manufactured article has stable recipe, render geometry and physical mass")
		if part.rotor != null:
			var initial := part.rotor.rotation.x
			part.animate_wheel(2.0,0.1)
			check(is_equal_approx(part.rotor.rotation.x-initial,0.2) and part.get_node("WheelRotor/WheelAndRollers") != null,
				"Only rotor and mounted rollers rotate")
		if part.module_kind == &"wheel":
			check(part.wheel_radius > 0 and part.motor_force_n > 0 and part.handedness != 0 and
				"hand" in part.inspection_information().description,"Wheel has physical motor rating and visible handedness")
		if part.module_kind == &"battery":
			check(is_equal_approx(part.charge_wh,part.capacity_wh) and part.power_w > 0,"Battery arrives with its own charge and rating")
		if part.module_kind == &"eye":
			check(part.get_node("LiftingEyePoint").position == VehicleModule.EYE_POINT and part.rated_capacity_kg == 1500,
				"Marked eye and working aperture share a datum")
		var next := supply.next_id
		check(supply.dispense_vehicle(index) == null and not panel.build_reference().ok and supply.next_id == next,
			"Occupied delivery pad protects existing parts and serials")
		part.queue_free()
		await frames(3)
	var reference := panel.build_reference()
	check(reference.ok, "Terminal assembles the physical reference through ordinary bores: " + reference.error)
	if reference.ok:
		var system: FasteningSystem = facility.fastening
		var root_body := system.physics_root(reference.cluster) as InteractableObject
		check(reference.parts.size() == 13 and system.connected_members(root_body).size() == 13,
			"Reference is one rigid assembly containing thirteen player-accessible parts")
		check(system.incident(reference.batteries[0]).size() == 1 and system.incident(reference.batteries[0])[0].bolts.size() == 1,
			"Single accessible battery bolt allows field replacement")
		for part: InteractableObject in reference.parts:
			check(part.has_meta(ScrapSupply.PROVENANCE) and part.fastened and system.physics_root(part) == root_body,
				"Every reference body is removable standard stock")
		var sum := 0.0
		for part: InteractableObject in reference.parts:
			sum += part.definition.mass_kg
		check(is_equal_approx(sum,root_body.mass) and absf(sum-202.86) < 0.02, "Mixed-frame reference transfers all 202.86 kg to the solver")
		for i in reference.wheels.size():
			var wheel: VehicleModule = reference.wheels[i]
			check(wheel.handedness == (1 if i in [0,3] else -1), "Reference wheel arrangement is complementary across diagonals")
		await frames(60)
		check(root_body.global_basis.y.dot(Vector3.UP)>0.99 and absf(root_body.linear_velocity.y)<0.2,
			"Reference chassis settles upright on the floor")
		var neighbor := panel.build_reference()
		check(neighbor.ok and neighbor.cluster.global_position.distance_to(reference.cluster.global_position)>0.8,
			"A second cart uses a fully clear, separate jig position on the marked hall pad")
	panel.show_vehicle_catalog(false)
	check(panel.stock.item_count == 31 and not panel.reference_button.visible, "Returning to structural stock restores the original panel")
	facility.queue_free()
	await frames(3)
	print("RD-022 vehicle modules and terminal jig: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
