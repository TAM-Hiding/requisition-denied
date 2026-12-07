class_name PlantSwitch
extends StaticBody3D
## The maintained disconnect commands the motor. Speed belongs to the impeller,
## independently of the lever, so reversing a command preserves its momentum.
enum Phase { OFF, STARTING, RUNNING, STOPPING }
const TITLES := {&"extractor": "Air extractor", &"coolant": "Coolant pump", &"generator": "Auxiliary generator"}
const EQUIPMENT_IDS := {&"extractor": "EX-2", &"coolant": "P-2", &"generator": "AUX-01"}
const PHASE_NAMES := ["off", "starting", "running", "coasting down"]
var machine: StringName
var commanded := false
var speed := 0.0
var phase := Phase.OFF
var moving_part: Node3D
var lever := Node3D.new()
var grip := Node3D.new()
var lamp := MeshInstance3D.new()
var facility: Node
var assembly: MechanicalAssembly
var motor_rest := Vector3.ZERO
var motor_angle := 0.0
var last_loop_amount := -1.0

static func connect_machines(facility: Node) -> void:
	var hall := facility.get_node("EngineeringTestHall")
	var west := hall.get_node("WestServiceWall")
	var rear := hall.get_node("RearVentilationExchange")
	var disconnects := [west.get_node("Disconnect"), rear.get_node("Disconnect"), facility.get_node("ChamberDistribution/Disconnect")]
	for control: PlantSwitch in disconnects:
		facility.plant[control.machine] = control
		control.facility = facility
		match control.machine:
			&"extractor":
				control.moving_part = rear.get_node("ExtractorRotor")
				var contact := preload("res://scripts/mechanics/extractor_contact.gd").new()
				contact.configure(control, control.moving_part.get_meta(&"rotor_radius"))
			&"coolant":
				control.moving_part = west.get_node("PumpMotor")
			&"generator":
				control.moving_part = facility.generator.get_node("CoolingFan")
				control.assembly = facility.generator.get_node("Assembly")
				var core := control.assembly.mount(&"power_module")
				# Coalesce mount and integrity changes before deriving operating state.
				core.occupancy_changed.connect(control.refresh_generator, CONNECT_DEFERRED)
				core.occupant.integrity_changed.connect(control.refresh_generator, CONNECT_DEFERRED)
				facility.generator.integrity_changed.connect(control.refresh_generator, CONNECT_DEFERRED)
				control.assembly.enable_changed.connect(control.refresh_generator, CONNECT_DEFERRED)
		control.motor_rest = control.moving_part.position
		# The candidate Facility is built before its save has been reapplied.
		control.restore_command(control.assembly != null and control.assembly.operational() and facility.pending_world.is_empty())

func build(kind: StringName) -> void:
	machine = kind
	set_meta(&"no_fasteners", true)
	collision_layer = 1
	collision_mask = 0
	var hit := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.31, 0.37, 0.16)
	hit.shape = box
	hit.position.z = 0.062
	add_child(hit)
	var skin := MachineSkin.new()
	skin.casting(Vector3.ZERO, Vector3(0.29, 0.35, 0.037), &"graphite", 0.015)
	skin.casting(Vector3(0, -0.005, 0.026), Vector3(0.12, 0.22, 0.027), &"cast", 0.009)
	skin.fit(self, "Backplate", "disconnect_plate")
	add_child(lever)
	lever.position = Vector3(0, -0.015, 0.060)
	skin = MachineSkin.new()
	skin.casting(Vector3(0, 0.048, 0.0), Vector3(0.043, 0.108, 0.047), &"red", 0.008)
	skin.fit(lever, "Arm", "disconnect_arm")
	grip.name = "GripSocket"
	lever.add_child(grip)
	grip.position.y = 0.103
	skin = MachineSkin.new()
	skin.casting(Vector3(0, 0, -0.041), Vector3(0.038, 0.038, 0.088), &"red", 0.007)
	skin.casting(Vector3(0, 0, -0.085), Vector3(0.115, 0.039, 0.040), &"red", 0.007)
	skin.fit(grip, "Handle", "disconnect_grip")
	var lens := BoxMesh.new()
	lens.size = Vector3(0.048, 0.025, 0.013)
	lamp.mesh = lens
	lamp.position = Vector3(-0.094, 0.120, 0.025)
	add_child(lamp)
	GeneratorSkin.plate_text(self, EQUIPMENT_IDS[machine], Vector3(-0.026, -0.137, 0.021), 0.00081, 26, Color.IVORY)
	GeneratorSkin.plate_text(self, "I", Vector3(0.095, 0.088, 0.021), 0.0012, 28, Color.IVORY)
	GeneratorSkin.plate_text(self, "O", Vector3(0.095, -0.098, 0.021), 0.0012, 28, Color.IVORY)
	set_process(false)

