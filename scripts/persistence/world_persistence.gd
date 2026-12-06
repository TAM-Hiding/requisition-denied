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

static func capture(facility: Node) -> Dictionary:
	var actor: OtisController = facility.get_node("Otis")
	var ui: Node = facility.get_node("InteractionUI")
	if not facility.world_ready:
		return failure("Wait for Facility initialization to finish.")
	if actor.placement.is_active() or actor.equipment.dumping or actor.equipment.placing or actor.locomotion.climbing:
		return failure("Finish climbing or placing equipment before saving.")
	if ui.layout_editor.active:
		return failure("Finish editing the Hall layout before saving.")
	var room: FacilityRoom = facility.location_at(actor.global_position)
	if room == null:
		return failure("Otis is outside the mapped Facility.")
	var data := {"format":FORMAT, "version":VERSION, "saved_utc":Time.get_datetime_string_from_system(true), "room":room.room_id}
	data.entities = WorldEntities.capture(facility)
	data.environment = WorldEnvironmentState.capture(facility)
	data.machinery = WorldMachinery.capture(facility)
	data.connections = WorldConnections.capture(facility)
	data.administration = WorldAdministration.capture(facility)
	for key in ["entities", "environment", "machinery", "connections", "administration"]:
		var section: Dictionary = data[key]
		var issue := String(section.get("issue", section.get("error", "")))
		if not issue.is_empty():
			return failure(issue)
	return {"ok":true, "data":data}

static func validate(data: Dictionary) -> String:
	if data.get("format") != FORMAT or not number(data.get("version"), VERSION, VERSION):
		return "Unsupported Facility save format or version."
	if not data.get("saved_utc") is String or data.saved_utc.is_empty() or data.get("room") not in ["RD-001","ENG-02"]:
		return "Invalid save timestamp or Facility identifier."
	for key in ["entities","environment","connections","machinery","administration"]:
		if not data.get(key) is Dictionary:
			return "Missing Facility section: " + key
	var issue := WorldEntities.validate(data.entities)
	if issue.is_empty():
		issue = WorldEnvironmentState.validate(data.environment)
	if issue.is_empty() and data.room != data.environment.otis.room:
		return "Save location does not match Otis’s room."
	if issue.is_empty():
		issue = WorldMachinery.validate(data.machinery, data.entities)
	if issue.is_empty():
		issue = WorldConnections.validate(data.connections, data.entities)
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
		issue = WorldEnvironmentState.restore(facility, data.environment)
	if issue.is_empty():
		WorldAdministration.restore(facility, data.administration)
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
	for bolt: Dictionary in bolts:
		if not bolt.broken:
			groups[bolt.root] = true
	var straps := 0 if data.connections.crane.strap.is_empty() else 1
	return "%d entities · %d generated · %d containers\n%d assemblies · %d fasteners · %d straps · %d ms\n%s" % [
		records.size(), generated, containers, groups.size(), bolts.size(), straps, elapsed, ProjectSettings.globalize_path(path)]
