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

func button(parent: Node, title: String) -> Button:
	for child in parent.find_children("*", "Button", true, false):
		if child.text == title:
			return child
	return null

func run() -> void:
	var facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	var panel: ScrapPanel = facility.scrap_session.scrap_panel
	var supply: ScrapSupply = facility.scrap_supply
	var stock_tab := button(panel,"STRUCTURAL STOCK")
	var vehicle_tab := button(panel,"VEHICLE PARTS")
	check(stock_tab.button_pressed and not vehicle_tab.button_pressed, "Selected catalog is visible at startup")
	vehicle_tab.pressed.emit()
	check(vehicle_tab.button_pressed and not stock_tab.button_pressed and panel.reference_button.visible, "Vehicle tab exposes the reference cart")
	stock_tab.pressed.emit()
	var index := -1
	for i in supply.catalog.size():
		if supply.catalog[i].recipe == "square_tube_750mm":
			index = i
	check(index >= 0, "Manufactured tubing available")
	panel.select_stock(index)
	button(panel.quantity_row, "8").pressed.emit()
	check(panel.quantity == 8 and panel.delivery_mode == "loose", "Preset selects eight loose items")
	button(panel.quantity_row, "−").pressed.emit()
	check(panel.quantity == 7, "Custom quantity decrements")
	button(panel.quantity_row, "+").pressed.emit()
	check(panel.quantity == 8, "Custom quantity increments")
	button(panel.mode_row, "SKID").pressed.emit()
	check(panel.delivery_mode == "pallet" and panel.dispense_button.text.contains("8 ON SKID"), "Request shows selected delivery arrangement")
	check(panel.total.text.contains("%.2f kg total" % (8 * float(supply.catalog[index].mass))), "Combined material mass follows quantity")
	var serial := supply.next_id
	panel.dispense_button.pressed.emit()
	check(supply.next_id == serial + 9 and panel.feedback.text.begins_with("Delivered 8"), "Confirm publishes eight bodies and one skid")
	panel.dispense_button.pressed.emit()
	check(supply.next_id == serial + 9 and not panel.feedback.text.begins_with("Delivered"), "Duplicate input in one frame is rejected")
	panel.select_stock(supply.catalog.size()-1)
	check(panel.quantity == 1 and not panel.mode_row.visible, "Single-only heavy article clears previous skid selection")
	panel.select_stock(index)
	panel.set_quantity(200)
	check(panel.quantity == ScrapSupply.MAX_QUANTITY, "Bulk quantity bounded")
	facility.queue_free()
	for i in 4:
		await physics_frame
	print("RD-022A requisition panel: %d checks, %d failures" % [checks, failures])
	quit(int(failures != 0))
