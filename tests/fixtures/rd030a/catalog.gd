extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	var panel: ScrapPanel = facility.scrap_session.scrap_panel
	var supply: ScrapSupply = facility.scrap_supply
	var hall: TerminalInteraction = facility.robotics_session
	check(hall.scrap_panel.oem_mode and hall.scrap_panel.supply == supply,"Shared Hall robotics catalog")
	check(facility.get_node("InteractionUI").station_for(facility.robotics_kiosk) == hall,"Kiosk interaction")
	var actor: OtisController = facility.get_node("Otis")
	actor.global_position = facility.robotics_kiosk.global_position + Vector3(0,-1.20,-1.55)
	for tick in 5: await physics_frame
	actor.camera.look_at(facility.robotics_kiosk.global_position)
	check(hall.enter(),"Enter Hall kiosk")
	hall.leave()
	var first := supply.next_id
	panel._tabs[2].pressed.emit()
	check(panel.oem_mode and panel.preview.visible and not panel.mode_row.visible, "OEM mode replaces bulk ordering")
	check(panel.stock.item_count == supply.oem_catalog.size() + 12, "All individual components and twelve prototypes")
	for i in panel.stock.item_count:
		panel.select_stock(i)
		check(panel.preview.bounds.has_volume() and panel.preview.model.get_child_count() > 0, panel.stock.get_item_text(i))
		if i < supply.oem_catalog.size():
			var row := supply.oem_catalog[i]
			check(panel.product.text.contains(row.title) and panel.product.text.contains(row.interface)
				and panel.product.text.contains(row.rating) and panel.product.text.contains(ScrapSupply.dimensions(row.size)),
				"Product specification for " + row.recipe)
		else:
			var capabilities := ["Stationary manipulation","Wheels + optics","Passive chassis",
				"Ground stepping + optics","Ground stepping + optics","Ground stepping + optics",
				"Ground stepping + arms","Ground stepping + optics","Ground stepping + optics",
				"Ground stepping + optics","Wheels + arm","Ground stepping + arms"]
			check(panel.product.text.contains(capabilities[i - supply.oem_catalog.size()])
				and panel.product.text.contains("W rated load"), "Prototype limits disclosed")
	check(supply.next_id == first and not panel.preview.find_children("*","PhysicsBody3D",true,false).size(),
		"Browsing consumes no identities or simulation bodies")
	var initial := panel.preview.camera.transform
	var drag := InputEventMouseMotion.new()
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.relative = Vector2(32,17)
	panel.preview._gui_input(drag)
	check(not panel.preview.camera.transform.is_equal_approx(initial), "Drag rotates the product")
	check(supply.dispense_oem(-1) == null and supply.dispense_oem(supply.oem_catalog.size()) == null, "Reject unknown product")
	panel.select_stock(0)
	panel.dispense_button.pressed.emit()
	var body := facility.get_node_or_null("Scrap_%d" % first) as VehicleModule
	check(body != null and body.get_meta(&"stock_recipe") == supply.oem_catalog[0].recipe, "Delivered selected physical article")
	panel.dispense_button.pressed.emit()
	check(supply.next_id == first+1 and panel.feedback.text.contains("PROCESSING"), "Same-frame duplicate denied")
	for i in 3:
		await process_frame
	check(panel.size.x <= 800 and panel.size.y <= 490 and panel.specs.size.y >= 60, "Fits the Development screen %s / %s" % [panel.size,panel.specs.size])
	for i in range(1,supply.oem_catalog.size()):
		await physics_frame
		var item := supply.dispense_oem(i)
		var entry := supply.oem_catalog[i]
		check(item is VehicleModule and item.get_meta(&"stock_recipe") == entry.recipe, "Deliver " + entry.recipe)
		if item != null:
			item.queue_free()
	panel._tabs[1].pressed.emit()
	check(panel.vehicle_mode and panel.reference_button.visible and not panel.preview.visible and panel.stock.item_count == supply.vehicle_catalog.size(),
		"Existing vehicle tab retained")
	panel._tabs[0].pressed.emit()
	check(panel.quantity_row.visible and panel.stock.item_count == supply.catalog.size(), "Existing structural tab retained")
	facility.queue_free()
	for i in 4:
		await physics_frame
	print("RD-030A catalogue: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))
