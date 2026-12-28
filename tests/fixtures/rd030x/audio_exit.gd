extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var voice := AudioStreamPlayer3D.new()
	voice.stream = load("res://data/audio/vent_bed.wav").duplicate()
	world.add_child(voice)
	voice.play()
	for i in 5:
		await physics_frame
	if not voice.has_stream_playback():
		push_error("Missing playback")
		quit(1)
		return
	print("playback=", voice.get_stream_playback().get_instance_id(), " wav=", voice.stream.get_instance_id())
	if "--early" in OS.get_cmdline_user_args():
		world.queue_free()
		await process_frame
	else:
		await preload("res://tests/fixtures/rd030x/retire.gd").unload(self, world)
	quit()
