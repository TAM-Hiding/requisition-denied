extends EquipmentDiagnostics
## Use the belt cells and personnel inventory styling. This view owns
## no storage and retains no references to the previously piloted body.
var sheet := PanelContainer.new()
var detail := InventoryScreen.label("",14)
var _signature := ""

func _ready() -> void:
	super()
	hide()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_theme_stylebox_override("panel",InventoryScreen.style(Color("#101b20ee")))
	add_child(sheet)
	var stack := VBoxContainer.new()
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(stack)
	var heading := InventoryScreen.label("MOUNTED EQUIPMENT     /     T   CLOSE",16)
	heading.add_theme_color_override("font_color",Color("#dfb979"))
	stack.add_child(heading)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size.x = 340.
	stack.add_child(detail)
	sheet.hide()

func present(pilot: OemPilot) -> void:
	var loadout = pilot.loadout
	sheet.visible = loadout.visible
	if sheet.visible:
		detail.text = loadout.readout()
		sheet.position = Vector2(6,164-get_viewport_rect().size.y)
		sheet.reset_size()
	var titles := PackedStringArray()
	for owner in loadout.mounted_slots.slice(0,9):
		if not is_instance_valid(owner): continue
		var storage := PhysicalContainer.contents_of(owner)
		var items := storage.items()
		titles.append("EMPTY" if items.is_empty() else short_name(items[0]))
	visible = sheet.visible or not titles.is_empty()
	var signature := str(size.x)+"|"+"|".join(titles)
	if signature==_signature: return
	_signature = signature
	for cell in row.get_children():
		row.remove_child(cell)
		cell.queue_free()
	var width := clampf((size.x - 3.*titles.size())/maxi(1,titles.size()),20.,132.)
	for i in titles.size():
		add_slot(i+1,titles[i],DIM if titles[i]=="EMPTY" else READY,width)
	center_row.call_deferred()
