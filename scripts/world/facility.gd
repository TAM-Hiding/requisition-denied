extends Node3D
## Primitive-only room. Collision follows the same dimensions as presentation.
const PLATE_CENTER := Vector3(2.7, 0, 1.4)
const PLATE_WIDTH := 2.1
var welder: WelderCart
var fusion := FusionTool.new()
var optics: OemOptics
var robotics: RoboticsService
var machines: MachineNetwork
var vehicle_drive: VehicleDrive
var vehicle_operation: VehicleOperation
var cleared_bench := true
var fastening: FasteningSystem
var bolt_tool: FasteningTool
var test_ram: StructuralTestRam
var plant: Dictionary[StringName, PlantSwitch] = {}
var generator: MechanicalComponent
var load_plate: PhysicalLoadSensor
var barrier: PoweredBarrier
var barrier_control: BarrierController
var administration: AdministrativeSession
var terminal_session: TerminalInteraction
var ram_session: TerminalInteraction
var scrap_session: TerminalInteraction
var robotics_session: TerminalInteraction
var robotics_kiosk: InteractableObject
var scrap_supply: ScrapSupply
var overhead_crane: BridgeCrane
var crane_remote: CraneRemote
var equipment_bench: WorkshopEquipmentBench
signal activity(kind: String, point: Vector3)
var aurora: AuroraProbe
var enter_at_hall := false
signal world_restored(issue: String)
var world_ready := false
var world_save_path := WorldPersistence.PATH
var recovery := WorldRecovery.new()
var pending_world := {}
var preserve_recovery_copy := false
var last_world_report := ""
var resume_equipment_checkpoint := false
var equipment_checkpoint_path := EquipmentCheckpoint.PATH
var _barrier_was_blocked := false


## A null seed uses new manufacturing variance on every Facility instance.
var chassis_seed: Variant = null
@export var load_approved_layout := true

var rooms: Array[FacilityRoom] = []

func location_at(point: Vector3) -> FacilityRoom:
	for room in rooms:
		if room.contains_point(point):
			return room
	return null

func register_room(title: String, id: String, parent: Node3D, region: AABB,
		extensions: Array[AABB] = []) -> void:
	var room := FacilityRoom.new()
	room.title = title
	room.room_id = id
	room.bounds = region
	room.extensions = extensions
	parent.add_child(room)
	rooms.append(room)

func _ready() -> void:
	var hall := $EngineeringTestHall
	register_room("SYSTEMS TEST CHAMBER", "RD-001", self, AABB(Vector3(-6.2, -0.1, -6.2), Vector3(12.4, 4.2, 12.4)))
	register_room("ENGINEERING TEST HALL", "ENG-02", hall,
		AABB(Vector3(-hall.width / 2.0, -0.1, 0), Vector3(hall.width, hall.ceiling_height + 0.1, hall.depth)),
		hall.storage_bounds)
	$Otis.chassis = AndroidChassis.generate(randi() if chassis_seed == null else int(chassis_seed), true)
	var floor_mat := FacilityPalette.architecture("slate")
	var wall_mat := FacilityPalette.architecture("concrete_light")
	var dark := FacilityPalette.get_surface("graphite")
	var amber := FacilityPalette.get_surface("yellow")
	var glow := FacilityPalette.get_surface("cool_lamp")
	var floor := box(self, "Floor", Vector3(12.4, 0.3, 12.4), Vector3(0, -0.15, 0), floor_mat, true)
	box(self, "Ceiling", Vector3(12.4, 0.3, 12.4), Vector3(0, 4.15, 0), FacilityPalette.architecture("graphite"), true)
	box(self, "NorthWall", Vector3(12.4, 4, 0.2), Vector3(0, 2, -6.1), wall_mat, true)
	build_hall_opening(wall_mat, dark)
	box(self, "WestWall", Vector3(0.2, 4, 12), Vector3(-6.1, 2, 0), wall_mat, true)
	box(self, "EastWall", Vector3(0.2, 4, 12), Vector3(6.1, 2, 0), wall_mat, true)
	for x in [-5.9, 5.9]:
		box(self, "WallStripe", Vector3(0.025, 0.13, 12), Vector3(x, 1.0, 0), amber)
	for x in [-4, 0, 4]:
		box(self, "FloorSeam", Vector3(0.025, 0.005, 12), Vector3(x, 0.003, 0), dark)
	for z in [-4, 0, 4]:
		box(self, "FloorSeam", Vector3(12, 0.005, 0.025), Vector3(0, 0.003, z), dark)
	for x in [-3.0, 3.0]:
		for z in [-3.0, 3.0]:
			box(self, "LightHousing", Vector3(2, 0.12, 0.55), Vector3(x, 3.91, z), dark)
			box(self, "LightStrip", Vector3(1.8, 0.03, 0.4), Vector3(x, 3.83, z), glow)
			var light := SpotLight3D.new()
			light.name = "ChamberLamp"
			light.position = Vector3(x, 3.79, z)
			light.rotation.x = -PI / 2
			light.light_color = Color("c4e2e9")
			light.light_energy = 1.5
			light.spot_range = 8
			light.spot_angle = 76
			light.spot_attenuation = 0.55
			add_child(light, true)
	var crate := make_object("crate", Vector3(-2.5, 0.65, -0.5), Vector3(1.3, 1.3, 1.3), material(Color("986a43")))
	for y in [-0.48, 0.48]:
		box(crate, "CrateBand", Vector3(1.34 if y > 0 else 1.01, 0.1, 1.34), Vector3(0, y, 0), dark)
	build_machinery(floor as StaticBody3D, dark, amber)
	var wrench := make_object("wrench", Vector3(1.0, 0.043, -1.25), Vector3(0.11, 0.08, 0.35), dark)
	wrench.get_node("Model").queue_free()
	var steel := FacilityPalette.get_surface("machined")
	box(wrench, "Handle", Vector3(0.045, 0.04, 0.25), Vector3(0, 0, 0.035), steel)
	box(wrench, "JawLeft", Vector3(0.035, 0.05, 0.11), Vector3(-0.0375, 0, -0.11), steel)
	box(wrench, "JawRight", Vector3(0.035, 0.05, 0.11), Vector3(0.0375, 0, -0.11), steel)
	box(wrench, "JawBridge", Vector3(0.11, 0.05, 0.035), Vector3(0, 0, -0.05), steel)
	administration = AdministrativeSession.new()
	add_child(administration)
	var terminal := TerminalWorkstation.new()
	terminal.name = "Terminal"
	terminal.definition = preload("res://data/objects/terminal.tres")
	terminal.position = Vector3(0, 1.6, -5.8)
	add_child(terminal)
	terminal_session = TerminalInteraction.new()
	terminal_session.name = "TerminalInteraction"
	add_child(terminal_session)
	terminal_session.configure($Otis, terminal, administration, terminal.screen, terminal.view_anchor, terminal.display)
	terminal_session.active_changed.connect($InteractionUI.set_terminal_active)
	label_at(crate, "STORAGE\n001", Vector3(0, 0, 0.66), 26)
	build_load_station(floor as StaticBody3D, dark, amber, steel)
	build_fastening_station(crate, dark, amber, steel)
	build_scrap_rack(dark, amber, steel)
	install_overhead_crane(dark, amber, steel)
	equipment_bench = WorkshopEquipmentBench.new()
	equipment_bench.name = "EquipmentBench"
	set_service_bench_clearance(pending_world.is_empty() or pending_world.get("environment", {}).get("cleared_bench", false))
	$EngineeringTestHall.add_child(equipment_bench)
	equipment_bench.build(self)
	equipment_bench.register_item(wrench)
	equipment_bench.register_item(bolt_tool)
	if enter_at_hall:
		$Otis.position = $EngineeringTestHall.position + equipment_bench.position + Vector3(0, 0.06, 2.15)
	aurora = AuroraProbe.new()
	aurora.name = "Aurora"
	aurora.position = equipment_bench.global_position + Vector3(0.95, 1.66, 0.92)
	add_child(aurora)
	aurora.transmission.connect($InteractionUI.show_transmission)
	var sound := FacilitySound.new()
	sound.name = "FacilityAudio"
	add_child(sound)
	IndustrialScenery.install(self)
	PlantSwitch.connect_machines(self)
	FacilityLighting.install(self)
	machines = MachineNetwork.new(self)
	vehicle_drive = VehicleDrive.new()
	vehicle_drive.name = "VehicleDrive"
	add_child(vehicle_drive)
	vehicle_drive.configure(self)
	vehicle_operation = VehicleOperation.new()
	vehicle_operation.name = "VehicleOperation"
	add_child(vehicle_operation)
	vehicle_operation.configure(self)
	machines.capability_providers.append(vehicle_drive.describe_drive)
	machines.owner_for = vehicle_operation.control_owner
	optics = OemOptics.new()
	add_child(optics)
	optics.configure(self)
	robotics = RoboticsService.new()
	add_child(robotics)
	robotics.configure(self)
	machines.capability_providers.append(robotics.describe)
	welder = WelderCart.new()
	welder.name = "LF-01"
	welder.position = Vector3(-4.55, .008, 14.05)
	$EngineeringTestHall.add_child(welder)
	fusion.configure(self)
	WorldEntities.register_authored(self)
	recovery.name = "WorldRecovery"
	add_child(recovery)
	if load_approved_layout or resume_equipment_checkpoint or not pending_world.is_empty():
		finish_initialization.call_deferred()
	else:
		world_ready = true

