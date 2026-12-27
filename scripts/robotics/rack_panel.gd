extends ConfirmationDialog
## Local service by floor Otis. Every button resolves the physical rack again.
const Exchange := preload("res://scripts/robotics/rack_exchange.gd")
const Keys := preload("res://scripts/robotics/oem_actions.gd")
const CAPTION := {"armL":"Left arm","armR":"Right arm","legL":"Left leg","legR":"Right leg"}
var bay: Exchange
var display := Label.new()
var note := Label.new()
var rows := VBoxContainer.new()
var restore := Button.new()
var binding := OptionButton.new()
var change := Button.new()
var listening := false
var panel: CanvasLayer

func open(ui: CanvasLayer,part: VehicleModule) -> void:
	panel = ui
	bay = Exchange.new(ui.get_parent(),part)
	title = "RS-1    /    RF-II exchange    •    "+WorldEntities.id_for(part)
	get_ok_button().text = "Done"
	get_cancel_button().hide()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation",10)
	add_child(box)
	box.add_child(display)
	box.add_child(rows)
	restore.text = "Restore stock     /     WA-1 hands   +   LW-2 legs"
	restore.pressed.connect(swap.bind({"armL":"WA-1","armR":"WA-1","legL":"LW-2","legR":"LW-2"}))
	box.add_child(restore)
	var inspect := Button.new()
	inspect.text = "Recheck parked hardware"
	inspect.pressed.connect(_refresh)
	box.add_child(inspect)
	var divider := HSeparator.new()
	box.add_child(divider)
	var controls := HBoxContainer.new()
	controls.add_child(binding)
	for action in Keys.DEFAULTS: binding.add_item(String(action).capitalize())
	binding.item_selected.connect(func(_index): _key())
	binding.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	change.custom_minimum_size.x = 218
	change.pressed.connect(func():
		listening = true
		change.text = "Press a key …")
	controls.add_child(change)
	box.add_child(controls)
	note.custom_minimum_size = Vector2(605,46)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(note)
	_key()
	_refresh()
	visibility_changed.connect(func():
		if not visible:
			queue_free()
			ui.close_menu())
	popup_centered()

func _key() -> void:
	listening = false
	change.text = "Rebind    /    "+Keys.label(Keys.DEFAULTS.keys()[binding.selected])

func _input(event: InputEvent) -> void:
	if not listening or not event is InputEventKey or not event.pressed or event.echo: return
	get_viewport().set_input_as_handled()
	var code: Key = event.physical_keycode if event.physical_keycode else event.keycode
	note.text = Keys.change(Keys.DEFAULTS.keys()[binding.selected],code) if code!=KEY_ESCAPE else "Binding unchanged"
	_key()

func _refresh() -> void:
	bay.refresh()
	for child in rows.get_children():
		rows.remove_child(child)
		child.queue_free()
	restore.disabled = not bay.issue.is_empty()
	display.text = bay.issue if bay.issue else "Fitted     /     "+WorldEntities.id_for(bay.frame)+"      •      Select replacement from nearby stands"
	if bay.issue: return
	for slot: String in CAPTION:
		var options := HBoxContainer.new()
		var heading := Label.new()
		heading.text = CAPTION[slot]+"   /   "+bay.parked[slot].family
		heading.custom_minimum_size.x = 175
		options.add_child(heading)
		rows.add_child(options)
		for family: String in Exchange.FAMILIES[0 if slot.begins_with("arm") else 1]:
			var button := Button.new()
			button.text = family
			button.custom_minimum_size.x = 80
			button.disabled = not bay.offers.has(slot+family)
			options.add_child(button)
			if button.disabled: continue
			var part: VehicleModule = bay.offers[slot+family].part
			button.tooltip_text = "%s   /   %s\n%.1f kg   •   %.0f W   •   %.1f kg rating\n%s" % [
				part.definition.display_name,WorldEntities.id_for(part),part.definition.mass_kg,part.power_w,part.rated_capacity_kg,part.definition.description]
			button.pressed.connect(swap.bind({slot:family}))
	note.text = "Hover for ratings. Exchange returns the old cartridge to the same rack. Press E on the controller to pilot."

func swap(request: Dictionary) -> void:
	var actor: OtisController = panel.otis
	if not is_instance_valid(bay.stand) or not panel.service.permitted(actor,actor.camera,bay.stand,actor.interaction_distance):
		hide()
		return
	var issue := bay.exchange(request)
	_refresh()
	note.text = issue if issue else "Fitted and bolted. The original hardware is on the rack."
