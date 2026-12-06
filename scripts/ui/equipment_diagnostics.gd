class_name EquipmentDiagnostics
extends Control

const ACTIVE := Color("#e0f2da")
const READY := Color("#c3d8d5")
const DIM := Color("#a5b3b1")
var row := HBoxContainer.new()
var workshop: WorkshopEquipment

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 3)
	add_child(row)
	resized.connect(refresh)

func refresh() -> void:
	if workshop == null:
		return
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	var held := workshop.equipment.held_item()
	var keys := workshop.bindings.keys()
	keys.sort()
	visible = workshop.thigh_socket != null or workshop.available() or held != null
	var slot_width := clampf((size.x - 3.0 * keys.size()) / (keys.size() + 1), 20.0, 132.0)
	var origin := workshop.hand_origin
	var matched := false
	if held != null:
		for key in keys:
			var attachment := workshop.find_attachment(workshop.bindings[key])
			if attachment != null and attachment.storage == origin:
				matched = true
	add_slot(1, "HANDS" if held == null or matched else short_name(held), ACTIVE if held == null or not matched else READY, slot_width)
	for key in keys:
		var attachment := workshop.find_attachment(workshop.bindings[key])
		if attachment == null:
			add_slot(key, "OFFLINE", DIM, slot_width)
			continue
		var contents := attachment.storage.items()
		var active := held != null and attachment.storage == origin
		var name := short_name(held) if active else ("EMPTY" if contents.is_empty() else short_name(contents[0]))
		add_slot(key, name, ACTIVE if active else (DIM if contents.is_empty() else READY), slot_width)
	center_row.call_deferred()

func center_row() -> void:
	row.size = row.get_combined_minimum_size()
	row.position = (size - row.size) / 2.0

func add_slot(key: int, title: String, color: Color, available_width: float) -> void:
	var cell := PanelContainer.new()
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#223537f5") if color == ACTIVE else Color("#192527e8")
	style.border_width_bottom = 2 if color == ACTIVE else 1
	style.border_color = Color("#bd9b64") if color == ACTIVE else Color("#516663")
	style.set_corner_radius_all(2)
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	style.content_margin_left = 6 if available_width >= 40 else 3
	style.content_margin_right = style.content_margin_left
	cell.add_theme_stylebox_override("panel", style)
	row.add_child(cell)
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", 12)
	label.text = "%d  %s" % [key, title]
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var budget := available_width - style.content_margin_left * 2
	if font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > budget:
		label.text = "%d %s" % [key, abbreviation(title)]
		if font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > budget:
			label.text = str(key)
	cell.add_child(label)

static func short_name(item: InteractableObject) -> String:
	var kind: StringName = item.definition.properties.get("workshop_kind", &"")
	var defaults := {&"wrench": "WRENCH", &"hammer": "HAMMER"}
	return item.definition.properties.get("hud_name", defaults.get(kind, item.definition.display_name.to_upper().left(15)))

static func abbreviation(title: String) -> String:
	return {"UNI-BOLT": "UB", "UNI-BOLT II": "UB2", "WRENCH": "WR", "HAMMER": "HM",
		"EMPTY": "—", "OFFLINE": "×", "HANDS": "HD"}.get(title, title.left(3))
