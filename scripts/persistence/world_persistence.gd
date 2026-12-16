class_name WorldPersistence
extends RefCounted

const PATH := "user://facility_world.json"
const VERSION := 1
const FORMAT := "requisition-denied.facility"
static var saving := Mutex.new()

static func number(value: Variant, low: float, high: float) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) and value >= low and value <= high

static func failure(issue: String) -> Dictionary:
	return {"ok":false, "error":issue}

## The terminal gets an object and field. The engine log retains bounded evidence
## from the same validation, including the value's pre/post-JSON Godot type.
static func invalid_field(section: String, id: String, field: String, actual: Variant, expected: String, context := "") -> String:
	print("[world-save] stage=validate subsystem=%s id=%s field=%s type=%s actual=%s expected=%s %s" % [
		section, id, field, type_string(typeof(actual)), str(actual).left(360), expected, context])
	return "%s has invalid %s. Expected %s." % [id, field, expected]

static func capture(facility: Node) -> Dictionary:
	var actor: OtisController = facility.get_node("Otis")
	var ui: Node = facility.get_node("InteractionUI")
	if not facility.world_ready:
		return {"ok":false, "error":"Wait for Facility initialization to finish.", "retryable":true}
	if actor.placement.is_active() or actor.equipment.dumping or actor.equipment.placing or actor.locomotion.climbing:
		return {"ok":false, "error":"Finish climbing or placing equipment before saving.", "retryable":true}
	if ui.layout_editor.active:
		return {"ok":false, "error":"Finish editing the Hall layout before saving.", "retryable":true}
	var vehicles := WorldVehicles.capture(facility)
	if vehicles.has("issue"):
		return {"ok":false, "error":vehicles.issue, "retryable":vehicles.get("retryable", false)}
	# The seated character origin is below the seat cushion and can legitimately
	# be below the room floor. Its seat is the authoritative room datum.
	var point := actor.global_position
	if vehicles.seat != "":
		var seat: VehicleModule = facility.vehicle_operation.seat
		point = seat.to_global(seat.seat_point)
	var room: FacilityRoom = facility.location_at(point)
	if room == null:
		return failure("Otis is outside the mapped Facility.")
	var now := Time.get_unix_time_from_system()
	var data := {"format":FORMAT, "version":VERSION, "saved_utc":Time.get_datetime_string_from_unix_time(int(now)),
		"saved_unix_usec":floori(now * 1000000.0), "room":room.room_id}
	data.entities = WorldEntities.capture(facility)
	data.environment = WorldEnvironmentState.capture(facility, room.room_id)
	data.machinery = WorldMachinery.capture(facility)
	data.welding_version = WorldWelding.VERSION
	data.robotics_version = 1
	data.connections = WorldConnections.capture(facility)
	data.vehicles = vehicles
	data.administration = WorldAdministration.capture(facility)
	for key in ["entities", "environment", "machinery", "connections", "vehicles", "administration"]:
		var section: Dictionary = data[key]
		var issue := String(section.get("issue", section.get("error", "")))
		if not issue.is_empty():
			print("[world-save] stage=capture subsystem=%s issue=%s" % [key, issue])
			return {"ok":false, "error":issue, "retryable":section.get("retryable", false)}
	return {"ok":true, "data":data}

static func validate(data: Dictionary) -> String:
	if data.get("format") != FORMAT or not number(data.get("version"), VERSION, VERSION):
		return "Unsupported Facility save format or version."
	if not data.get("saved_utc") is String or data.saved_utc.is_empty() or data.get("room") not in ["RD-001","ENG-02"]:
		return "Invalid save timestamp or Facility identifier."
	if data.has("saved_unix_usec") and (not number(data.saved_unix_usec, 0, 9007199254740991) or data.saved_unix_usec != int(data.saved_unix_usec)):
		return "Invalid Facility checkpoint time."
	for key in ["entities","environment","connections","machinery","administration"]:
		if not data.get(key) is Dictionary:
			return "Missing Facility section: " + key
	# Legacy worlds predate the cart. Once present, the extension and
	# its version marker must survive together, including an empty weld list.
	if data.has("welding_version") != data.connections.has("welding") or (
			data.has("welding_version") and not number(data.welding_version, WorldWelding.VERSION, WorldWelding.VERSION)):
		return "Missing or unsupported Facility welding extension."
	var issue := WorldEntities.validate(data.entities)
	if issue.is_empty():
		issue = WorldEnvironmentState.validate(data.environment, WorldVehicles.occupied(data))
	if issue.is_empty() and data.room != data.environment.otis.room:
		return "Save location does not match Otis’s room."
	if issue.is_empty():
		issue = WorldMachinery.validate(data.machinery, data.entities)
	if issue.is_empty():
		var entities: Dictionary = data.entities.duplicate()
		# Only actual saved steel fabrication tables can resolve this endpoint.
		entities["layout_anchors"] = {}
		for record in LayoutStorage.decode_data(data.environment.layout).records:
			if record.type in LayoutPlaceholder.FASTENABLE_TABLES:
				entities.layout_anchors["layout:%s/PlaceholderCollision" % record.id] = true
		issue = WorldConnections.validate(data.connections, entities)
	if issue.is_empty():
		issue = WorldRobotics.validate(data)
	if issue.is_empty():
		issue = WorldVehicles.validate(data)
	if issue.is_empty():
		issue = WorldAdministration.validate(data.administration)
	return issue

