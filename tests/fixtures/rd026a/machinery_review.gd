extends "res://tests/fixtures/rd026/benchmark.gd"
## Paired inspection views. Positions are in metres relative to the actual
## layout item, so both revisions use the same saved layout and approach.
const MACHINE_VIEWS := {
	"milling_machine": [Vector3(-0.92,1.64,-1.68), Vector3(-0.07,1.39,0)],
	"drill_press": [Vector3(0.97,1.38,-1.48), Vector3(0,1.24,0)],
	"engine_lathe": [Vector3(1.0,1.44,2.68), Vector3(0,0.93,0)],
	"horizontal_bandsaw": [Vector3(-0.9,1.1,-1.7), Vector3(0,0.65,0)],
	"lockers": [Vector3(0.92,1.15,-2.4), Vector3(0,1.0,0)],
}

func render() -> void:
	var output := OS.get_environment("RD026_CAPTURE")
	check(not output.is_empty(), "Set RD026_CAPTURE to an existing output directory")
	if output.is_empty():
		return
	var camera := Camera3D.new()
	hall.add_child(camera)
	camera.near = 0.035
	camera.fov = 62
	camera.make_current()
	facility.get_node("Otis").hide()
	var items: Dictionary = facility.get_node("InteractionUI").layout_editor.workspace.items
	var captured := {}
	for item: LayoutPlaceholder in items.values():
		if not MACHINE_VIEWS.has(item._type) or captured.has(item._type):
			continue
		var view: Array = MACHINE_VIEWS[item._type]
		camera.global_position = item.to_global(view[0])
		camera.look_at(item.to_global(view[1]))
		await capture(item._type, output)
		captured[item._type] = true
	check(captured.size() == MACHINE_VIEWS.size(), "Every machine view exists in the approved layout")
	var bench: Node3D = facility.equipment_bench
	camera.global_position = bench.to_global(Vector3(1.40,1.25,2.1))
	camera.look_at(bench.to_global(Vector3(0,0.69,0)))
	await capture("equipment-bench", output)
	var motor: Node3D = hall.get_node("WestServiceWall/PumpMotor")
	camera.global_position = motor.to_global(Vector3(-0.91,0.37,1.70))
	camera.look_at(motor.to_global(Vector3(-0.12,0,0)))
	await capture("pump", output)
