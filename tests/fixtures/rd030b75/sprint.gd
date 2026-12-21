extends "res://tests/fixtures/rd030b75/drive.gd"

func build_plan(source: ScrapSupply) -> Array[Dictionary]:
	return Bay.sprint_layout(source)

func delivery_headings() -> Array:
	# Face into the 13 m clear aisle for the three-second hold.
	# The ordinary route meets the slab seam and then parked Otis.
	return [PI] if label=="sustained" else [0.0]
