extends SceneTree
## Record the game's rendered stereo Master bus in real time. Keep each WAV
## unnormalised so level, distance, panning and silence can be compared.
var facility: Node
var actor: OtisController
var listener := AudioListener3D.new()
var recorder := AudioEffectRecord.new()
var evidence := {}
var events: Array = []
var output := ""

func _initialize() -> void:
	main.call_deferred()

func delay(seconds: float) -> void:
	await create_timer(seconds).timeout

func begin() -> void:
	events = []
	recorder.set_recording_active(true)

func finish(label: String) -> void:
	recorder.set_recording_active(false)
	var wave := recorder.get_recording()
	if wave == null or wave.save_to_wav(output.path_join(label + ".wav")) != OK:
		push_error("Mixer capture failed: " + label)
	evidence[label] = events.duplicate(true)

func viewpoint(target: Node3D, offset: Vector3) -> void:
	listener.global_position = target.global_position + offset
	listener.global_basis = Basis.IDENTITY

func record_steady(label: String, target: Node3D, offset: Vector3) -> void:
	viewpoint(target, offset)
	await delay(0.4)
	begin()
	await delay(1.25)
	finish(label)

func walk(at: Vector3, yaw: float, label: String) -> void:
	actor.global_position = at
	actor.rotation.y = yaw
	actor.velocity = Vector3.ZERO
	actor.camera.rotation = Vector3.ZERO
	await delay(0.24)
	begin()
	Input.action_press("move_forward")
	await delay(1.35)
	Input.action_release("move_forward")
	await delay(0.25)
	finish(label)

func hammer(label: String, point: Variant = null) -> void:
	if point is Vector3:
		actor.camera.look_at(point)
	else:
		actor.camera.rotation.x = -1.50
	await delay(0.20)
	begin()
	for i in 3:
		var hit := actor.target_hit(false)
		actor.equipment.presentation.start_hammer(hit)
		await delay(0.65)
	finish(label)

func main() -> void:
	output = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	var candidate := WorldPersistence.load_candidate("res://tests/fixtures/rd019-world-v1.json")
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.pending_world = candidate.data
	root.add_child(facility)
	current_scene = facility
	await facility.world_restored
	actor = facility.get_node("Otis")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	root.audio_listener_enable_3d = true
	facility.add_child(listener)
	# Follow the actual player camera for walking and equipment. The isolated
	# machinery trials deliberately place this listener at measured offsets.
	listener.reparent(actor.camera, false)
	listener.make_current()
	AudioServer.add_bus_effect(0, recorder)
	facility.get_node("FacilityAudio").cue_started.connect(func(cue, source, voice):
		events.append([str(cue), str(source.get_path()), str(voice.global_position)]))
	var hall: Node3D = facility.get_node("EngineeringTestHall")
	var shop := actor.equipment.workshop
	await delay(0.5)
	begin()
	for key in [1, 2, 1, 8]:
		print("Equip ",key,": ",shop.choose(key))
		await delay(0.55)
	finish("equipment")

	var bench: WorkshopEquipmentBench = facility.equipment_bench
	var hammer_body: InteractableObject = bench.registry[bench.HAMMER]
	shop.choose(1)
	# The historical fixture has its hammer inside a detached pouch.
	hammer_body.storage_owner.commit_remove(hammer_body)
	actor.equipment.equip_from_storage(hammer_body)
	var panel: MechanicalComponent = facility.generator.get_node("Assembly").mount(&"access_panel").occupant
	var target := panel.to_global(Vector3(0, 0, 0.05))
	actor.global_position = Vector3(target.x, 0.03, target.z + 1.0)
	actor.rotation = Vector3.ZERO
	await delay(0.3)
	await hammer("hammer-sheet", target)
	await walk(hall.to_global(Vector3(-1.5, 0.05, 12)), 0.0, "walk-concrete")
	await hammer("hammer-concrete")
	await walk(hall.to_global(Vector3(-1.8, hall.deck_height + 0.03, hall.depth - 1.2)), PI / 2, "walk-steel")
	await hammer("hammer-steel")
	await walk(hall.to_global(Vector3(hall.stair_x, 0.12, hall.stair_start - 0.18)), PI, "walk-grate")
	listener.reparent(facility)
	var settings := actor.placement.mechanical_settings
	var options := settings.values.duplicate(true)
	var machinery := AudioServer.get_bus_index(&"Machinery")
	for index in range(1, AudioServer.bus_count):
		if index != machinery:
			options.audio[AudioServer.get_bus_name(index)] = 0
	settings.apply(options)
	var gen: Node = facility.plant[&"generator"]
	if gen.commanded:
		gen.toggle_machine()
	await delay(4.3)
	for id in [&"extractor", &"coolant", &"generator"]:
		var machine: Node = facility.plant[id]
		var motor: Node3D = machine.moving_part
		viewpoint(motor, Vector3(0, 0, 1.5))
		begin()
		machine.toggle_machine()
		await delay(3.0)
		machine.toggle_machine()
		await delay(4.4)
		finish(str(id) + "-cycle")
	var pump: Node = facility.plant[&"coolant"]
	pump.toggle_machine()
	await delay(1.2)

	for offset in [1.0, 8.0, 24.0]:
		await record_steady("pump-%02dm"%int(offset), pump.moving_part, Vector3(0,0,offset))
	var original_position := actor.global_position
	actor.global_position = Vector3(0,0.02,-4.1)
	await record_steady("pump-adjacent-room", pump.moving_part, Vector3.BACK)
	actor.global_position = original_position
	for x in [-2,2]:
		await record_steady("pump-side-%d"%x, pump.moving_part, Vector3(x,0,1))
	options.audio.Machinery = 25
	settings.apply(options)
	await record_steady("pump-minus12", pump.moving_part, Vector3.BACK)
	options.audio.Machinery = 0
	settings.apply(options)
	await record_steady("pump-muted", pump.moving_part, Vector3.BACK)
	options.audio.Machinery = 100
	settings.apply(options)
	pump.toggle_machine()
	await delay(2.0)
	await record_steady("pump-off", pump.moving_part, Vector3.BACK)
	var report := FileAccess.open(output.path_join("events.json"), FileAccess.WRITE)
	report.store_string(JSON.stringify(evidence,"\t"))
	report.close()
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	facility.free()
	await process_frame
	quit()
