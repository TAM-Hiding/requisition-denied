class_name BeltArrangement
extends RefCounted
## Keep the other attachments in their existing order. Minimize total cell
## travel, then the number moved, then prefer the earlier left-to-right plan.

static func place(belt: WorkshopWearable, item: WorkshopWearable, cell: int, direction: int) -> Dictionary:
	if item.footprint < 1 or cell < 0 or cell + item.footprint > belt.mounting_cells:
		return {}
	if direction not in [0, 180] or (direction == 180 and not item.reversible):
		return {}
	var neighbors: Array[WorkshopWearable] = []
	for module: WorkshopWearable in belt.mounts:
		if module != item:
			neighbors.append(module)
	neighbors.sort_custom(func(a: WorkshopWearable, b: WorkshopWearable) -> bool: return belt.mounts[a].x < belt.mounts[b].x)
	var remaining := (1 << neighbors.size()) - 1
	var reserved := Vector2i(cell, cell + item.footprint)
	var best := solve(belt, neighbors, remaining, 0, reserved, true, {})
	if best.is_empty():
		best = solve(belt, neighbors, remaining, 0, reserved, false, {})
	if best.is_empty():
		return {}
	var mounts: Dictionary = best.mounts
	mounts[item] = Vector2i(cell, direction)
	return mounts

static func solve(belt: WorkshopWearable, modules: Array[WorkshopWearable], remaining: int, first: int, reserved: Vector2i, ordered: bool, memo: Dictionary) -> Dictionary:
	if remaining == 0:
		return {"cost": 0, "moves": 0, "mounts": {}}
	var key := Vector2i(remaining, first)
	if memo.has(key):
		return memo[key]
	var best := {}
	for index in modules.size():
		var bit := 1 << index
		if not remaining & bit:
			continue
		var item := modules[index]
		var old := belt.mounts[item]
		for cell in range(first, belt.mounting_cells - item.footprint + 1):
			var end := cell + item.footprint
			if cell < reserved.y and end > reserved.x:
				continue
			var tail := solve(belt, modules, remaining ^ bit, end, reserved, ordered, memo)
			if tail.is_empty():
				continue
			var cost: int = tail.cost + absi(cell - old.x)
			var moves: int = tail.moves + int(cell != old.x)
			if best.is_empty() or cost < best.cost or (cost == best.cost and moves < best.moves):
				var mounts: Dictionary = tail.mounts.duplicate()
				mounts[item] = Vector2i(cell, old.y)
				best = {"cost": cost, "moves": moves, "mounts": mounts}
		if ordered:
			break
	memo[key] = best
	return best
