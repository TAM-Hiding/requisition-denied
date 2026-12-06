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
	var wrong := data.duplicate(true)
	wrong.mounts.power_module = ""
	check(not WorldMachinery.validate(wrong, entities).is_empty(), "Reject mechanical slot versus entity owner disagreement")
	wrong = data.duplicate(true)
	wrong.panel.bolts[0].elapsed = "1.4"
	check(not WorldMachinery.validate(wrong, entities).is_empty(), "Reject malformed service progress")
	panel.configure(0)
	check(WorldMachinery.restore(facility, data).is_empty(), "Reapply supported machinery state without replacing any component")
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
	check(core.remove().is_empty(), "The loose cover allows the power core to be removed")
	var loose_state := WorldMachinery.capture(facility)
	var loose_entities := WorldEntities.capture(facility)
	check(WorldMachinery.validate(loose_state, loose_entities).is_empty(), "Validate independent loose cover and core with a broken stud")
	var pose := detached.global_transform
	check(WorldMachinery.restore(facility, loose_state).is_empty() and cover_mount.occupant == null and core.occupant == null
		and pose.is_equal_approx(detached.global_transform) and panel.studs[1].visible and panel.studs[1].get_parent() == cover_mount,
		"Loose parts stay at their world transforms and the broken stud stays attached to the generator")
	facility.queue_free()
	await process_frame
	print("RD-019 machinery: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
