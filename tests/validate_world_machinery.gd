extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		push_error(message)

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	for i in 10:
		await physics_frame
	var assembly: MechanicalAssembly = facility.generator.get_node("Assembly")
	var extractor: PlantSwitch = facility.plant[&"extractor"]
	var coolant: PlantSwitch = facility.plant[&"coolant"]
	var generator: PlantSwitch = facility.plant[&"generator"]
	check(generator.commanded and assembly.operational() and not extractor.commanded and not coolant.commanded,
		"Generator follows existing power availability; idle hall motors start off")
	var actor: OtisController = facility.get_node("Otis")
	var heard: Array[StringName] = []
	var audio: FacilitySound = facility.get_node("FacilityAudio")
	audio.cue_started.connect(func(cue: StringName, source: Node3D, voice: AudioStreamPlayer3D) -> void:
		if source in [extractor, coolant, generator, extractor.moving_part, coolant.moving_part, generator.moving_part] and voice.global_position.is_equal_approx(source.global_position):
			heard.append(cue))
	var start_pose := actor.global_transform
	var camera_pose := actor.camera.transform
	actor.set_physics_process(false)
	for control: PlantSwitch in [extractor, coolant, generator]:
		var eye := control.to_global(Vector3(0, 0.06, 0.94))
		actor.global_position += eye - actor.camera.global_position
		actor.camera.look_at(control.to_global(Vector3(0, 0, 0.075)))
		await physics_frame
		var event := InputEventAction.new()
		event.action = &"interact"
		event.pressed = true
		var before := control.commanded
		check(actor.target_hit().get("collider") == control and facility.get_node("InteractionUI").maintenance_input(event)
			and control.commanded != before, "Reach and operate the actual %s switch through an unobstructed ray" % control.machine)
	actor.global_transform = start_pose
	actor.camera.transform = camera_pose
	actor.set_physics_process(true)
	extractor.restore_command(false)
	var still := extractor.moving_part.position
	extractor.toggle_machine()
	extractor._process(0.35)
	var interrupted := extractor.speed
	check(interrupted > 0.0 and interrupted < 1.0 and extractor.moving_part.rotation.z != 0
		and extractor.moving_part.position.is_equal_approx(still), "Visible extractor accelerates around its stationary axle")
	extractor.toggle_machine()
	extractor._process(0.10)
	check(extractor.speed > 0 and extractor.speed < interrupted and extractor.phase == PlantSwitch.Phase.STOPPING,
		"Reversing the switch preserves impeller momentum and coasts down")
	extractor._process(5)
	check(extractor.speed == 0.0 and not extractor.is_processing(), "Stopped extractor sleeps")
	extractor.toggle_machine()
	extractor._process(3)
	if not coolant.commanded:
		coolant.toggle_machine()
	coolant._process(1)
	check(coolant.phase == PlantSwitch.Phase.RUNNING and coolant.moving_part.position.distance_to(coolant.motor_rest) > 0.0001,
		"Mounted pump motor vibrates under load")
	coolant.toggle_machine()
	coolant._process(2)
	check(coolant.moving_part.position == coolant.motor_rest and coolant.phase == PlantSwitch.Phase.OFF, "Stopped pump settles onto its feet")
	if not generator.commanded:
		generator.toggle_machine()
	generator._process(0.5)
	check(generator.commanded and assembly.operational() and generator.moving_part.rotation.z != 0, "Running generator drives its own cooling fan")
	check(heard.has(&"switch") and heard.has(&"motor_start") and heard.has(&"motor_stop") and heard.has(&"generator_start")
		and heard.has(&"extractor") and heard.has(&"coolant"), "Switches and actual motors start their positional cue and loop voices")
	var cover_mount := assembly.mount(&"access_panel")
	var panel := cover_mount.occupant.service_panel
	var gasket: Node3D = facility.generator.get_node("BayGasket")
	var gasket_face: float = facility.generator.to_local(gasket.to_global(Vector3(0, 0, 0.00075))).z
	var back_skin: float = facility.generator.to_local(panel.to_global(Vector3(0, 0, ServicePanel.CREASE.z - ServicePanel.SHEET_THICKNESS))).z
	check(absf(gasket_face - back_skin) < 0.00001, "The actual sheet back seats against the generator bay's perimeter seal")
	var severities := {}
	panel.random.seed = 903
	for i in 64:
		panel.configure(4)
		if panel.initial_bend > 0:
			severities[panel.initial_bend] = true
	check(severities.size() == 4 and severities.has(4) and severities.has(7), "Generated wear covers four through seven consistent strikes")
	panel.configure(3, 7)
	for i in 3:
		panel.strike_corner(panel.flange.to_global(Vector3(-0.037, 0.037, -0.003)))
	var bolt := panel.bolts[1]
	for i in 90:
		bolt.turn(1.0 / 60, 0.0)
	for i in 40:
		bolt.turn(1.0 / 60, 1.0)
	assembly.disabled = true
	facility.test_ram.set_force_index(6)
	facility.test_ram.travel = 0.72
	facility.test_ram.set_drive(StructuralTestRam.Drive.EXTEND)
	var data: Dictionary = JSON.parse_string(JSON.stringify(WorldMachinery.capture(facility), "", true, true))
	var entities := WorldEntities.capture(facility)
	check(WorldMachinery.validate(data, entities).is_empty(), "Mounted machinery validates after a JSON round trip")
	var legacy := data.duplicate(true)
	legacy.erase("plant")
	check(WorldMachinery.validate(legacy, entities).is_empty() and WorldMachinery.restore(facility, legacy).is_empty()
		and not extractor.commanded and not coolant.commanded, "Older format-v1 records load both environmental motors off")
	var wrong := data.duplicate(true)
	wrong.plant.extractor = "off"
	check(not WorldMachinery.validate(wrong, entities).is_empty(), "Reject malformed disconnect position")
	wrong = data.duplicate(true)
	wrong.mounts.power_module = ""
	check(not WorldMachinery.validate(wrong, entities).is_empty(), "Reject mechanical slot versus entity owner disagreement")
	wrong = data.duplicate(true)
	wrong.panel.bolts[0].elapsed = "1.4"
	check(not WorldMachinery.validate(wrong, entities).is_empty(), "Reject malformed service progress")
	panel.configure(0)
	heard.clear()
	check(WorldMachinery.restore(facility, data).is_empty(), "Reapply supported machinery state without replacing any component")
	check(not heard.has(&"motor_start") and not heard.has(&"generator_start") and not heard.has(&"motor_stop"),
		"Restore reconstructs the local motor loop without replaying a transition")
	check(extractor.commanded and extractor.phase == PlantSwitch.Phase.RUNNING and extractor.speed == 1 and not coolant.commanded and not generator.commanded,
		"Saved switch states reconstruct steady machinery operation")
	check(panel.bend == 4 and panel.initial_bend == 7 and panel.bolts[1].condition == ServiceFastener.Condition.SEIZED
		and is_equal_approx(panel.bolts[1].stress, bolt.stress) and is_equal_approx(panel.bolts[1].effort, bolt.effort)
		and is_equal_approx(panel.bolts[1].balance, bolt.balance) and is_equal_approx(panel.bolts[1].drift_phase, bolt.drift_phase),
		"Preserve remaining blows, initial condition and complete interrupted wrench state")
	check(facility.test_ram.force_index == 6 and is_equal_approx(facility.test_ram.face.position.x, 0.72)
		and facility.test_ram.drive == StructuralTestRam.Drive.IDLE and not assembly.operational(),
		"Ram is stopped at its saved stroke and the generator's disable state survives")
	for i in 600:
		panel.bolts[1].turn(1.0 / 60, 1)
	for i in 4:
		panel.strike_corner(panel.flange.to_global(Vector3(-0.037, 0.037, -0.003)))
	panel.take_bolt(0)
	panel.update_geometry()
	var detached := cover_mount.occupant
	check(cover_mount.remove().is_empty(), "A repaired cover with a broken bolt can leave its mount")
	detached.global_position += Vector3(0.8, 0.2, 0.55)
	var core := assembly.mount(&"power_module")
	generator.toggle_machine()
	var module := core.occupant
	check(core.remove().is_empty(), "The loose cover allows the power core to be removed")
	await process_frame
	await process_frame
	check(not assembly.operational() and not generator.commanded, "A removed module drops generator output and fan drive")
	generator.toggle_machine()
	check(assembly.disabled and generator.toggle_machine().contains("power module"), "An isolated generator denies startup without its module")
	var loose_state := WorldMachinery.capture(facility)
	var loose_entities := WorldEntities.capture(facility)
	check(WorldMachinery.validate(loose_state, loose_entities).is_empty(), "Validate independent loose cover and core with a broken stud")
	var pose := detached.global_transform
	check(WorldMachinery.restore(facility, loose_state).is_empty() and cover_mount.occupant == null and core.occupant == null
		and pose.is_equal_approx(detached.global_transform) and panel.studs[1].visible and panel.studs[1].get_parent() == cover_mount,
		"Loose parts stay at their world transforms and the broken stud stays attached to the generator")
	check(core.seed(module), "The working core can be reseated")
	await process_frame
	await process_frame
	check(not generator.commanded and not assembly.operational(), "Reseating an isolated generator leaves the disconnect off")
	generator.toggle_machine()
	check(generator.commanded and assembly.operational(), "Operator can restart after reseating the working module")
	module.integrity = MechanicalComponent.Integrity.BROKEN
	await process_frame
	await process_frame
	check(not generator.commanded, "A broken installed module stops the motor")
	generator.toggle_machine()
	check(generator.toggle_machine().contains("power module"), "A broken installed module denies startup")
	facility.queue_free()
	await process_frame
	print("RD-019 machinery: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