func set_service_bench_clearance(enabled: bool) -> void:
	cleared_bench = enabled
	equipment_bench.position = Vector3(-6.35 if enabled else -6.85, 0, 13.5)

func finish_initialization() -> void:
	if load_approved_layout:
		await install_approved_layout()
	var issue := ""
	if not pending_world.is_empty():
		var started := Time.get_ticks_msec()
		issue = WorldPersistence.restore(self, pending_world)
		if issue.is_empty():
			last_world_report = "FACILITY STATE RESTORED\n" + WorldPersistence.diagnostics(pending_world, Time.get_ticks_msec() - started, world_save_path)
			var notes: Array = get_meta(&"world_restore_notes", [])
			if not notes.is_empty():
				last_world_report += "\n" + "\n".join(notes)
			$InteractionUI.show_feedback(last_world_report)
		pending_world = {}
	elif resume_equipment_checkpoint:
		issue = equipment_bench.resume(equipment_checkpoint_path)
		if issue.is_empty():
			$InteractionUI.show_feedback("Legacy equipment restored in a fresh Facility. Save the world at the administrative terminal.")
	world_ready = issue.is_empty()
	world_restored.emit(issue)

func world_status() -> String:
	var report := "FACILITY CHECKPOINT\n" + WorldPersistence.describe(WorldPersistence.load_candidate(world_save_path))
	var backup := WorldPersistence.load_candidate(world_save_path + ".bak")
	if backup.ok:
		report += "\nPrevious checkpoint · " + WorldPersistence.describe(backup)
	if not recovery.status.is_empty():
		report += "\nDevelopment recovery · " + recovery.status
	if not last_world_report.is_empty():
		report += "\n\n" + last_world_report
	return report

func save_world() -> String:
	var result := WorldPersistence.save(self, world_save_path)
	if result.ok:
		preserve_recovery_copy = false
		last_world_report = "FACILITY STATE SAVED\n" + WorldPersistence.describe(result) + "\n" + WorldPersistence.diagnostics(result.data, result.ms, world_save_path)
		if not result.warning.is_empty():
			last_world_report += "\n" + result.warning
	else:
		last_world_report = "SAVE DENIED · " + String(result.error)
		if WorldPersistence.load_candidate(world_save_path).ok or WorldPersistence.load_candidate(world_save_path + ".bak").ok:
			last_world_report += "\nPREVIOUS CHECKPOINT PRESERVED"
	return last_world_report

func install_overhead_crane(dark: Material, amber: Material, steel: Material) -> void:
	var hall: Node3D = $EngineeringTestHall
	overhead_crane = BridgeCrane.new()
	overhead_crane.name = "OverheadCrane"
	overhead_crane.fastening_system = fastening
	hall.add_child(overhead_crane)
	overhead_crane.configure(hall)
	var feedback := CraneEndstopFeedback.new()
	feedback.name = "EndstopFeedback"
	overhead_crane.add_child(feedback)
	feedback.configure(overhead_crane, $Otis)
	overhead_crane.rig_disconnected.connect($InteractionUI.show_feedback)

	var cradle := Node3D.new()
	cradle.name = "CraneRemoteCradle"
	cradle.position = Vector3(-2.25, 0.0, 0.58)
	hall.add_child(cradle)
	box(cradle, "Foot", Vector3(0.38, 0.07, 0.34), Vector3.UP * 0.035, dark, true)
	box(cradle, "Post", Vector3(0.14, 0.92, 0.16), Vector3.UP * 0.49, steel, true)
	box(cradle, "Tray", Vector3(0.46, 0.08, 0.36), Vector3.UP * 0.985, dark, true)
	box(cradle, "TrayEdge", Vector3(0.44, 0.031, 0.013), Vector3(0.0, 0.962, 0.182), amber)
	var plate := Label3D.new()
	plate.text = "OC-01 / REMOTE"
	plate.position = Vector3(0, 1.008, 0.191)
	plate.font_size = 26
	plate.pixel_size = 0.00115
	plate.outline_size = 0
	plate.modulate = Color("e4d3a6")
	cradle.add_child(plate)

	crane_remote = CraneRemote.new()
	crane_remote.name = "CraneRemote"
	crane_remote.crane = overhead_crane
	crane_remote.position = cradle.position + Vector3.UP * 1.10
	hall.add_child(crane_remote)

