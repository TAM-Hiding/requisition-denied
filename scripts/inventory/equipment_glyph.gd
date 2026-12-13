class_name EquipmentGlyph
extends Control

var item: InteractableObject

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if not is_instance_valid(item):
		return
	var transform_scale := minf(size.x / 54.0, size.y / 35.0)
	draw_set_transform(size * 0.5 - Vector2(27, 17) * transform_scale, 0.0, Vector2.ONE * transform_scale)
	var steel := Color("#a7b8b4")
	var dark := Color("#3a5154")
	var amber := Color("#c7a16a")
	if item is FasteningTool:
		draw_rect(Rect2(11, 9, 33, 13), steel)
		draw_rect(Rect2(4, 11, 10, 6), steel)
		draw_colored_polygon(PackedVector2Array([Vector2(29, 20), Vector2(27, 32), Vector2(39, 32), Vector2(41, 20)]), dark.lightened(0.32))
		draw_rect(Rect2(29, 11, 13, 4), amber)
	elif item is WorkshopWearable and item.mounting_cells > 0:
		draw_rect(Rect2(4, 13, 46, 10), dark.lightened(0.2))
		draw_rect(Rect2(22, 10, 11, 16), amber, false, 2.0)
	elif item is WorkshopWearable:
		draw_colored_polygon(PackedVector2Array([Vector2(9, 7), Vector2(45, 7), Vector2(42, 27), Vector2(36, 31), Vector2(15, 31), Vector2(10, 27)]), dark.lightened(0.25))
		draw_rect(Rect2(9, 6, 36, 8), amber)
		draw_line(Vector2(30, 12), Vector2(30, 28), steel, 2)
	elif item.definition.properties.get("workshop_kind") == &"hammer":
		draw_line(Vector2(28, 30), Vector2(26, 12), amber, 6)
		draw_rect(Rect2(15, 5, 19, 9), steel)
		draw_circle(Vector2(36, 9), 5, steel)
	elif item.definition.properties.get("workshop_kind") == &"wrench":
		# Top view of the service wrench's two straight jaws, bridge and handle.
		var view := Transform2D(deg_to_rad(26.0), Vector2(27, 17.5))
		var profile := PackedVector2Array([Vector2(-22, -8), Vector2(-8, -8),
			Vector2(-8, -3), Vector2(21, -3), Vector2(22, -2), Vector2(22, 2),
			Vector2(21, 3), Vector2(-8, 3), Vector2(-8, 8), Vector2(-22, 8),
			Vector2(-22, 4), Vector2(-13, 4), Vector2(-13, -4), Vector2(-22, -4)])
		draw_colored_polygon(view * profile, steel)
		draw_line(view * Vector2(-6, 1), view * Vector2(19, 1), dark.lightened(0.18), 1.5, true)
	elif item.definition.object_id == &"RD016-GAUGE":
		draw_circle(Vector2(27, 17), 12, steel)
		draw_circle(Vector2(27, 17), 9, dark)
		draw_line(Vector2(27, 17), Vector2(32, 12), amber, 2)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(9, 12), Vector2(32, 5), Vector2(45, 12), Vector2(21, 20)]), steel)
		draw_colored_polygon(PackedVector2Array([Vector2(9, 12), Vector2(21, 20), Vector2(21, 30), Vector2(9, 22)]), dark)
		draw_colored_polygon(PackedVector2Array([Vector2(21, 20), Vector2(45, 12), Vector2(45, 22), Vector2(21, 30)]), dark.lightened(0.22))
