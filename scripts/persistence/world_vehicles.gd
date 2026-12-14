class_name WorldVehicles
extends RefCounted
## Format v1 extension. The fastening graph owns assembly membership; an occupied seat also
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
	if not data.get("seated_neutral",false) is bool:
		return "Invalid seated Neutral selection."
	var seat_controller: Dictionary = rows.get(data.occupied_cluster,{})
	if data.get("seated_neutral",false) and (data.seat.is_empty() or seat_controller.get("parking_brake",false) or seat_controller.get("park_after_stop",false)):
		return "Seated Neutral requires an occupied, unparked controller."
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
	# WorldConnections already verified that every member reaches its declared
	# solver root through retained fasteners. Broken fasteners are only history.
	var roots := {}
	for link: Dictionary in world.connections.bolts + world.connections.get("welding", {}).get("welds", []) + world.connections.get("latches",[]):
		if not link.broken:
			roots[link.a] = link.root
			roots[link.b] = link.root
	# Controller authority crosses valid hinges. Physical velocity and
	# positional checks still use the seat's own rigid island.
	var domains := control_domains(roots,rows)
	var controller_counts := {}
	var wheeled := {}
	for id: String in roots:
		var component: Dictionary = rows.get(id,{})
		if component.get("kind") != "vehicle_module": continue
		var root: String = domains[roots[id]]
		if component.definition == "veh_cluster":
			controller_counts[root] = int(controller_counts.get(root,0))+1
		elif String(component.definition).begins_with("veh_wheel_"):
			wheeled[root] = true
	for id in rows:
		if not rows[id].get("park_after_stop",false): continue
		var root: String = domains.get(roots.get(id,""),"")
		if controller_counts.get(root,0)!=1 or not wheeled.has(root):
			return "Pending Park requires one connected controller and a powered wheel: " + id
	if data.seat.is_empty():
		return "" if data.occupied_cluster.is_empty() else "Vehicle controller recorded without an occupied seat."
	var seat: String = data.seat
	var cluster: String = data.occupied_cluster
	if not _recipe(rows, seat, "veh_seat") or rows[seat].where != "world":
		return "Occupied vehicle seat is missing or has another owner: " + seat
	if not _recipe(rows, cluster, "veh_cluster") or rows[cluster].where != "world":
		return "Occupied vehicle has no valid control cluster: " + cluster
	if not roots.has(seat) or not roots.has(cluster) or domains[roots[seat]] != domains[roots[cluster]]:
		return "Occupied seat and controller are no longer in the same physical assembly."
	var body: Dictionary = rows.get(roots[seat], {})
	if body.is_empty():
		return "Occupied vehicle must have a physical chassis root."
	var seat_pose: Transform3D = InventoryItem.parse_pose(rows[seat].pose)
	if seat_pose.basis.y.dot(Vector3.UP) < VehicleOperation.MIN_SEAT_UP_DOT:
		return "Occupied vehicle seat is no longer upright."
	if WorldEntities.vector(body.linear_velocity).length() >= VehicleOperation.MAX_SEAT_LINEAR_MPS or WorldEntities.vector(body.angular_velocity).length() >= VehicleOperation.MAX_SEAT_ANGULAR_RADPS:
		return "Stop the occupied vehicle before saving."
	for id: String in roots:
		if id != cluster and domains[roots[id]] == domains[roots[seat]] and _recipe(rows, id, "veh_cluster"):
			return "Occupied seat has conflicting controllers in its assembly."
	return ""

static func control_domains(roots: Dictionary, rows: Dictionary) -> Dictionary:
	var neighbors := {}
	for id in rows:
		var row: Dictionary = rows[id]
		if row.source != "link": continue
		var a: String = roots.get(id,id)
		var b: String = roots.get(row.cartridge,row.cartridge)
		if not neighbors.has(a): neighbors[a] = []
		if not neighbors.has(b): neighbors[b] = []
		neighbors[a].append(b)
		neighbors[b].append(a)
	var domains := {}
	for root in roots.values():
		if domains.has(root): continue
		var pending := [root]
		while not pending.is_empty():
			var next: String = pending.pop_back()
			if domains.has(next): continue
			domains[next] = root
			pending.append_array(neighbors.get(next,[]))
	return domains

static func _recipe(rows: Dictionary, id: String, recipe: String) -> bool:
	var row: Dictionary = rows.get(id, {})
	return row.get("kind") == "vehicle_module" and row.get("definition") == recipe

static func restore(facility: Node, data: Dictionary, records: Dictionary) -> String:
	facility.vehicle_drive.refresh()
	# Earlier formats had no brake selector. Only engage a stationary old
	# assembly after confirming a tire is on a surface at the saved pose.
	for id in records:
		var row: Dictionary = records[id]
		if row.definition != "veh_cluster": continue
		var cluster := WorldEntities.resolve(facility,id) as VehicleModule
		if row.get("park_after_stop",false):
			if not facility.vehicle_drive.set_parking_brake(cluster,true):
				return "Pending Park requires a connected wheel and controller: " + id
			continue
		if row.has("parking_brake"): continue
		var cfg: Dictionary = facility.vehicle_drive.configuration(cluster)
		var root := cfg.root as RigidBody3D
		if root == null or root.freeze or root.has_meta(CraneRigging.ATTACHED_META): continue
		if root.linear_velocity.length()>VehicleDrive.PARK_LINEAR_LIMIT or root.angular_velocity.length()>VehicleDrive.PARK_ANGULAR_LIMIT: continue
		for wheel: VehicleModule in cfg.wheels:
			var up := wheel.global_basis.y.normalized()
			var ray := PhysicsRayQueryParameters3D.create(wheel.global_position+up*0.005,
				wheel.global_position-up*(wheel.wheel_radius+0.01),1,[root.get_rid()])
			var hit := root.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and up.dot(hit.normal)>0.55:
				facility.vehicle_drive.set_parking_brake(cluster,true)
				break
	return facility.vehicle_operation.restore(data)