func install_approved_layout() -> void:
	# Advance physics before validating the authored layout against the shell.
	await get_tree().physics_frame
	var approved := LayoutReference.approved()
	if not approved.ok:
		push_error(approved.error)
		return
	var issue: String = $InteractionUI.layout_editor.workspace.replace_all(approved.records)
	if not issue.is_empty():
		push_error("Approved Engineering Test Hall layout: " + issue)
		return
	var locker: LayoutPlaceholder = $InteractionUI.layout_editor.workspace.items.get("99067a5f1e59612450e2360676c29aec")
	if locker != null:
		var shelf := locker.to_global(Vector3(-0.25, 0.402, 0.0) * locker._base_size)
		var other_shelf := locker.to_global(Vector3(0.25, 0.402, 0.0) * locker._base_size)
		var crate := equipment_bench.make_search_box(self, &"RD017-CRATE", "Storage crate", &"crate",
			Vector3(0.36, 0.18, 0.24), equipment_bench.to_local(other_shelf + Vector3.UP * 0.11), "EMPTY / RETURNS")
		crate.global_basis = locker.global_basis
		var box := equipment_bench.make_search_box(self, &"RD017-TOOLS", "Service toolbox", &"toolbox",
			Vector3(0.33, 0.13, 0.18), equipment_bench.to_local(shelf + Vector3.UP * 0.085), "SERVICE / 17")
		box.global_basis = locker.global_basis
		equipment_bench.make_search_item(self, box.storage, &"RD017-SHIMS", "Spare shim pack", Vector3(0.09, 0.022, 0.06), material(Color("#ad9157")))

	WorldEntities.register_authored(self)

func build_hall_opening(wall_mat: Material, frame: Material) -> void:
	const CLEAR_HALF_WIDTH := 0.90
	const CLEAR_HEIGHT := 2.45
	const TRIM := 0.075
	var side_width := 6.2 - CLEAR_HALF_WIDTH
	for side in [-1.0, 1.0]:
		box(self, "SouthWallWest" if side < 0 else "SouthWallEast", Vector3(side_width, 4, 0.2),
			Vector3(side * (CLEAR_HALF_WIDTH + side_width / 2), 2, 6.1), wall_mat, true)
	var lintel_height := 4.0 - CLEAR_HEIGHT
	box(self, "HallDoorLintel", Vector3(2 * CLEAR_HALF_WIDTH, lintel_height, 0.2),
		Vector3(0, CLEAR_HEIGHT + lintel_height / 2, 6.1), wall_mat, true)
	PersonnelFrame.build(self, Vector3(0, 0, 6.1), 2.0*CLEAR_HALF_WIDTH, CLEAR_HEIGHT, TRIM, 0.27, frame, "HallDoor")

