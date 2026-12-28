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
const HandlingJig := preload("res://scripts/scrap/handling_jig.gd")
var jig_mode := false
var equipment_mode := false
var reference_button := Button.new()
var quantity_row := HBoxContainer.new()
var mode_row := HBoxContainer.new()
var total := Label.new()
var quantity_label := Label.new()
var quantity := 1
var delivery_mode := "single"
var selected := 0
var vehicle_mode := false
var oem_mode := false
var preview := preload("res://scripts/scrap/oem_preview.gd").new()
var specs := ScrollContainer.new()
var product := Label.new()
var exit_hint := Label.new()
const PROTOTYPES := {
	0: "Scrap plate · three arms",
	1: "Wheeled camera frame",
	2: "Heavy digitigrade chassis",
	4: "Radial crab · four legs",
	6: "Radial crab · six legs",
	8: "Radial crab · eight legs",
	10: "Service biped · two arms",
	11: "Powered digitigrade walker",
	12: "Scrap plate · stride biped",
	13: "Scrap plate · four outriggers",
	14: "Wheeled service arm",
	15: "Service biped · articulated head",
}
var filters := HBoxContainer.new()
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
	for title: String in ["STRUCTURAL STOCK", "VEHICLE PARTS", "OEM PARTS", "HALL JIGS", "EQUIPMENT"]:
		var callback := show_oem_catalog if title == "OEM PARTS" else show_vehicle_catalog.bind(title == "VEHICLE PARTS")
		if title == "HALL JIGS": callback = _show_catalog.bind(3)
		if title == "EQUIPMENT": callback = _show_catalog.bind(4)
		var tab := choice(tabs, title, callback)
		tab.custom_minimum_size.y = 46
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		_tabs.append(tab)

	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 15)
	layout.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(layout)
	stock.custom_minimum_size.x = 366
	stock.add_theme_font_size_override("font_size", 17)
	var products := VBoxContainer.new()
	layout.add_child(products)
	products.add_child(filters)
	for title in ["ALL","ARMS","LEGS","OTHER","JIGS"]:
		var button := choice(filters,title,_filter_oem.bind(title))
		button.add_theme_font_size_override("font_size",14)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
	stock.size_flags_vertical = SIZE_EXPAND_FILL
	products.add_child(stock)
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
	right.add_child(preview)
	specs.size_flags_vertical = SIZE_EXPAND_FILL
	specs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(specs)
	product.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	product.size_flags_horizontal = SIZE_EXPAND_FILL
	product.add_theme_font_size_override("font_size",14)
	specs.add_child(product)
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
	exit_hint.add_theme_font_size_override("font_size",16)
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
	if not probe_links.visible or index < 0 or index >= probe_links.item_count: return
	var ref := probe_links.get_item_metadata(index) as WeakRef
	var item := ref.get_ref() as ObservationProbe if ref else null
	show_vehicle_catalog(vehicle_mode)
	if ProbeRemote.can_link(supply, item): pilot_requested.emit(item)

func list_deployed_probes() -> void:
	if probe_links.visible:
		show_vehicle_catalog(vehicle_mode)
		return
	probe_links.clear()
	for item: ObservationProbe in supply.get_tree().get_nodes_in_group(&"observation_probes"):
		if ProbeRemote.can_link(supply, item):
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
	_show_catalog(1 if enabled else 0)

func show_oem_catalog() -> void:
	_show_catalog(2)

func _show_catalog(tab: int) -> void:
	stock.show()
	probe_links.hide()
	deployed_probes.text = "LINK DEPLOYED OP/01"
	dispense_button.show()
	vehicle_mode = tab == 1
	oem_mode = tab == 2
	jig_mode = tab == 3
	equipment_mode = tab == 4
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == tab)
	reference_button.visible = vehicle_mode
	for item in [probe_button,deployed_probes,total,detail]:
		item.visible = not oem_mode
	if jig_mode or equipment_mode:
		probe_button.hide()
		deployed_probes.hide()
		total.hide()
	filters.visible = oem_mode
	preview.visible = oem_mode or equipment_mode
	specs.visible = oem_mode or equipment_mode
	if equipment_mode: detail.hide()
	feedback.add_theme_font_size_override("font_size",14 if oem_mode else 18)
	exit_hint.text = "DRAG TO ROTATE   ·   HALL JIG Q  /  SERVICE STAND   ·   ESC EXIT" if oem_mode else "ESC EXIT"
	quantity = 1
	stock.clear()
	if jig_mode or equipment_mode:
		preview.clear()
		quantity_row.hide()
		mode_row.hide()
		if equipment_mode:
			for entry in supply.equipment_catalog: stock.add_item(entry.title)
		else:
			for title in HandlingJig.LABELS: stock.add_item(title)
	elif oem_mode:
		quantity_row.hide()
		mode_row.hide()
		_filter_oem("ALL")
		return
	else:
		preview.clear()
		for entry in (supply.vehicle_catalog if vehicle_mode else supply.catalog):
			stock.add_item("%s  %s" % [entry.icon, entry.title])
	select_stock(0)
	stock.ensure_current_is_visible()

