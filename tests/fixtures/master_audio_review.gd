extends SceneTree
## Godot Movie Maker records the post-Master stereo output, including its fader.
## Run with --write-movie output.avi --fixed-fps 30.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	var scene_settings: MechanicalInteractionSettings = facility.get_node("Otis").placement.mechanical_settings
	var settings := scene_settings.values.duplicate(true)
	for bus: String in FacilitySound.CATEGORIES:
		settings.audio[bus] = 100 if bus in ["Master", "Machinery"] else 0
	scene_settings.apply(settings)
	var motor: Node3D = facility.plant[&"coolant"].moving_part
	var listener := AudioListener3D.new()
	motor.add_child(listener)
	listener.position = Vector3.BACK
	listener.make_current()
	facility.plant[&"generator"].toggle_machine()
	facility.plant[&"coolant"].toggle_machine()
	for level in [100,25,0,100]:
		settings.audio.Master = level
		scene_settings.apply(settings)
		print("Master ",level," frame ",Engine.get_process_frames())
		for frame in 90:
			await process_frame
	facility.free()
	await process_frame
	quit()
