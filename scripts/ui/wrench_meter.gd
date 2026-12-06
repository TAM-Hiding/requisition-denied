class_name WrenchMeter
extends Control

const WIDTH := 328
const TRACK := Rect2(14, 36, 300, 12)
var bolt: ServiceFastener

func display(current: ServiceFastener) -> void:
	bolt = current
	visible = bolt != null
	queue_redraw()

func _draw() -> void:
	if bolt == null:
		return
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, WIDTH, 116), Color("#19272df8"))
	var instruction := "Seat wrench" if bolt.elapsed < ServiceFastener.ENGAGEMENT_SECONDS else "Keep pointer in green"
	draw_string(font, Vector2(14, 22), instruction, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#eef3e7"))
	draw_string(font, Vector2(160, 22), "←  →   to correct", HORIZONTAL_ALIGNMENT_RIGHT, 154, 14, Color("#cee5e4"))
	draw_rect(TRACK, Color("#694a41"))
	var half := TRACK.size.x * 0.5
	var center := TRACK.get_center().x
	var width := bolt.safe_width() * half
	draw_rect(Rect2(center - width, TRACK.position.y, 2 * width, TRACK.size.y), Color("#57846a"))
	draw_rect(Rect2(center + bolt.balance * half - 2, TRACK.position.y - 4, 4, TRACK.size.y + 8), Color.WHITE)
	bar(font, 71, "Travel", bolt.effort, Color("#93d8ba"))
	bar(font, 91, "Stress", bolt.stress, Color("#ed906e"))
	draw_string(font, Vector2(14, 109), "Hold LMB to turn  ·  Release to pause", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#c7d4d5"))

func bar(font: Font, y: float, label: String, amount: float, color: Color) -> void:
	draw_string(font, Vector2(14, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	var track := Rect2(75, y - 9, WIDTH - 89, 7)
	draw_rect(track, Color("#37494f"))
	track.size.x *= amount
	draw_rect(track, color)