# Visible row numbers change on filtering. Keep the original catalog
# index on the row so that display, activation and delivery agree.
func _filter_oem(category: String) -> void:
	if not oem_mode: return
	for button: Button in filters.get_children():
		button.set_pressed_no_signal(button.text==category)
	stock.clear()
	for i in supply.oem_catalog.size():
		var entry := supply.oem_catalog[i]
		var group := "ARMS" if entry.kind=="arm" else ("LEGS" if entry.kind=="leg" else "OTHER")
		if category=="ALL" or category==group:
			stock.set_item_metadata(stock.add_item(entry.title),i)
	if category in ["ALL","JIGS"]:
		for i in PROTOTYPES.size():
			var title := "JIG  /  " + str(PROTOTYPES[PROTOTYPES.keys()[i]])
			stock.set_item_metadata(stock.add_item(title),supply.oem_catalog.size()+i)
	select_stock(0)
	stock.ensure_current_is_visible()

func select_stock(index: int) -> void:
	if index<0 or index>=stock.item_count: return
	stock.select(index)
	selected = int(stock.get_item_metadata(index)) if oem_mode else index
	if equipment_mode:
		var entry := supply.equipment_catalog[index]
		feedback.text = ""
		preview.present_equipment(entry,supply.get_parent())
		specs.scroll_vertical = 0
		product.text = "%s\n%s · %.2f kg\n%s" % [entry.title,ScrapSupply.dimensions(entry.size),entry.mass,entry.description]
		dispense_button.text = "DELIVER TO HALL"
	elif jig_mode:
		feedback.text = ""
		detail.text = [
			"OC-01 will rig and raise a 21-bolt cart. Leave the hook at its starting station. Remove the underside BP-II from the rear.",
			"Three bolted plates and two loose LD-3 legs. Try supported rotation and recover the leg resting on the stack.",
			"Two plates, angle, square tube, gusset and OEM optic. Compare free fit, B axis and J mating.",
			"Powered service biped with a removable head, controller, pack and limbs. Support the frame before removing a leg.",
			"An unofficial welded inspection stand. Powered survey head, cantilever shelf and removable battery and controller. Pilot its camera to inspect the Hall.",
			"A welded four-wheel rover with two independently articulated service arms, front and rear cameras and BP-II power.",
			"A walk-through welded inspection arch. Its camera gets power from one foot and control from the other.",
			"An open-top welded steel cargo basket with two overhead lifting eyes. Load loose scrap and use OC-01.",
			"A giant welded steel question mark. No practical purpose has been identified.",
			"Two LD-3 legs, bolted footplates, two service arms and an offset pack. Try short starts, reversals and stops.",
			"Engineering load test. Two gantry arms share weight on a loose frame. Watch for about 50 mm of skid clearance.",
			"Precision test bench. Bring a loaded Uni-Bolt and align it between guides. For routine tool use choose M.",
			"Pilot cart. E equip red gun on left · RMB aim · LMB bolt · R remove · B refill · 1 stow · 2 draw · T inventory.",
			"Tab · walk · E gun · 1 stow · Tab · Y · approach · Shift+G green · lift · J seat · Tab · 2 draw · RMB dot · LMB bolt.",
			"RF-II · LW-2H Sprint pair · BP-II S. Pilot the head in the long aisle. Shift+Y for close work. Leave space to brake.",
			"BP-02 live · BP-03 loose in guides. E on VC-1 → Service Crawl. E on 03 → Insert Module. E on 02 → Release Latch. Hold Shift+G · wheel down twice · lift.",
			"E on the RS-1 sign → Exchange Limbs. Park RF-II within 2 m. Change limbs, rebind controls or restore stock.",
			"Pilot VC-1 · V forks · Y chassis · hold U to narrow before W · I/K lift · J/L tilt · E lock · W+R turn. Repeat R for a pallet on a clear mark.",
			"GA-1 pair · Z Independent · Tab drum · G deploy · I/K reel · E brake · X release · F cut. Shift+I winds both.",
			"Reinforced walker · independent FL-3 forks. Pilot VC-1 and enter fork mode with V."
		][index]
		dispense_button.text = "RIG AND LIFT CART" if index == 0 else "DELIVER HALL JIG"
	elif oem_mode:
		_present_oem(selected)
	else:
		set_quantity(quantity)

