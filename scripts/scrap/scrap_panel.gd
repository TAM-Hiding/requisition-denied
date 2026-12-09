class_name ScrapPanel
extends MarginContainer

var supply: ScrapSupply
var stock := ItemList.new()
var detail := Label.new()
var feedback := Label.new()
var dispense_button := Button.new()
signal pilot_requested(probe: ObservationProbe)
var deployed_probes := Button.new()
var probe_links := ItemList.new()
var probe_button := Button.new()
var reference_button := Button.new()
var quantity_row := HBoxContainer.new()
var mode_row := HBoxContainer.new()
var total := Label.new()
var quantity_label := Label.new()
var quantity := 1
var delivery_mode := "single"
var selected := 0
var vehicle_mode := false
var _tabs: Array[Button] = []
var _presets := {}
var _modes := {}
var _more := Button.new()
var _less := Button.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		add_theme_constant_override("margin_" + side, 18)
	var appearance := Theme.new()
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["DejaVu Sans Mono", "monospace"])
	appearance.default_font = mono
	appearance.default_font_size = 18
	appearance.set_color("font_color", "Label", Color("c4dcb3"))
	appearance.set_color("font_color", "ItemList", Color("c4dcb3"))
	theme = appearance

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	add_child(column)
	var heading := Label.new()
	heading.text = "FACILITY / DEVELOPMENT SCRAP"
	heading.add_theme_font_size_override("font_size", 24)
	column.add_child(heading)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	column.add_child(tabs)
	for title: String in ["STRUCTURAL STOCK", "VEHICLE PARTS"]:
		var tab := choice(tabs, title, show_vehicle_catalog.bind(title == "VEHICLE PARTS"))
		tab.custom_minimum_size.y = 46
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		_tabs.append(tab)

	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 15)
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(layout)
	stock.custom_minimum_size.x = 366
	stock.add_theme_font_size_override("font_size", 17)
	layout.add_child(stock)
	probe_links.custom_minimum_size.x = 366
	probe_links.add_theme_font_size_override("font_size",17)
	layout.add_child(probe_links)
	probe_links.hide()
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	layout.add_child(right)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(detail)
	right.add_child(quantity_row)
	quantity_row.add_child(quantity_label)
	for n: int in [1, 2, 4, 8, 12]:
		_presets[n] = choice(quantity_row, str(n), set_quantity.bind(n))
	for button in [_less, _more]:
		button.text = "−" if button == _less else "+"
		button.custom_minimum_size.x = 33
		button.pressed.connect(func() -> void: set_quantity(quantity + (-1 if button == _less else 1)))
		quantity_row.add_child(button)
	right.add_child(mode_row)
	for mode: String in ["loose", "pallet"]:
		_modes[mode] = choice(mode_row, "LOOSE" if mode == "loose" else "SKID", choose_mode.bind(mode))
	total.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(total)
	var order_style := StyleBoxFlat.new()
	order_style.bg_color = Color("335039")
	order_style.border_color = Color("92b486")
	order_style.set_border_width_all(1)
	dispense_button.add_theme_stylebox_override("normal", order_style)
	dispense_button.custom_minimum_size.y = 44
	right.add_child(dispense_button)
	dispense_button.pressed.connect(dispense_selected)
	reference_button.text = "BUILD REFERENCE CART"
	right.add_child(reference_button)
	probe_button.text = "DELIVER OP/01 OBSERVATION PROBE"
	right.add_child(probe_button)
	deployed_probes.text = "LINK DEPLOYED OP/01"
	right.add_child(deployed_probes)
	deployed_probes.pressed.connect(list_deployed_probes)
	probe_links.item_clicked.connect(func(index: int, _at: Vector2, button: int) -> void:
		if button == MOUSE_BUTTON_LEFT: link_probe(index))
	probe_links.item_activated.connect(link_probe)
	probe_button.pressed.connect(func() -> void:
		feedback.text = "OP/01 delivered to the Engineering Test Hall pad." if supply.dispense_probe() != null else "Clear the Hall delivery pad and retry.")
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
	show_vehicle_catalog(false)

