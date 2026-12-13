class_name WorldMachinery
extends RefCounted
## IDs belong to authored equipment. WorldEntities restores loose bodies before
## these fixed joints are seated, with physics paused for the entire operation.
const SLOTS := {
	"floor_anchors": "RD-GEN-001",
	"power_module": "RD-GEN-CORE",
	"access_panel": "RD-GEN-PANEL",
	"battery_socket": "RD-FIX-BATTERY",
}
const COMPONENTS := ["RD-GEN-001", "RD-GEN-CORE", "RD-GEN-PANEL", "RD-FIX-BASE", "RD-FIX-BATTERY"]

static func capture(facility: Node) -> Dictionary:
	var integrity := {}
	for id: String in COMPONENTS:
		var part := WorldEntities.resolve(facility, id) as MechanicalComponent
		if part == null:
			return {"error": "Missing machinery component: " + id}
		integrity[id] = int(part.integrity)
	var mounts := {}
	for slot: String in SLOTS:
		var socket := WorldEntities.resolve(facility, "mount:" + slot) as MechanicalMount
		if socket == null or is_instance_valid(socket.pending):
			return {"retryable": socket != null, "error": "Machinery mount missing or actively seating: " + slot}
		mounts[slot] = WorldEntities.id_for(socket.occupant) if is_instance_valid(socket.occupant) else ""
	var panel := (WorldEntities.resolve(facility, "RD-GEN-PANEL") as MechanicalComponent).service_panel
	var bolts := []
	for bolt in panel.bolts:
		bolts.append({"condition": int(bolt.condition), "effort": bolt.effort, "stress": bolt.stress,
			"balance": bolt.balance, "elapsed": bolt.elapsed, "phase": bolt.drift_phase})
	var ram: StructuralTestRam = facility.test_ram
	var barrier: PoweredBarrier = facility.barrier
	var sensor: PhysicalLoadSensor = facility.load_plate
	return {"integrity": integrity, "mounts": mounts,
		"plant": {"extractor": facility.plant[&"extractor"].commanded, "coolant": facility.plant[&"coolant"].commanded},
		"generator_disabled": facility.generator.get_node("Assembly").disabled,
		"panel": {"configuration": panel.configuration, "initial_bend": panel.initial_bend, "bend": panel.bend, "bolts": bolts},
		"ram": {"force_index": ram.force_index, "travel": ram.travel, "drive": int(ram.drive)},
		"gate": {"travel": barrier.position.distance_to(barrier.closed_position) / barrier.open_position.distance_to(barrier.closed_position),
			"load_active": sensor.output.is_active(), "qualifying_seconds": sensor.qualifying_time}}

static func integer(value: Variant, low: int, high: int) -> bool:
	return WorldPersistence.number(value, low, high) and float(value) == floorf(float(value))

static func validate(data: Dictionary, entities: Dictionary) -> String:
	var records: Dictionary = entities.get("records", {})
	if not data.get("integrity") is Dictionary or not data.get("mounts") is Dictionary or not data.get("generator_disabled") is bool:
		return "Missing generator integrity, mount, or enable state."
	if data.has("plant"):
		var plant: Variant = data.plant
		if not plant is Dictionary or plant.size() != 2 or not plant.get("extractor") is bool or not plant.get("coolant") is bool:
			return "Invalid environmental machinery switch state."
	if data.integrity.size() != COMPONENTS.size() or data.mounts.size() != SLOTS.size():
		return "Unknown or missing mechanical components or slots."
	for id: String in COMPONENTS:
		if not records.has(id) or not integer(data.integrity.get(id), 0, MechanicalComponent.Integrity.BROKEN):
			return "Missing or invalid mechanical component: " + id
	for slot: String in SLOTS:
		var item: String = SLOTS[slot]
		var occupant: Variant = data.mounts.get(slot)
		if occupant not in ["", item]:
			return "Incompatible mechanical occupant at " + slot
		var record: Dictionary = records[item]
		if occupant == item and (record.get("where") != "mechanical" or record.get("owner") != "mount:" + slot):
			return "Conflicting mechanical ownership for " + item
		if occupant == "" and record.get("where") == "mechanical":
			return "Missing mechanical mount for " + item
	for id: String in records:
		if records[id].get("where") == "mechanical" and id not in SLOTS.values():
			return "Unsupported mounted component: " + id
	var panel: Variant = data.get("panel")
	if not panel is Dictionary or not integer(panel.get("configuration"), 0, ServicePanel.CONFIGURATIONS.size() - 1):
		return "Invalid service panel configuration."
	if not integer(panel.get("initial_bend"), 0, ServicePanel.MAX_STRIKES) or (panel.initial_bend > 0 and panel.initial_bend < ServicePanel.MIN_STRIKES) \
			or not integer(panel.get("bend"), 0, panel.initial_bend):
		return "Invalid service panel deformation."
	var configuration := int(panel.configuration)
	if (configuration in [2, 3] and panel.initial_bend == 0) or (configuration in [0, 1] and panel.initial_bend != 0):
		return "Service panel condition conflicts with deformation."
	if not panel.get("bolts") is Array or panel.bolts.size() != ServicePanel.CENTERS.size():
		return "Invalid service panel fastener count."
	for bolt: Variant in panel.bolts:
		if not bolt is Dictionary or not integer(bolt.get("condition"), 0, ServiceFastener.Condition.REMOVED) \
				or not WorldPersistence.number(bolt.get("effort"), 0, 1) or not WorldPersistence.number(bolt.get("stress"), 0, 1) \
				or not WorldPersistence.number(bolt.get("balance"), -1, 1) or not WorldPersistence.number(bolt.get("elapsed"), 0, INF) \
				or not WorldPersistence.number(bolt.get("phase"), 0, INF):
			return "Invalid retaining bolt condition or wrench progress."
		if data.mounts.access_panel == "" and int(bolt.condition) not in [ServiceFastener.Condition.BROKEN, ServiceFastener.Condition.REMOVED]:
			return "Detached panel still has a retaining fastener."
	var ram: Variant = data.get("ram")
	if not ram is Dictionary or not integer(ram.get("force_index"), 0, StructuralTestRam.FORCE_STEPS.size() - 1) \
			or not integer(ram.get("drive"), 0, StructuralTestRam.Drive.RETRACT) or not WorldPersistence.number(ram.get("travel"), 0, StructuralTestRam.STROKE):
		return "Invalid structural ram stroke or force selection."
	var gate: Variant = data.get("gate")
	if not gate is Dictionary or not WorldPersistence.number(gate.get("travel"), 0, 1) or not gate.get("load_active") is bool \
			or not WorldPersistence.number(gate.get("qualifying_seconds"), 0, INF):
		return "Invalid load station or barrier state."
	return ""

