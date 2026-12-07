class_name ScrapPanel
extends MarginContainer

var supply: ScrapSupply
var stock := ItemList.new()
var detail := Label.new()
var feedback := Label.new()
var dispense_button := Button.new()
var selected := 0
var vehicle_mode := false
var reference_button := Button.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, 22)
	var appearance := Theme.new()
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["DejaVu Sans Mono", "monospace"])
	appearance.default_font = mono
	appearance.default_font_size = 19
	for kind in ["Label", "Button", "ItemList"]:
		appearance.set_color("font_color", kind, Color("bed7aa"))
	theme = appearance
	var column := VBoxContainer.new()
	add_child(column)
	var heading := Label.new()
	heading.text = "FACILITY / DEVELOPMENT SCRAP"
	heading.add_theme_font_size_override("font_size", 28)
	column.add_child(heading)
	var tabs := HBoxContainer.new()
	column.add_child(tabs)
	for tab_name: String in ["STRUCTURAL STOCK","VEHICLE PARTS"]:
		var tab := Button.new()
		tab.text = tab_name
		tab.pressed.connect(show_vehicle_catalog.bind(tab_name == "VEHICLE PARTS"))
		tabs.add_child(tab)
	var layout := HBoxContainer.new()
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(layout)
	stock.custom_minimum_size.x = 345
	layout.add_child(stock)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	layout.add_child(right)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.size_flags_vertical = SIZE_EXPAND_FILL
	right.add_child(detail)
	dispense_button.text = "DISPENSE ONE"
	right.add_child(dispense_button)
	reference_button.text = "BUILD REFERENCE CART"
	right.add_child(reference_button)
	reference_button.pressed.connect(build_reference)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(feedback)
	var exit_hint := Label.new()
	exit_hint.text = "ESC EXIT"
	column.add_child(exit_hint)
	stock.item_selected.connect(select_stock)
	stock.item_activated.connect(func(index: int) -> void:
		select_stock(index)
		dispense_selected())
	dispense_button.pressed.connect(dispense_selected)
	show_vehicle_catalog(false)

func show_vehicle_catalog(enabled: bool) -> void:
	vehicle_mode = enabled
	reference_button.visible = enabled
	stock.clear()
	for entry in (supply.vehicle_catalog if vehicle_mode else supply.catalog):
		stock.add_item("%s  %s" % [entry.icon,entry.title])
	stock.select(0)
	select_stock(0)

func build_reference() -> Dictionary:
	var result := VehicleReference.build(supply)
	feedback.text = "Reference cart assembled on Engineering Test Hall pad." if result.ok else result.error
	return result

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("10180f"))

func select_stock(index: int) -> void:
	selected = index
	var entry: Dictionary = supply.vehicle_catalog[index] if vehicle_mode else supply.catalog[index]
	detail.text = "%s\n\n%s\n\n%s\n%.2f kg\n\nDELIVERY / %s" % [
		entry.icon, String(entry.category).to_upper(), ScrapSupply.dimensions(entry.size), entry.mass,
		"ENGINEERING TEST HALL" if entry.get("industrial", false) else "PAD BESIDE RACK"]
	if vehicle_mode:
		var specification := ""
		match entry.kind:
			"battery":
				specification = "%.0f Wh  /  %.0f W continuous" % [entry.capacity_wh,entry.power_w]
			"wheel":
				specification = "%.0f N motor  /  %.0f W" % [entry.motor_force_n,entry.power_w]
			"eye":
				specification = "Eye capacity  /  1,500 kg"
			"cluster":
				specification = "Forward follows enclosure arrow"
			"seat":
				specification = "One seated operator"
			"caster":
				specification = "Unpowered rolling support"
		detail.text = "%s\n\n%s\n%.2f kg\n%s\n\nDELIVERY / ENGINEERING TEST HALL" % [
			entry.title,ScrapSupply.dimensions(entry.size),entry.mass,specification]
	feedback.text = ""

func dispense_selected() -> void:
	var part := supply.dispense_vehicle(selected) if vehicle_mode else supply.dispense(selected)
	feedback.text = "REQUISITION DENIED — DELIVERY AREA OBSTRUCTED"
	if part != null:
		var suffix := " to the Engineering Test Hall" if vehicle_mode or supply.catalog[selected].get("industrial", false) else ""
		feedback.text = "Dispensed %s%s." % [part.definition.display_name, suffix]
