class_name WorldAdministration
extends RefCounted

static func capture(facility: Node) -> Dictionary:
	var session: AdministrativeSession = facility.administration
	var actor: OtisController = facility.get_node("Otis")
	var records := {}
	for id in actor.knowledge.inspected_ids():
		records[String(id)] = actor.knowledge.records_for(id)
	return {"brightness":session.text_brightness, "elapsed":session.elapsed_ms(),
		"messages":session.messages(), "requests":session.requests(), "events":session.events(), "inspections":records}

static func validate(data: Dictionary) -> String:
	if not data.get("inspections") is Dictionary or not WorldPersistence.number(data.get("brightness"), 0.45, 1.0) or not WorldPersistence.number(data.get("elapsed"), 0, 1e15):
		return "Invalid administrative state."
	for key in ["messages", "requests", "events"]:
		if not data.get(key) is Array:
			return "Missing administrative " + key
		var ids := {}
		for row in data[key]:
			if not row is Dictionary or not row.get("id") is String or ids.has(row.id) or not WorldPersistence.number(row.get("time_ms"), 0, 1e15):
				return "Invalid or duplicate administrative " + key
			ids[row.id] = true
			match key:
				"messages":
					if not row.get("read") is bool or not row.get("subject") is String or not row.get("sender") is String or not row.get("body") is String:
						return "Invalid terminal message."
				"requests":
					if not row.get("name") is String or not row.get("reason") is String or not row.get("catalog_id") in AdministrativeSession.CATALOG or not EquipmentCheckpoint.integer(row.get("status"), 0, AdministrativeSession.RequestStatus.FULFILLED):
						return "Invalid requisition record."
				"events":
					if not row.get("source") is String or not row.get("type") is String or not row.get("context") is Dictionary:
						return "Invalid administrative event."
	for id in data.inspections:
		if not data.inspections[id] is Array:
			return "Invalid inspection history."
		for record in data.inspections[id]:
			if not record is Dictionary or not record.get("name") is String or not record.get("description") is String:
				return "Invalid inspection record."
	return ""

static func restore(facility: Node, data: Dictionary, has_screen := true) -> void:
	var session: AdministrativeSession = facility.administration
	session._messages.assign(data.messages)
	session._requests.assign(data.requests)
	session._events.assign(data.events)
	session._elapsed_seconds = float(data.elapsed) / 1000.0
	if has_screen:
		var screen: TerminalDisplay = facility.terminal_session.screen_ui
		screen.brightness.set_value_no_signal(data.brightness)
		screen._set_brightness(data.brightness)
	var actor: OtisController = facility.get_node("Otis")
	for id in data.inspections:
		for record: Dictionary in data.inspections[id]:
			actor.knowledge.record_inspection(id, record)
