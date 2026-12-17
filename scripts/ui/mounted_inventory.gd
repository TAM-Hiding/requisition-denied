extends EquipmentDiagnostics
## Keep the assigned key highlighted while its tool is in hand, like Otis.
## Detached or unbound origins fall back to the active hand.
var _signature := ""

func present(pilot: OemPilot) -> void:
	var hand := pilot.equipped
	var origin: int = pilot.loadout._origins.get(hand.get_instance_id(), 0) if hand else 0
	var active := 0
	var titles := PackedStringArray(["HANDS"])
	for owner in pilot.loadout.mounted_slots.slice(0, 5):
		if not is_instance_valid(owner): continue
		var storage := PhysicalContainer.contents_of(owner)
		var items := storage.items()
		if not storage.accessible:
			titles.append("OFFLINE")
		elif owner.get_instance_id() == origin and items.is_empty():
			active = titles.size()
			titles.append(short_name(hand))
		else:
			titles.append("EMPTY" if items.is_empty() else short_name(items[0]))
	if hand and active == 0:
		titles[0] = short_name(hand)
	show()
	var signature := str(size.x) + "|" + str(active) + "|" + "|".join(titles)
	if signature == _signature: return
	_signature = signature
	for cell in row.get_children():
		row.remove_child(cell)
		cell.queue_free()
	var width := clampf((size.x - 3. * titles.size()) / titles.size(), 20., 132.)
	for i in titles.size():
		var tint := DIM if titles[i] in ["EMPTY", "OFFLINE"] else READY
		add_slot(i + 1, titles[i], ACTIVE if i == active else tint, width)
	center_row.call_deferred()