func build_machinery(floor: StaticBody3D, dark: Material, amber: Material) -> void:
	var foundation := MechanicalAssembly.new()
	foundation.name = "FacilityMounts"
	floor.add_child(foundation)
	var anchors := mount_spec(&"floor_anchors", Vector3(2.7, 0.95, -2.5), &"industrial_base", 2000.0)
	anchors.removable = false
	anchors.release_offset = Vector3.UP * 0.025
	var floor_mount := foundation.add_mount(anchors)
	var housing := load("res://data/objects/generator.tres") as ObjectDefinition
	generator = mechanical_part(housing, &"industrial_base", Vector3(2, 1.6, 1.2), material(Color("54756a")))
	generator.name = "Generator"
	floor_mount.seed(generator)
	var assembly := MechanicalAssembly.new()
	assembly.name = "Assembly"
	assembly.power_source = PowerSourceDefinition.new()
	assembly.power_source.stage = PowerSourceDefinition.Stage.INDUSTRIAL
	generator.add_child(assembly)
	var seal := material(Color("#363c3b"))
	# The service bay projects from the housing face so its empty volume is usable.
	for x in [0.10, 0.92]:
		box(generator, "BayRail", Vector3(0.045, 0.85, 0.39), Vector3(x, 0.04, 0.81), dark, true)
		box(generator, "BayGasket", Vector3(0.045, 0.85, 0.0015), Vector3(x, 0.04, 1.00575), seal)
	for y in [-0.36, 0.44]:
		box(generator, "BayRail", Vector3(0.78, 0.045, 0.39), Vector3(0.51, y, 0.81), dark, true)
		box(generator, "BayGasket", Vector3(0.78, 0.045, 0.0015), Vector3(0.51, y, 1.00575), seal)
	# Back skin is +34 mm from the cover datum. It seats on the gasket
	# while the existing placement sweep clears the rigid rail face.
	var cover_spec := mount_spec(&"access_panel", Vector3(0.51, 0.04, 0.9725), &"aux_cover", 150.0)
	var core_spec := mount_spec(&"power_module", Vector3(0.51, 0.04, 0.83), &"aux_power", 500.0)
	core_spec.requires_vacant = [&"access_panel"]
	core_spec.approach_distance = 0.18
	core_spec.required_for_operation = true
	core_spec.release_offset = Vector3(0, 0, 0.38)
	var core := mechanical_part(part_definition(&"RD-GEN-CORE", "Power module", 12.0),
		&"aux_power", Vector3(0.48, 0.49, 0.32), amber)
	core.profile.functional_properties = {&"role": &"power_conversion"}
	var module_mount := assembly.add_mount(core_spec)
	var panel_mount := assembly.add_mount(cover_spec)
	module_mount.seed(core)
	var cover := mechanical_part(part_definition(&"RD-GEN-PANEL", "Access panel", 4.0),
		&"aux_cover", Vector3(0.84, 0.86, 0.08), FacilityPalette.get_surface(&"teal"))
	panel_mount.seed(cover)
	cover.service_panel = ServicePanel.new()
	cover.add_child(cover.service_panel)
	cover.service_panel.build(self)
	GeneratorSkin.build(generator, core, cover)

	var fixture_definition := part_definition(&"RD-FIX-BASE", "Mechanical test fixture", 70.0)
	fixture_definition.mobility = ObjectDefinition.Mobility.FIXED
	var fixture_base := mechanical_part(fixture_definition, &"fixture_base", Vector3(0.75, 0.62, 0.6), dark)
	fixture_base.name = "MountTestFixture"
	fixture_base.position = Vector3(-4.6, 0.31, -2.7)
	var fixture := MechanicalAssembly.new()
	fixture.name = "Assembly"
	fixture_base.add_child(fixture)
	var socket_height := 0.12
	var socket_spec := mount_spec(&"battery_socket", Vector3(0, socket_height, 0.43), &"keyed_battery", 50.0)
	socket_spec.keyed = true
	socket_spec.position_tolerance = 0.045
	socket_spec.angle_tolerance_degrees = 30.0
	socket_spec.release_offset = Vector3(0, 0, 0.16)
	var socket := fixture.add_mount(socket_spec)
	var rim := material(Color("687c81"))
	for segment in range(1, 16):
		# The missing top segment is the longitudinal keyway.
		var angle := TAU * segment / 16.0
		var radial := Vector3(sin(angle), cos(angle), 0)
		var wall := box(fixture_base, "SocketWall", Vector3(0.026, 0.024, 0.13),
			Vector3(0, socket_height, 0.369) + radial * 0.067, rim if segment in [1, 15] else dark, true)
		wall.rotation.z = -angle
	var battery := MechanicalComponent.new()
	battery.name = "BatteryCartridge"
	battery.definition = part_definition(&"RD-FIX-BATTERY", "Keyed battery cartridge", 2.0)
	battery.definition.description = "A keyed industrial cartridge. Insert the silver terminal first, with the raised ridge facing the socket slot."
	battery.profile = ComponentProfile.new()
	battery.profile.tags = [&"keyed_battery"]
	add_child(battery)
	cylinder(battery, 0.040, 0.166, 0.0, amber)
	cylinder(battery, 0.037, 0.018, 0.091, dark)
	var terminal := material(Color("b7c9cc"))
	cylinder(battery, 0.036, 0.020, -0.090, terminal)
	cylinder(battery, 0.018, 0.008, -0.102, terminal)
	box(battery, "KeyRidge", Vector3(0.014, 0.016, 0.153), Vector3(0, 0.043, -0.005), rim)
	var hull_points := PackedVector3Array()
	for end in [-0.100, 0.100]:
		for segment in 16:
			var angle := TAU * segment / 16.0
			hull_points.append(Vector3(cos(angle) * 0.040, sin(angle) * 0.040, end))
	for x in [-0.007, 0.007]:
		for z in [-0.0815, 0.0715]:
			hull_points.append(Vector3(x, 0.051, z))
	for segment in 8:
		var angle := TAU * segment / 8.0
		hull_points.append(Vector3(cos(angle) * 0.018, sin(angle) * 0.018, -0.106))
	var hull := ConvexPolygonShape3D.new()
	hull.points = hull_points
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	collision.shape = hull
	battery.add_child(collision)
	socket.seed(battery)
	var future_pivot := mount_spec(&"future_pivot", Vector3(0, 0.14, 0.34), &"keyed_battery", 0.0)
	future_pivot.connection.kind = MechanicalConnection.Kind.REVOLUTE
	future_pivot.connection.axis = Vector3.FORWARD
	fixture.add_mount(future_pivot)
	label_at(fixture_base, "BATTERY  /  KEY UP", Vector3(0, -0.06, 0.305), 14)

func cylinder(parent: Node3D, radius: float, length: float, z: float, surface: Material) -> void:
	var model := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 16
	mesh.rings = 0
	model.mesh = mesh
	model.material_override = surface
	model.rotation.x = PI * 0.5
	model.position.z = z
	parent.add_child(model)

func mount_spec(id: StringName, offset: Vector3, tag: StringName, strength: float) -> MountDefinition:
	var spec := MountDefinition.new()
	spec.mount_id = id
	spec.attachment.origin = offset
	spec.accepted_tags = [tag]
	spec.connection = MechanicalConnection.new()
	spec.connection.failure_enabled = strength > 0.0
	spec.connection.failure_threshold = strength
	return spec

func part_definition(id: StringName, title: String, kilograms: float) -> ObjectDefinition:
	var definition := ObjectDefinition.new()
	definition.object_id = id
	definition.display_name = title
	definition.mass_kg = kilograms
	definition.mobility = ObjectDefinition.Mobility.MOVABLE
	return definition

func mechanical_part(definition: ObjectDefinition, tag: StringName, size: Vector3,
		surface: Material) -> MechanicalComponent:
	var part := MechanicalComponent.new()
	part.definition = definition
	part.profile = ComponentProfile.new()
	part.profile.tags = [tag]
	add_child(part)
	box(part, "Model", size, Vector3.ZERO, surface)
	add_shape(part, size, Vector3.ZERO)
	part.get_child(part.get_child_count() - 1).name = "CollisionShape3D"
	return part

