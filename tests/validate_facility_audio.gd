extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	for frame in 90:
		await physics_frame
		if facility.world_ready:
			break
	check(facility.world_ready,"Facility initialized before sound checks")
	var mixer: FacilitySound = facility.get_node("FacilityAudio")
	var actor: OtisController = facility.get_node("Otis")
	for cue in mixer.definitions:
		var definition: Dictionary = mixer.definitions[cue]
		var different := {}
		for take in int(definition.variants):
			var clip := mixer._stream(cue,take)
			check(clip != null and clip.data.size() == int(definition.frames)*2 and clip.mix_rate == 22050, "Exact PCM window for %s take %d" % [cue,take])
			if clip != null:
				different[hash(clip.data)] = true
				check(clip.loop_end == int(definition.frames) if definition.loop else clip.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Loop bounds " + cue)
		check(different.size() == int(definition.variants),"Distinct audio takes for " + cue)
	var settings := actor.placement.mechanical_settings
	var values := settings.values.duplicate(true)
	values.erase("audio")
	check(settings.apply(values).is_empty() and settings.values.audio == FacilitySound.DEFAULT_LEVELS,"Pre-audio settings migrate to defaults")
	values = settings.values.duplicate(true)
	values.audio.Machinery = 0
	values.audio.Equipment = 42
	check(settings.apply(values).is_empty() and AudioServer.is_bus_mute(AudioServer.get_bus_index("Machinery")), "Zero mutes the machinery bus")
	check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Equipment")),linear_to_db(0.42)), "Equipment gain is independent")
	var path := "user://rd020a-audio-%d.json" % Time.get_ticks_usec()
	var restored := MechanicalInteractionSettings.new()
	check(settings.save_file(path).is_empty() and restored.load_file(path).is_empty() and restored.values.audio == values.audio,"All channel levels round-trip")
	DirAccess.remove_absolute(path)
	values.audio.Master = -1
	check(not settings.apply(values).is_empty() and settings.values.audio.Master == 100,"Invalid volume preserves operator settings")
	settings.reset()
	var point := actor.global_position + Vector3.RIGHT
	check(FacilitySound.play(actor,&"hammer_sheet",0.82,point),"Play actual sheet impact")
	check(not FacilitySound.play(actor,&"hammer_sheet",0.82,point),"Contact cooldown prevents immediate repeats")
	var voice := mixer.get_node_or_null("hammer_sheet") as AudioStreamPlayer3D
	check(voice != null and voice.bus == &"Equipment" and voice.global_position.is_equal_approx(point),"Impact emitter at world contact point")
	var point_b := Vector3(2,1,13)
	check(mixer._room_loss(point_b) < mixer._room_loss(actor.global_position),"Inter-room acoustic loss")
	facility.free()
	await process_frame
	print("RD-020A sound banks and mixer: %d checks, %d failures" % [checks,failures])
	quit(int(failures > 0))