static func load_candidate(path := PATH) -> Dictionary:
	var result := WorldSaveFile.read(path)
	if result.ok:
		var issue := validate(result.data)
		if not issue.is_empty():
			return failure(issue)
	return result

static func save(facility: Node, path := PATH) -> Dictionary:
	if not saving.try_lock():
		return failure("A Facility save is already in progress.")
	var before := Time.get_ticks_msec()
	var original := FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "missing"
	var captured := capture(facility)
	if captured.ok:
		var previous := load_candidate(path)
		var issue := WorldSaveFile.publish(path, captured.data, original, previous.ok and not facility.preserve_recovery_copy, validate)
		if issue == WorldSaveFile.DURABILITY_WARNING:
			captured.warning = issue
		elif not issue.is_empty():
			print("[world-save] stage=publish issue=%s" % issue)
			captured = failure(issue)
	saving.unlock()
	if not captured.ok:
		return captured
	return {"ok":true, "warning":captured.get("warning", ""),  "ms":Time.get_ticks_msec() - before, "data":captured.data}

## Called only on a newly constructed candidate scene. No await or physics step
## occurs between reconstructing bodies, equipment, fasteners and constraints.
static func restore(facility: Node, data: Dictionary) -> String:
	var issue := validate(data)
	if issue.is_empty():
		issue = WorldEnvironmentState.restore_layout(facility, data.environment)
	if issue.is_empty():
		issue = WorldEntities.restore(facility, data.entities)
	if issue.is_empty():
		issue = WorldMachinery.restore(facility, data.machinery)
	if issue.is_empty():
		issue = WorldConnections.restore(facility, data.connections)
	if issue.is_empty():
		issue = WorldEnvironmentState.restore(facility, data.environment, data.get("vehicles", WorldVehicles.EMPTY).seat != "")
	if issue.is_empty():
		issue = WorldVehicles.restore(facility, data.get("vehicles", WorldVehicles.EMPTY), data.entities.records)
	if issue.is_empty():
		WorldAdministration.restore(facility, data.administration)
		for id: String in data.entities.records:
			var row: Dictionary = data.entities.records[id]
			if row.has("probe"):
				var probe := WorldEntities.resolve(facility,id) as ObservationProbe
				probe.restore_state(facility,row.probe)
	return issue

static func describe(candidate: Dictionary) -> String:
	if not candidate.ok:
		return candidate.error
	var data: Dictionary = candidate.data
	return "%s UTC · %s · format %d" % [String(data.saved_utc).replace("T", " "), data.room, data.version]

static func diagnostics(data: Dictionary, elapsed: int, path: String) -> String:
	var records: Dictionary = data.entities.records
	var generated := 0
	var containers := 1 # Otis's satchel has no separate rigid body.
	for id: String in records:
		if records[id].source == "stock":
			generated += 1
		if records[id].kind in ["container", "socket", "pouch"]:
			containers += 1
	var bolts: Array = data.connections.get("bolts", [])
	var groups := {}
	var welds: Array = data.connections.get("welding", {}).get("welds", [])
	for bolt: Dictionary in bolts + welds + data.connections.get("latches",[]):
		if not bolt.broken:
			groups[bolt.root] = true
	var strap: Dictionary = data.connections.crane.strap
	var straps := 0 if strap.is_empty() else 1 + (strap.get("additional_legs", []) as Array).size()
	return "%d entities · %d generated · %d containers\n%d assemblies · %d bolts · %d weld segments · %d straps · %d ms\n%s" % [
		records.size(), generated, containers, groups.size(), bolts.size(), welds.size(), straps, elapsed, ProjectSettings.globalize_path(path)]
