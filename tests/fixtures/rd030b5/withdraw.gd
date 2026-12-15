extends "res://tests/validate_wedged_workpiece.gd"
## Hold the same suspended cart at different phases of the live swing.
## TRIAL=1..24 selects the chassis seed and adds 3..72 settling ticks.
var trial := int(OS.get_environment("TRIAL")) if OS.has_environment("TRIAL") else 5
var peak_depth := 0.0

func run() -> void:
	f = preload("res://scenes/facility.tscn").instantiate()
	f.chassis_seed = trial
	root.add_child(f)
	current_scene = f
	actor = f.get_node("Otis")
	p = actor.placement
	s = f.get("scrap_supply")
	system = f.get("fastening")
	await frames(10)
	await falling_deck()
	await twin_support_release()
	await under_cart()
	print("Wedge %d checks %d failures" % [checks,failures])
	f.queue_free()
	await frames(2)
	quit(int(failures>0))

func press_under_support(rear: InteractableObject, battery: InteractableObject, label: String) -> void:
	if label != "suspended":
		await super.press_under_support(rear, battery, label)
		return
	await frames(trial * 3)
	var start := rear.global_position
	var sample := monitor.bind(battery)
	physics_frame.connect(sample)
	await super.press_under_support(rear, battery, label)
	physics_frame.disconnect(sample)
	var offset := battery.global_position - start
	print("Suspended trial ", trial, " · peak overlap mm ", peak_depth * 1000., " · withdrawal ", offset)
	check(offset.z > .70, "Battery reached the opening beyond the wheels")
	check(not battery.freeze and not battery.fastened and battery.support_carrier == null
		and battery.collision_layer == 1 and battery.collision_mask == 1, "Released battery owns its collisions")

func monitor(battery: InteractableObject) -> void:
	if p.is_grabbing():
		peak_depth = maxf(peak_depth, p._clearance.overlap_depth(battery.global_transform))
