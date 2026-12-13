extends "res://tests/fixtures/visual_comparison.gd"
## Use the same archived world and benchmark loop in both project worktrees.
func measure(label: String) -> void:
	if label == "fabrication":
		var hall: Node3D = facility.get_node("EngineeringTestHall")
		look(hall.to_global(Vector3(0,1.65,3.6)), hall.to_global(Vector3(-1.6,3.5,22.5)), 70)
		await shot("hall")
		await sample_view("hall")
		look(hall.to_global(Vector3(-8.24,4.52,14.7)), hall.to_global(Vector3(-8.67,4.44,10.3)), 83)
		await shot("probe")
	elif label == "physical_search":
		await shot("search")
		await sample_view("search")

func sample_view(label: String) -> void:
	await super.measure(label)
	if summary.scenarios.has(label):
		var row: Dictionary = summary.scenarios[label]
		row.texture_bytes = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
		row.mean_ms = 1000.0 / row.fps