func build_load_station(floor: StaticBody3D, dark: Material, amber: Material, steel: Material) -> void:
	load_plate = PhysicalLoadSensor.new()
	load_plate.name = "LoadPlate"
	load_plate.sensor_id = &"RD-LOAD-001"
	load_plate.definition = ObjectDefinition.new()
	load_plate.definition.object_id = load_plate.sensor_id
	load_plate.definition.display_name = "Industrial load sensor"
	load_plate.definition.description = "A flush steel platform connected to the sliding barrier. Load must persist for 0.4 seconds."
	load_plate.position = PLATE_CENTER
	load_plate.support_surface = floor
	load_plate.surface_size = Vector2.ONE * PLATE_WIDTH
	load_plate.output = EnvironmentalSignal.new()
	load_plate.output.source_id = &"RD-LOAD-001-OUT"
	load_plate.add_child(load_plate.output)
	load_plate.detection_area = Area3D.new()
	load_plate.detection_area.collision_layer = 0
	load_plate.detection_area.collision_mask = 3
	load_plate.detection_area.monitorable = false
	load_plate.add_child(load_plate.detection_area)
	add_shape(load_plate.detection_area, Vector3(PLATE_WIDTH + 0.1, 3.9, PLATE_WIDTH + 0.1), Vector3(0, 1.9, 0))
	add_shape(load_plate, Vector3(PLATE_WIDTH, 0.01, PLATE_WIDTH), Vector3(0, 0.005, 0))
	add_child(load_plate)
	# The continuous floor carries load. This thin layer is for inspection rays.
	load_plate.collision_layer = 4
	load_plate.collision_mask = 0
	var deck := Node3D.new()
	load_plate.add_child(deck)
	box(deck, "Deck", Vector3(PLATE_WIDTH, 0.16, PLATE_WIDTH), Vector3(0, -0.066, 0), dark)
	for x in [-0.91, 0.91]:
		for z in [-0.8, -0.4, 0, 0.4, 0.8]:
			box(deck, "Hazard", Vector3(0.13, 0.005, 0.24), Vector3(x, 0.018, z), amber)
	var indicator := material(Color("d25042"), true)
	box(load_plate, "Indicator", Vector3(0.26, 0.016, 0.07), Vector3(0, 0.023, 0.94), indicator)
	load_plate.output.output_changed.connect(func(active: bool) -> void:
		indicator.emission = Color("57ed86") if active else Color("d25042")
		indicator.albedo_color = indicator.emission
		deck.position.y = -0.009 if active else 0.0
		log_environment("%s output %s" % [load_plate.sensor_id, active]))
	var weight := make_object("test_weight", Vector3(4.4, 0.13, 2.1), Vector3(0.29, 0.23, 0.29), steel)
	weight.name = "TestWeight"
	label_at(weight, "8 KG", Vector3(0, 0, 0.15), 24, Color("202c33"))

	barrier = PoweredBarrier.new()
	barrier.name = "SteelBarrier"
	barrier.barrier_id = &"RD-GATE-001"
	barrier.closed_position = Vector3(4.65, 1.0, -4.35)
	barrier.open_position = Vector3(4.65, 2.97, -4.35)
	barrier.collision_layer = 1
	barrier.collision_mask = 3
	add_shape(barrier, Vector3(1.88, 1.92, 0.18), Vector3.ZERO)
	box(barrier, "SteelPanel", Vector3(1.88, 1.92, 0.18), Vector3.ZERO, steel)
	box(barrier, "CautionBand", Vector3(1.88, 0.13, 0.012), Vector3(0, -0.71, 0.096), amber)
	label_at(barrier, "GATE 01", Vector3(0, 0.1, 0.1), 36, Color("202c33"))
	add_child(barrier)
	for x in [3.53, 5.77]:
		box(self, "GatePost", Vector3(0.29, 3.95, 0.38), Vector3(x, 1.975, -4.35), dark, true)
	box(self, "PlateConduit", Vector3(0.07, 0.007, 4.7), Vector3(3.79, 0.005, -1.55), amber)
	box(self, "ConduitEnd", Vector3(0.92, 0.007, 0.07), Vector3(4.22, 0.005, -3.87), amber)
	barrier_control = BarrierController.new()
	barrier_control.actuator = barrier
	barrier_control.inputs = [load_plate.output]
	add_child(barrier_control)
	barrier.state_changed.connect(_barrier_changed)

func _barrier_changed(state: PoweredBarrier.State) -> void:
	log_environment("%s %s" % [barrier.barrier_id, barrier.state_name()])
	var blocked := state == PoweredBarrier.State.BLOCKED
	if blocked == _barrier_was_blocked:
		return
	_barrier_was_blocked = blocked
	administration.publish_event(&"BARRIER_OBSTRUCTED" if blocked else &"BARRIER_RESTORED",
		barrier.barrier_id, {"state": barrier.state_name()})


func add_shape(body: CollisionObject3D, size: Vector3, at: Vector3) -> void:
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position = at
	body.add_child(collider)

func environmental_diagnostics() -> String:
	return "\n%s  %.1f / %.1f kg\nPLATE %s  %s %s\n%s  INPUT %s\nGATE %s  OBSTRUCTED %s" % [
		load_plate.sensor_id, load_plate.measured_kg, load_plate.activation_kg,
		"ACTIVE" if load_plate.is_active() else "INACTIVE",
		load_plate.output.source_id if is_instance_valid(load_plate.output) else &"UNAVAILABLE", load_plate.is_active(),
		barrier.barrier_id, barrier_control.input_active, barrier.state_name(), barrier.state == PoweredBarrier.State.BLOCKED]

func log_environment(message: String) -> void:
	if $InteractionUI.debug_visible:
		print("[Facility] ", message)

func material(color: Color, emissive: bool = false) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.85
	if emissive:
		result.emission_enabled = true
		result.emission = color
	return result

func box(parent: Node3D, title: String, size: Vector3, at: Vector3,
		mat: Material, solid: bool = false) -> Node3D:
	var root: Node3D = StaticBody3D.new() if solid else Node3D.new()
	root.name = title
	root.position = at
	parent.add_child(root)
	var mesh := MeshInstance3D.new()
	var cube := BoxMesh.new()
	cube.size = size
	mesh.mesh = cube
	mesh.material_override = mat
	root.add_child(mesh)
	if solid:
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		root.add_child(collider)
	return root

func make_object(kind: String, at: Vector3, size: Vector3, mat: Material) -> InteractableObject:
	var object := InteractableObject.new()
	object.name = kind.capitalize()
	object.definition = load("res://data/objects/%s.tres" % kind)
	object.position = at
	add_child(object)
	box(object, "Model", size, Vector3.ZERO, mat)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.name = "CollisionShape3D"
	collision.shape = shape
	object.add_child(collision)
	return object

func label_at(parent: Node3D, text: String, at: Vector3, size: int, color: Color = Color.WHITE) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.font_size = size
	label.pixel_size = 0.004
	label.modulate = color
	parent.add_child(label)