static func restore(facility: Node, data: Dictionary) -> String:
	# Seed the power module before its access cover. Installing a cover over
	# a vacant power slot is also valid. The assembly derives its power output.
	for slot: String in SLOTS:
		var mount := WorldEntities.resolve(facility, "mount:" + slot) as MechanicalMount
		if mount == null:
			return "Cannot resolve machinery mount " + slot
		var desired: String = data.mounts[slot]
		if is_instance_valid(mount.occupant):
			if desired == WorldEntities.id_for(mount.occupant):
				continue
			return "Unexpected occupant during restore: " + slot
		if desired != "":
			var part := WorldEntities.resolve(facility, desired) as MechanicalComponent
			if part == null or not mount.seed(part):
				return "Cannot seat mechanical component at " + slot
	for id: String in COMPONENTS:
		var part := WorldEntities.resolve(facility, id) as MechanicalComponent
		if part == null:
			return "Cannot resolve machinery component " + id
		part.integrity = int(data.integrity[id]) as MechanicalComponent.Integrity
	var assembly: MechanicalAssembly = facility.generator.get_node("Assembly")
	assembly.disabled = data.generator_disabled
	facility.plant[&"generator"].restore_command(assembly.operational())
	var plant: Dictionary = data.get("plant", {})
	for machine: StringName in [&"extractor", &"coolant"]:
		facility.plant[machine].restore_command(plant.get(machine, false))
	var panel := (WorldEntities.resolve(facility, "RD-GEN-PANEL") as MechanicalComponent).service_panel
	panel.configuration = int(data.panel.configuration)
	panel.initial_bend = int(data.panel.initial_bend)
	panel.bend = int(data.panel.bend)
	for i in panel.bolts.size():
		var bolt := panel.bolts[i]
		var record: Dictionary = data.panel.bolts[i]
		bolt.condition = int(record.condition) as ServiceFastener.Condition
		bolt.effort = record.effort
		bolt.stress = record.stress
		bolt.balance = record.balance
		bolt.elapsed = record.elapsed
		bolt.drift_phase = record.phase
	panel.update_geometry()
	var ram: StructuralTestRam = facility.test_ram
	# Do not reapply a previous contact impulse in the fresh physics world.
	ram.set_drive(StructuralTestRam.Drive.IDLE)
	ram.set_force_index(int(data.ram.force_index))
	ram.travel = data.ram.travel
	ram.face.position.x = ram.travel
	ram.update_stroke_visuals()
	var sensor: PhysicalLoadSensor = facility.load_plate
	sensor.qualifying_time = data.gate.qualifying_seconds
	sensor.output.set_output(data.gate.load_active)
	var barrier: PoweredBarrier = facility.barrier
	barrier.position = barrier.closed_position.lerp(barrier.open_position, data.gate.travel)
	barrier.request_open(data.gate.load_active)
	return ""
