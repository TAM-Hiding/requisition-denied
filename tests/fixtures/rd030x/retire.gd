extends RefCounted
## Observe mixer-owned playbacks without extending their lifetime. Only the
## fixture calls this, once it has completed all gameplay checks on its scene.
static func _playing(scene: Node) -> Array[WeakRef]:
	var refs: Array[WeakRef] = []
	for voice: AudioStreamPlayer3D in scene.find_children("*", "AudioStreamPlayer3D", true, false):
		if voice.has_stream_playback():
			refs.append(weakref(voice.get_stream_playback()))
	return refs

static func unload(tree: SceneTree, scene: Node) -> void:
	var refs := _playing(scene)
	var started := Time.get_ticks_msec()
	scene.queue_free()
	await tree.process_frame
	var pending := refs.size()
	while is_instance_valid(scene) or refs.any(func(ref: WeakRef) -> bool: return ref.get_ref() != null):
		if Time.get_ticks_msec() - started >= 1500:
			push_error("Test teardown timeout: scene=%s, retained playback count=%d" % [
				is_instance_valid(scene), refs.filter(func(ref: WeakRef) -> bool: return ref.get_ref() != null).size()])
			return
		# Fixed FPS can advance thousands of empty frames between real mixer ticks.
		OS.delay_msec(1)
		await tree.process_frame
	print("Unloaded test scene · %d playbacks retired in %d ms" % [pending, Time.get_ticks_msec() - started])
