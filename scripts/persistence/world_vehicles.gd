class_name WorldVehicles
extends RefCounted
## Format v1 extension. Bolts own assembly membership; an occupied seat also
## records its controller ID so a broken connection cannot silently move Otis.
const EMPTY := {"seat":"", "occupied_cluster":"", "camera":"exterior", "assignments":[]}

static func capture(facility: Node) -> Dictionary:
	var operation: VehicleOperation = facility.vehicle_operation
	var issue: String = operation.save_issue()
	if not issue.is_empty():
		return {"issue":issue, "retryable":true}
	var data: Dictionary = operation.capture()
	data.occupied_cluster = ""
	if data.seat != "":
		var seat := WorldEntities.resolve(facility, data.seat)
		var config: Dictionary = facility.vehicle_drive.configuration(seat)
		var cluster := config.get("cluster") as InteractableObject
		if cluster == null:
			return {"issue":"Vehicle seat lost its connected control cluster. Leave the seat before saving.", "retryable":true}
		data.occupied_cluster = WorldEntities.id_for(cluster)
	return data

static func occupied(world: Dictionary) -> bool:
	var data: Variant = world.get("vehicles")
	return data is Dictionary and data.get("seat") is String and not data.seat.is_empty()

static func validate(world: Dictionary) -> String:
	var rows: Dictionary = world.entities.records
	if not world.has("vehicles"):
		for row: Dictionary in rows.values():
			if row.kind == "vehicle_module":
				return "Vehicle components require an operating-state record."
		return ""
	var data: Variant = world.vehicles
	if not data is Dictionary or not data.get("seat") is String or not data.get("occupied_cluster") is String or data.get("camera") not in ["exterior", "first"]:
		return "Invalid vehicle operator seat or camera mode."
	var tasks: Variant = data.get("assignments")
	if not tasks is Array or tasks.size() > rows.size():
		return "Invalid autonomous assignment list."
	var assigned := {}
	for task: Variant in tasks:
		if not task is Dictionary or not task.get("cluster") is String:
			return "Autonomous assignment is missing its control cluster."
		var id: String = task.cluster
		if not _recipe(rows, id, "veh_cluster") or assigned.has(id):
			return "Invalid or repeated vehicle controller assignment: " + id
		if task.get("mode") not in ["follow", "go"] or not task.get("paused") is bool or not WorldEntitySchema.valid_vec(task.get("target")):
			return "Invalid vehicle assignment mode, destination or pause state: " + id
		assigned[id] = true
	if data.seat.is_empty():
		return "" if data.occupied_cluster.is_empty() else "Vehicle controller recorded without an occupied seat."
	var seat: String = data.seat
	var cluster: String = data.occupied_cluster
	if not _recipe(rows, seat, "veh_seat") or rows[seat].where != "world":
		return "Occupied vehicle seat is missing or has another owner: " + seat
	if not _recipe(rows, cluster, "veh_cluster") or rows[cluster].where != "world":
		return "Occupied vehicle has no valid control cluster: " + cluster
	# WorldConnections already verified that every member reaches its declared
	# solver root through retained fasteners. Broken fasteners are only history.
	var roots := {}
	for bolt: Dictionary in world.connections.bolts:
		if not bolt.broken:
			roots[bolt.a] = bolt.root
			roots[bolt.b] = bolt.root
	if not roots.has(seat) or roots[seat] != roots.get(cluster):
		return "Occupied seat and controller are no longer in the same bolted assembly."
	var body: Dictionary = rows.get(roots[seat], {})
	if body.is_empty():
		return "Occupied vehicle must have a physical chassis root."
	var seat_pose: Transform3D = InventoryItem.parse_pose(rows[seat].pose)
	if seat_pose.basis.y.dot(Vector3.UP) < VehicleOperation.MIN_SEAT_UP_DOT:
		return "Occupied vehicle seat is no longer upright."
	if WorldEntities.vector(body.linear_velocity).length() >= VehicleOperation.MAX_SEAT_LINEAR_MPS or WorldEntities.vector(body.angular_velocity).length() >= VehicleOperation.MAX_SEAT_ANGULAR_RADPS:
		return "Stop the occupied vehicle before saving."
	for id: String in roots:
		if id != cluster and roots[id] == roots[seat] and _recipe(rows, id, "veh_cluster"):
			return "Occupied seat has conflicting controllers in its assembly."
	return ""

static func _recipe(rows: Dictionary, id: String, recipe: String) -> bool:
	var row: Dictionary = rows.get(id, {})
	return row.get("kind") == "vehicle_module" and row.get("definition") == recipe

static func restore(facility: Node, data: Dictionary) -> String:
	facility.vehicle_drive.refresh()
	return facility.vehicle_operation.restore(data)