func build_fastening_station(crate: InteractableObject, dark: Material, amber: Material, steel: Material) -> void:
	fastening = FasteningSystem.new()
	fastening.name = "FasteningSystem"
	add_child(fastening)
	fastening.bolt_failed.connect($InteractionUI.show_bolt_failure)
	fastening.set_visual_scale_percent($Otis.placement.mechanical_settings.values[MechanicalInteractionSettings.VISUAL_SCALE_KEY])
	bolt_tool = make_uni_bolt(&"RD-UNI-BOLT", "UniBoltTool", self, Vector3(-0.85, 0.14, 1.85))
	bolt_tool.definition.display_name = "Uni-Bolt™ / Systems Chamber"

	# Recess the lower sides to expose fastening skids within the crate's
	# existing footprint. The main body still blocks overlength drill paths.
	var crate_model := crate.get_node("Model").get_child(0) as MeshInstance3D
	var crate_material := crate_model.material_override
	(crate_model.mesh as BoxMesh).size = Vector3(1.3, 1.08, 1.3)
	crate_model.position.y = 0.11
	var crate_shape := crate.get_node("CollisionShape3D") as CollisionShape3D
	(crate_shape.shape as BoxShape3D).size = Vector3(1.3, 1.08, 1.3)
	crate_shape.position.y = 0.11
	box(crate, "LowerCrate", Vector3(0.98, 0.22, 1.3), Vector3(0, -0.54, 0), crate_material)
	add_shape(crate, Vector3(0.98, 0.22, 1.3), Vector3(0, -0.54, 0))
	for side in [-1, 1]:
		var foot := Vector3(side * 0.57, -0.625, 0)
		box(crate, "AnchorSkid", Vector3(0.16, 0.05, 0.66), foot, steel)
		add_shape(crate, Vector3(0.16, 0.05, 0.66), foot)

	test_ram = StructuralTestRam.new()
	test_ram.name = "StructuralTestRam"
	test_ram.position = Vector3(-4.98, 0.72, -0.5)
	test_ram.system = fastening
	add_child(test_ram)
	var base := box(test_ram, "RamBase", Vector3(0.7, 1.0, 0.73), Vector3(-0.53, -0.18, 0), dark, true)
	base.set_meta(&"no_fasteners", true)
	box(base, "HazardMark", Vector3(0.58, 0.06, 0.74), Vector3(0, 0.21, 0), amber)
	var guide := box(test_ram, "RodGuide", Vector3(0.5, 0.22, 0.22), Vector3(-0.38, 0, 0), steel, true) as StaticBody3D
	guide.collision_layer = StructuralTestRam.PLAYER_SOLID_LAYER
	guide.collision_mask = 0
	test_ram.shaft_guard = StaticBody3D.new()
	test_ram.shaft_guard.name = "RamShaftGuard"
	test_ram.shaft_guard.collision_layer = StructuralTestRam.PLAYER_SOLID_LAYER
	test_ram.shaft_guard.collision_mask = 0
	test_ram.add_child(test_ram.shaft_guard)
	var shaft_collision := CollisionShape3D.new()
	test_ram.shaft_shape = BoxShape3D.new()
	test_ram.shaft_shape.size = Vector3(0.1, 0.176, 0.176)
	shaft_collision.shape = test_ram.shaft_shape
	test_ram.shaft_guard.add_child(shaft_collision)
	var face := AnimatableBody3D.new()
	face.name = "RamFace"
	face.sync_to_physics = false
	face.collision_layer = StructuralTestRam.PLAYER_SOLID_LAYER
	face.collision_mask = 1 | 2
	test_ram.add_child(face)
	add_shape(face, Vector3(0.105, 0.42, 0.57), Vector3.ZERO)
	box(face, "Pusher", Vector3(0.105, 0.42, 0.57), Vector3.ZERO, amber)
	test_ram.face = face
	test_ram.rod_sleeve = ram_rod(test_ram, "PistonSleeve", 0.088, steel)
	test_ram.rod_core = ram_rod(test_ram, "PistonCore", 0.058, material(Color("afc2ca")))
	test_ram.update_stroke_visuals()
	box(test_ram, "ReactionWeb", Vector3(0.40, 0.84, 0.15),
		Vector3(4.35, -0.30, 0.40), dark, true)
	label_at(test_ram, "", Vector3(-0.53, 0.5, 0.38), 17)
	test_ram.readout = test_ram.get_child(test_ram.get_child_count() - 1) as Label3D
	build_ram_pillar(dark, amber)

func build_ram_pillar(dark: Material, amber: Material) -> void:
	var pillar := InteractableObject.new()
	pillar.name = "HydraulicControlPillar"
	pillar.position = Vector3(-5.34, 0, 0.72)
	pillar.definition = part_definition(&"RD-RAM-CONTROLS", "Hydraulic control pillar", 45.0)
	pillar.definition.mobility = ObjectDefinition.Mobility.FIXED
	pillar.definition.description = "Structural test actuator controls. [E] to operate."
	pillar.definition.available_actions.assign([&"inspect", &"use_terminal"])
	pillar.set_meta(&"no_fasteners", true)
	add_child(pillar)
	box(pillar, "FloorFoot", Vector3(0.60, 0.09, 0.49), Vector3(0, 0.045, 0), dark)
	box(pillar, "Pedestal", Vector3(0.31, 1.04, 0.28), Vector3(0, 0.54, 0), dark)
	add_shape(pillar, Vector3(0.34, 1.07, 0.30), Vector3(0, 0.535, 0))
	box(pillar, "SafetyStripe", Vector3(0.32, 0.08, 0.292), Vector3(0, 0.81, 0), amber)
	var head := Node3D.new()
	head.position = Vector3(0, 1.12, 0.04)
	head.rotation.x = -0.30
	pillar.add_child(head)
	box(head, "Console", Vector3(0.76, 0.51, 0.17), Vector3.ZERO, dark)
	box(head, "SafetyLip", Vector3(0.76, 0.034, 0.18), Vector3(0, -0.239, 0), amber)
	add_shape(pillar, Vector3(0.76, 0.51, 0.17), head.position)
	pillar.get_child(pillar.get_child_count() - 1).rotation = head.rotation
	var display := SubViewport.new()
	display.disable_3d = true
	display.size = Vector2i(760, 500)
	display.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	pillar.add_child(display)
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.68, 0.445)
	screen.mesh = quad
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_texture = display.get_texture()
	screen.material_override = glass
	screen.position.z = 0.09
	head.add_child(screen)
	var anchor := Marker3D.new()
	anchor.position.z = 0.94
	head.add_child(anchor)
	ram_session = TerminalInteraction.new()
	ram_session.name = "RamInteraction"
	add_child(ram_session)
	ram_session.configure_ram($Otis, pillar, test_ram, screen, anchor, display)
	ram_session.active_changed.connect($InteractionUI.set_terminal_active)