func choice(parent: Control, title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.toggle_mode = true
	button.custom_minimum_size = Vector2(35, 34)
	for state: String in ["normal", "pressed", "hover", "hover_pressed"]:
		var active := state in ["pressed", "hover_pressed"]
		var style := StyleBoxFlat.new()
		style.bg_color = Color("b1d99a") if active else Color("253e2d")
		if state.begins_with("hover"):
			style.bg_color = style.bg_color.lightened(0.12)
		style.border_color = Color("9dbe92")
		style.set_border_width_all(1)
		style.content_margin_left = 8 if title.length() > 2 else 3
		style.content_margin_right = style.content_margin_left
		button.add_theme_stylebox_override(state, style)
		var font_state := "font_color" if state == "normal" else "font_" + state + "_color"
		button.add_theme_color_override(font_state, Color("122417") if active else Color("e0ead9"))
	parent.add_child(button)
	button.pressed.connect(callback)
	return button

func link_probe(index: int) -> void:
	if not probe_links.visible: return
	var ref := probe_links.get_item_metadata(index) as WeakRef
	var item := ref.get_ref() as ObservationProbe if ref else null
	show_vehicle_catalog(vehicle_mode)
	if is_instance_valid(item) and item.deployable(): pilot_requested.emit(item)

func list_deployed_probes() -> void:
	if probe_links.visible:
		show_vehicle_catalog(vehicle_mode)
		return
	probe_links.clear()
	for item: ObservationProbe in supply.get_tree().get_nodes_in_group(&"observation_probes"):
		if item.deployable():
			probe_links.add_item("%s  ·  %s" % [item.definition.object_id,item.mode.capitalize()])
			probe_links.set_item_metadata(probe_links.item_count-1,weakref(item))
	stock.hide()
	probe_links.show()
	probe_links.grab_focus()
	if probe_links.item_count > 0: probe_links.select(0)
	dispense_button.hide()
	quantity_row.hide()
	mode_row.hide()
	total.hide()
	reference_button.hide()
	detail.text = "Select a deployed OP/01 to pilot." if probe_links.item_count else "No deployed probes."
	deployed_probes.text = "BACK TO CATALOGUE"
	feedback.text = ""

func show_vehicle_catalog(enabled: bool) -> void:
	stock.show()
	probe_links.hide()
	deployed_probes.text = "LINK DEPLOYED OP/01"
	dispense_button.show()
	total.show()
	vehicle_mode = enabled
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal((i == 1) == enabled)
	reference_button.visible = enabled
	quantity = 1
	stock.clear()
	for entry in (supply.vehicle_catalog if vehicle_mode else supply.catalog):
		stock.add_item("%s  %s" % [entry.icon, entry.title])
	stock.select(0)
	select_stock(0)

func select_stock(index: int) -> void:
	selected = index
	stock.select(index)
	set_quantity(quantity)

func set_quantity(count: int) -> void:
	var modes := supply.delivery_modes(selected, vehicle_mode)
	quantity = clampi(count, 1, ScrapSupply.MAX_QUANTITY) if modes.has("loose") else 1
	if quantity == 1:
		delivery_mode = "single"
	elif delivery_mode == "single" or not modes.has(delivery_mode):
		delivery_mode = "loose"
	quantity_row.visible = modes.has("loose")
	quantity_label.text = "QTY %d " % quantity
	for n: int in _presets:
		_presets[n].set_pressed_no_signal(n == quantity)
	_less.disabled = quantity <= 1
	_more.disabled = quantity >= ScrapSupply.MAX_QUANTITY
	mode_row.visible = quantity > 1 and modes.has("pallet")
	for mode: String in _modes:
		_modes[mode].visible = modes.has(mode)
		_modes[mode].set_pressed_no_signal(mode == delivery_mode)
	var entry: Dictionary = supply.vehicle_catalog[selected] if vehicle_mode else supply.catalog[selected]
	var hall: bool = quantity > 1 or vehicle_mode or entry.get("industrial", false)
	detail.text = "%s\n%s   /   %.2f kg\n%s" % [entry.title, ScrapSupply.dimensions(entry.size),
		entry.mass, "ENGINEERING TEST HALL" if hall else "PAD BESIDE RACK"]
	if vehicle_mode:
		match entry.kind:
			"battery": detail.text += "\n%.0f Wh  /  %.0f W continuous" % [entry.capacity_wh, entry.power_w]
			"wheel": detail.text += "\n%.0f N motor  /  %.0f W" % [entry.motor_force_n, entry.power_w]
			"eye": detail.text += "\nEye capacity  /  1,500 kg"
			"cluster": detail.text += "\nForward follows enclosure arrow"
			"seat": detail.text += "\nOne seated operator"
			"caster": detail.text += "\nUnpowered rolling support"
	total.text = "%d %s  ·  %.2f kg total" % [quantity, "piece" if quantity == 1 else "pieces", quantity * float(entry.mass)]
	dispense_button.text = "DELIVER ONE" if quantity == 1 else "DELIVER %d %s" % [quantity, "ON SKID" if delivery_mode == "pallet" else "LOOSE"]
	feedback.text = ""

func choose_mode(mode: String) -> void:
	if quantity > 1 and mode in ["loose", "pallet"] and supply.delivery_modes(selected, vehicle_mode).has(mode):
		delivery_mode = mode
	set_quantity(quantity)

func dispense_selected() -> void:
	var result := supply.request_delivery(selected, quantity, delivery_mode, vehicle_mode)
	if not result.ok:
		feedback.text = result.error
		return
	var entry: Dictionary = supply.vehicle_catalog[selected] if vehicle_mode else supply.catalog[selected]
	var destination := " to the Engineering Test Hall" if quantity > 1 or vehicle_mode or entry.get("industrial", false) else ""
	if quantity == 1:
		feedback.text = "Dispensed %s%s." % [entry.title, destination]
	else:
		feedback.text = "Delivered %d × %s%s." % [quantity, entry.title, destination]

func build_reference() -> Dictionary:
	var result := VehicleReference.build(supply)
	feedback.text = "Reference cart assembled on Engineering Test Hall pad." if result.ok else result.error
	return result

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("10180f"))