func _prototype(index: int) -> int:
	return PROTOTYPES.keys()[index - supply.oem_catalog.size()]

func _present_oem(index: int) -> void:
	feedback.text = ""
	specs.scroll_vertical = 0
	if index < supply.oem_catalog.size():
		var entry := supply.oem_catalog[index]
		var mount := Basis.IDENTITY
		var instructions: String = entry.description
		if entry.kind in ["arm","leg"]:
			var hand: int = entry.handedness
			var side := ("LEFT" if hand<0 else "RIGHT") if hand else "RADIAL"
			if entry.kind=="arm":
				mount = Basis(Vector3.UP*hand,Vector3.RIGHT*hand,Vector3.FORWARD)
				instructions = side+" · +Y outward · +Z forward"
			else:
				mount = Basis(Vector3.RIGHT,PI) if hand else Basis(Vector3.BACK,PI)
				instructions = side+" · +Y down · +Z "+("forward" if hand else "outboard")
			instructions += "\n"+entry.description.trim_prefix(entry.title+" · ").get_slice(" · side mount",0)
		preview.present([{"entry":entry,"pose":Transform3D(mount,Vector3.ZERO)}])
		product.text = "%s\n%s\n%s · %.2f kg · %.0f W\n%s · %s\n%s" % [
			entry.title,entry.recipe,ScrapSupply.dimensions(entry.size),entry.mass,
			entry.power_w,entry.interface,entry.rating,instructions]
		dispense_button.text = "DELIVER COMPONENT TO HALL"
	else:
		var config := _prototype(index)
		var rows := OemPlatform.preview(config)
		preview.present(rows)
		var kg := 0.0
		var watts := 0.0
		var parts := PackedStringArray()
		for row in rows:
			kg += row.entry.mass
			if row.entry.get("kind","") != "battery":
				watts += row.entry.get("power_w",0.0)
			parts.append(row.entry.title)
		var capability := "Ground stepping + optics"
		var guidance := "Requires powered legs and stable footing."
		match config:
			0:
				capability = "Stationary manipulation"
				guidance = "BP-I supports two simultaneous arm motions."
			1:
				capability = "Wheels + optics"
				guidance = "Opposed camera views. Drive output limited by battery."
			2:
				capability = "Passive chassis"
				guidance = "Unpowered. Add VC-1, BP-III and optics to pilot."
			10,15:
				capability = "Ground stepping + arms"
				guidance = "BP-II shared by legs and both service arms."
			14:
				capability = "Wheels + arm"
				guidance = "BP-I shared by four wheel drives and service arm."
		product.text = "%s\nApprox. %s · %.2f kg\n%s · %.0f W rated load\n%s\n%s" % [
			PROTOTYPES[config], ScrapSupply.dimensions(preview.bounds.size), kg, capability, watts, guidance, " · ".join(parts)]
		dispense_button.text = "ASSEMBLE PROTOTYPE IN HALL"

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
	if equipment_mode:
		var order := supply.request_equipment(selected)
		feedback.text = "Delivered to Engineering Test Hall." if order.ok else order.error
		return
	if jig_mode:
		var jig := HandlingJig.new().order(supply,selected)
		feedback.text = "Delivered to Engineering Test Hall." if jig.ok else jig.error
		return
	if oem_mode:
		var order := supply.request_oem(selected) if selected < supply.oem_catalog.size() else OemPlatform.assemble(supply,_prototype(selected))
		var title: String = supply.oem_catalog[selected].title if selected<supply.oem_catalog.size() else PROTOTYPES[_prototype(selected)]
		feedback.text = "Delivered to Hall · "+title if order.ok else order.error
		return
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