func make_uni_bolt(id: StringName, node_name: String, parent: Node3D, at: Vector3, revision_ii := false) -> FasteningTool:
	var tool := FasteningTool.new()
	tool.name = node_name
	tool.system = fastening
	tool.definition = part_definition(id, "Uni-Bolt II™" if revision_ii else "Uni-Bolt™ installation tool", 3.0)
	tool.definition.grip = preload("res://data/grips/uni_bolt.tres")
	tool.definition.properties["hud_name"] = "UNI-BOLT II" if revision_ii else "UNI-BOLT"
	if revision_ii:
		tool.definition.properties["finish"] = "Cherry red"
	tool.definition.mobility = ObjectDefinition.Mobility.CARRYABLE
	tool.definition.description = "An industrial two-mode fastening tool. R controls removal mode. Hold RMB for sighting."
	tool.position = at
	parent.add_child(tool)
	build_uni_visuals(tool,revision_ii)
	add_shape(tool,FasteningTool.ENVELOPE,FasteningTool.CENTER)
	var tool_shape := tool.get_child(tool.get_child_count() - 1) as CollisionShape3D
	tool_shape.name = "CollisionShape3D"
	var tool_profile := HeldItemProfile.new()
	tool_profile.envelope = tool_shape.shape
	tool_profile.envelope_transform = tool_shape.transform
	tool_profile.retraction_offset = Vector3(0, 0, 0.32)
	tool_profile.lateral_clearance_limit = 0.0
	tool_profile.anticipation_margin = 0.025
	tool.definition.held_profile = tool_profile
	var controls: Dictionary = $Otis.placement.mechanical_settings.values.controls
	tool.configure_removal(controls.removal_behavior, controls.removal_seconds)
	tool.replenish()
	return tool

# The assembly and catalog turntable share the same model. Previewing
# never enters a physics space or creates live rounds.
func build_uni_visuals(tool: FasteningTool,revision_ii: bool) -> void:
	var dark := FacilityPalette.get_surface("graphite")
	var amber := FacilityPalette.get_surface("yellow")
	var steel := FacilityPalette.get_surface("machined")
	var housing := box(tool,"Housing",Vector3(.119,.087,.181),Vector3(0,.020,.062),
		material(Color("#b51e3b")) if revision_ii else dark)
	var shell := housing.get_child(0) as MeshInstance3D
	shell.mesh = revision_housing()
	shell.scale = Vector3(.793,.756,.787)
	if revision_ii:
		for mark in [-.006,.006]:
			box(tool,"RevisionInlay",Vector3(.004,.002,.024),Vector3(mark,.064,.086),material(Color("eed3aa")))
	box(tool,"Grip",Vector3(.038,.099,.044),Vector3(0,-.057,.10),dark)
	box(tool,"TriggerPaddle",Vector3(.014,.018,.013),Vector3(0,-.034,.071),steel)
	box(tool,"Identification",Vector3(.120,.016,.065),Vector3(0,.029,.059),amber)
	tool.indicator = material(Color("83d6a8"),true)
	box(tool,"Status",Vector3(.016,.005,.023),Vector3(.035,.065,.085),tool.indicator)
	tool.fit_driver()
	build_uni_bolt_sights(tool,dark,steel)

func revision_housing() -> ArrayMesh:
	# Chamfered cross section with an inset edge band at both ends.
	var ring := [Vector2(-0.066, -0.0575), Vector2(0.066, -0.0575), Vector2(0.075, -0.0485),
		Vector2(0.075, 0.0485), Vector2(0.066, 0.0575), Vector2(-0.066, 0.0575),
		Vector2(-0.075, 0.0485), Vector2(-0.075, -0.0485)]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := [-0.115, -0.103, 0.103, 0.115]
	var taper := [0.84, 1.0, 1.0, 0.84]
	for band in 3:
		for edge in 8:
			var a: Vector2 = ring[edge]
			var b: Vector2 = ring[(edge + 1) % 8]
			var low_a := Vector3(a.x * taper[band], a.y * taper[band], faces[band])
			var low_b := Vector3(b.x * taper[band], b.y * taper[band], faces[band])
			var high_a := Vector3(a.x * taper[band + 1], a.y * taper[band + 1], faces[band + 1])
			var high_b := Vector3(b.x * taper[band + 1], b.y * taper[band + 1], faces[band + 1])
			for vertex in [low_a, high_a, high_b, low_a, high_b, low_b]:
				surface.add_vertex(vertex)
	for edge in 8:
		var a: Vector2 = ring[edge] * 0.84
		var b: Vector2 = ring[(edge + 1) % 8] * 0.84
		for vertex in [Vector3(0, 0, -0.115), Vector3(a.x, a.y, -0.115), Vector3(b.x, b.y, -0.115),
				Vector3(0, 0, 0.115), Vector3(b.x, b.y, 0.115), Vector3(a.x, a.y, 0.115)]:
			surface.add_vertex(vertex)
	surface.generate_normals()
	return surface.commit()

func build_uni_bolt_sights(tool: FasteningTool, dark: Material, steel: Material) -> void:
	var insert := material(Color("78be8e"), true)
	insert.emission_energy_multiplier = 0.40
	box(tool, "ForkBase", Vector3(.050,.006,.023), Vector3(0,.064,-.064), steel)
	for side in [-1, 1]:
		box(tool, "ForkEar", Vector3(.011,.015,.023), Vector3(side*.018,.070,-.064), dark)
		box(tool, "ForkInsert", Vector3(.003,.006,.014), Vector3(side*.012,.073,-.064), insert)
	var tip := FasteningTool.REAR_SIGHT_TIP
	box(tool, "RearProng", Vector3(0.009, 0.010, 0.017), tip - Vector3.UP * 0.008, dark)
	box(tool, "RearProngTip", Vector3(0.007, 0.004, 0.012), tip - Vector3.UP * 0.002, insert)

