class_name WrenchMeter
extends Control

var bolt: ServiceFastener

func display(current: ServiceFastener) -> void:
	bolt = current
	visible = bolt != null
	queue_redraw()

func _draw() -> void:
	if bolt == null:
		return
	draw_rect(Rect2(0, 0, 220, 61), Color("#1b282e"))
	draw_rect(Rect2(68, 5, 84, 16), Color("#46795c"))
	draw_rect(Rect2(107 + bolt.balance * 105, 3, 6, 20), Color.WHITE)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(5, 38), "TRAVEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	draw_string(font, Vector2(5, 55), "STRESS", HORIZONTAL_ALIGNMENT_LEFT, -1, 12)
	draw_rect(Rect2(61, 30, 154, 6), Color("#36464a"))
	draw_rect(Rect2(61, 47, 154, 6), Color("#36464a"))
	draw_rect(Rect2(61, 30, 154 * minf(1, bolt.effort), 6), Color("#93d8ba"))
	draw_rect(Rect2(61, 47, 154 * minf(1, bolt.stress), 6), Color("#ed906e"))
