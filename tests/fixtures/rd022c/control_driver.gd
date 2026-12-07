extends SceneTree
func _initialize() -> void:
	change_scene_to_file("res://scenes/main_menu.tscn")
	root.add_child(preload("res://tests/fixtures/rd022c/control_sequence.gd").new())