func ram_rod(parent: Node3D, title: String, radius: float, surface: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = title
	var cylinder_mesh := CylinderMesh.new()
	cylinder_mesh.top_radius = radius
	cylinder_mesh.bottom_radius = radius
	cylinder_mesh.height = 1.0
	cylinder_mesh.radial_segments = 12
	cylinder_mesh.rings = 0
	instance.mesh = cylinder_mesh
	instance.material_override = surface
	instance.rotation.z = PI * 0.5
	parent.add_child(instance)
	return instance

func stock_piece(id: StringName, title: String, kilograms: float, at: Vector3,
		size: Vector3, surface: Material) -> InteractableObject:
	var piece := InteractableObject.new()
	piece.definition = part_definition(id, title, kilograms)
	piece.position = at
	add_child(piece)
	box(piece, "Model", size, Vector3.ZERO, surface)
	add_shape(piece, size, Vector3.ZERO)
	piece.get_child(piece.get_child_count() - 1).name = "CollisionShape3D"
	return piece

func build_scrap_rack(dark: Material, amber: Material, steel: Material) -> void:
	scrap_supply = ScrapSupply.new()
	scrap_supply.name = "ScrapSupply"
	scrap_supply.industrial_delivery_hall = $EngineeringTestHall
	add_child(scrap_supply)
	mark_industrial_delivery_pad(amber)
	var rack := InteractableObject.new()
	rack.name = "DevelopmentScrapRack"
	rack.position = Vector3(-4.80, 1.22, 5.76)
	rack.rotation.y = PI
	rack.definition = part_definition(&"RD-SCRAP-RACK", "Development scrap rack", 80.0)
	rack.definition.mobility = ObjectDefinition.Mobility.FIXED
	rack.definition.description = "Development stock. Standard pieces arrive beside the rack. Industrial pieces arrive at the marked Engineering Test Hall pad."
	rack.definition.available_actions.assign([&"inspect", &"use_terminal"])
	rack.set_meta(&"no_fasteners", true)
	add_child(rack)
	box(rack, "Housing", Vector3(1.58, 0.86, 0.30), Vector3.ZERO, dark)
	add_shape(rack, Vector3(1.58, 0.86, 0.30), Vector3.ZERO)
	for x in [-0.67, 0.67]:
		box(rack, "Upright", Vector3(0.12, 0.85, 0.18), Vector3(x, -0.795, 0), steel)
		add_shape(rack, Vector3(0.12, 0.85, 0.18), Vector3(x, -0.795, 0))
	box(rack, "SafetyLip", Vector3(1.58, 0.05, 0.31), Vector3(0, -0.43, 0), amber)
	for end in [-1, 1]:
		box(self, "ScrapPadStripe", Vector3(1.64, 0.004, 0.035),
			Vector3(scrap_supply.delivery.x, 0.009, scrap_supply.delivery.z + end * 0.31), amber)
	scrap_session = rack_display(rack,"ScrapRackInteraction")
	terminal_session.screen_ui.settings_panel.scrap_supply = scrap_supply
	# The satellite shares supply and serial allocation with the workshop.
	robotics_kiosk = InteractableObject.new()
	var kiosk := robotics_kiosk
	kiosk.name = "RoboticsKiosk"
	kiosk.position = ScrapSupply.INDUSTRIAL_PAD + Vector3(-5.64,1.23,0)
	kiosk.rotation.y = PI
	kiosk.definition = part_definition(&"RD-OEM-ISSUE","Robotics development station",80.0)
	kiosk.definition.mobility = ObjectDefinition.Mobility.FIXED
	kiosk.definition.description = "OEM components and bolted test fixtures. Keep the striped pad clear for delivery."
	kiosk.definition.available_actions.assign([&"inspect",&"use_terminal"])
	kiosk.set_meta(&"no_fasteners",true)
	$EngineeringTestHall.add_child(kiosk)
	box(kiosk,"Monitor",Vector3(1.12,.78,.30),Vector3.ZERO,dark)
	add_shape(kiosk,Vector3(1.12,.78,.30),Vector3.ZERO)
	box(kiosk,"Pedestal",Vector3(.40,.84,.24),Vector3(0,-.81,0),steel)
	add_shape(kiosk,Vector3(.40,.84,.24),Vector3(0,-.81,0))
	box(kiosk,"Bumper",Vector3(1.13,.04,.31),Vector3(0,-.37,0),amber)
	var sign := IndustrialKit.new(kiosk,"StationCode",Vector3(0,.339,.152))
	sign.lettering("RD MOTIVE   /   ROBOTICS  01",Vector3.ZERO,.84,.046,Color("ffdb86"),0)
	robotics_session = rack_display(kiosk,"RoboticsInteraction")
	robotics_session.scrap_panel.show_oem_catalog()

func rack_display(rack: InteractableObject, station_name: String) -> TerminalInteraction:
	var display := SubViewport.new()
	display.disable_3d = true
	display.size = Vector2i(800, 490)
	display.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	rack.add_child(display)
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.92, 0.57)
	screen.mesh = quad
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_texture = display.get_texture()
	screen.material_override = glass
	screen.position.z = 0.155
	rack.add_child(screen)
	var anchor := Marker3D.new()
	anchor.position.z = 1.29
	rack.add_child(anchor)
	var session := TerminalInteraction.new()
	session.name = station_name
	add_child(session)
	session.configure_scrap($Otis, rack, scrap_supply, screen, anchor, display)
	session.active_changed.connect($InteractionUI.set_terminal_active)
	return session

func mark_industrial_delivery_pad(amber: Material) -> void:
	var hall: Node3D = $EngineeringTestHall
	var pad := Node3D.new()
	pad.name = "IndustrialDeliveryPad"
	pad.position = ScrapSupply.INDUSTRIAL_PAD
	hall.add_child(pad)
	var half_width := ScrapSupply.INDUSTRIAL_PAD_WIDTH * 0.5
	var half_depth := ScrapSupply.INDUSTRIAL_PAD_DEPTH * 0.5
	for x: float in [-half_width, half_width]:
		for z: float in [-half_depth, half_depth]:
			box(pad, "LengthMark", Vector3(0.54, 0.003, 0.035),
				Vector3(x - signf(x) * 0.27, 0.008, z), amber)
			box(pad, "EndMark", Vector3(0.035, 0.003, 0.32),
				Vector3(x, 0.008, z - signf(z) * 0.16), amber)
	var bay := IndustrialKit.new(pad,"RobotService",Vector3(-3.3,.013,-.88))
	bay.lettering("ROBOTICS   /   TEST BAY",Vector3.ZERO,2.0,.12,Color("bfa65f"),-PI/2)
	for x in [-4.78,-1.82]:
		box(pad,"ServiceLimit",Vector3(.035,.003,1.45),Vector3(x,.008,-1.64),amber)
	var stencil := IndustrialKit.new(pad, "DeliveryStencil", Vector3(0, 0.013, -0.88))
	stencil.lettering("INDUSTRIAL DELIVERY", Vector3.ZERO, 1.82, 0.12, Color("bfa65f"), -PI / 2.0)