func status_text() -> String:
	if assembly and not commanded and not assembly.disabled:
		return "%s · no output (disconnect on)" % TITLES[machine]
	return "%s · %s" % [TITLES[machine], PHASE_NAMES[phase]]

func toggle_machine() -> String:
	FacilitySound.play(self, &"switch")
	if assembly:
		if assembly.disabled:
			var core := assembly.mount(&"power_module").occupant
			if not is_instance_valid(core) or core.integrity == MechanicalComponent.Integrity.BROKEN:
				FacilitySound.play(self, &"denied")
				return "Generator unavailable · Fit a working power module."
			if (assembly.get_parent() as MechanicalComponent).integrity == MechanicalComponent.Integrity.BROKEN:
				FacilitySound.play(self, &"denied")
				return "Generator unavailable · Housing damaged."
		assembly.disabled = not assembly.disabled
		refresh_generator()
		show_command()
	else:
		change_command(not commanded)
	return status_text()

func refresh_generator() -> void:
	if not is_instance_valid(assembly) or not facility.world_ready:
		return
	change_command(assembly.operational())
	show_command()

func change_command(value: bool) -> void:
	if commanded == value:
		return
	commanded = value
	phase = Phase.STARTING if commanded else Phase.STOPPING
	show_command()
	FacilitySound.play(moving_part, (&"generator_start" if assembly else &"motor_start") if commanded else &"motor_stop")
	set_process(true)

func restore_command(value: bool) -> void:
	commanded = value
	speed = 1.0 if commanded else 0.0
	phase = Phase.RUNNING if commanded else Phase.OFF
	show_command()
	moving_part.position = motor_rest
	last_loop_amount = -1.0
	update_loop()
	set_process(commanded)

func show_command() -> void:
	var handle_on := not assembly.disabled if assembly else commanded
	lever.rotation.x = -0.54 if handle_on else 2.24
	grip.basis = lever.basis.inverse() * Basis(Vector3.UP, PI)
	lamp.material_override = FacilityPalette.get_surface("cool_lamp" if commanded else "plastic")

func update_loop() -> void:
	if not facility.world_ready:
		return
	if speed == last_loop_amount or (speed > 0.0 and speed < 1.0 and absf(speed - last_loop_amount) < 0.035):
		return
	FacilitySound.loop(moving_part, machine, speed)
	last_loop_amount = speed

func _process(delta: float) -> void:
	var target := 1.0 if commanded else 0.0
	var seconds := 2.4 if commanded else 4.0
	if machine == &"coolant":
		seconds = 0.9 if commanded else 1.4
	speed = move_toward(speed, target, delta / seconds)
	var angular_rate := 13.0 if machine == &"extractor" else 27.0
	motor_angle = fmod(motor_angle + angular_rate * speed * delta, TAU)
	if machine == &"coolant":
		moving_part.position = motor_rest + Vector3(0, sin(motor_angle) * 0.004, cos(motor_angle) * 0.002) * speed
	else:
		moving_part.rotation.z = motor_angle
	update_loop()
	if speed == target:
		phase = Phase.RUNNING if commanded else Phase.OFF
		set_process(commanded)
