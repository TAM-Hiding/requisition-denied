extends RefCounted
## Checkpoint data belongs to exactly one department revision. Files binds it
## to the immutable document. Rebuild architecture and initial articles first,
## then restore existing instances, their owners, physical links and actors.
const Kit = preload("res://scripts/builder/kit.gd")
const VERSION := 1
const WAKE_VERSION := 2

# The trusted set is derived from runtime construction, never from the file.
static func _profile(doc: Dictionary) -> Dictionary:
	var result := {"RD018-AURORA":"object", "RD016-UHOL":"socket"}
	for item: Dictionary in doc.items:
		if item.kind == "terminal": result["RD-TERM-001"] = "object"
	return result

static func _serials(doc: Dictionary) -> Dictionary:
	var result := {}
	for item in Kit.articles(doc):
		result[item.id] = "RD-SCRAP-%d" % (1+result.size())
	return result

static func _doors(doc: Dictionary, data: Dictionary) -> String:
	var hinges: Variant = data.environment.get("doors")
	if not hinges is Dictionary: return "Missing locker hinge table."
	var count := 0
	for item: Dictionary in doc.items:
		if item.kind in ["storage_cabinet","lockers"]:
			count += 1
			var issue := WorldEnvironmentState.validate_hinges(hinges,item.id)
			if not issue.is_empty(): return issue
	if hinges.size()!=count: return "Hinge refers to missing furniture."
	count = 0
	for link: Dictionary in doc.links:
		if link.kind == "door":
			count += 1
			if not data.doors.get(link.id) is bool: return "Missing sliding door %s." % link.id
	if data.doors.size()!=count: return "Sliding door refers to a missing opening."
	return ""

static func _equipment(doc: Dictionary, data: Dictionary) -> String:
	var profile := _profile(doc)
	var e: Dictionary = data.entities
	var issue := WorldEntitySchema.validate(e,profile)
	if not issue.is_empty(): return issue
	if not e.removed.is_empty() or e.has("grapple_lane"):
		return "Test saves do not support removed fixtures or grapple lanes."
	if data.items != _serials(doc): return "Article serials do not match this design."
	for item in Kit.articles(doc):
		var row: Dictionary = e.records.get(data.items[item.id],{})
		if row.get("definition")!=Kit.recipe(item):
			return "Missing article or incorrect stock recipe on %s." % item.id
	if e.records.size()!=profile.size()+data.items.size():
		return "Test saves do not support additional articles from outside the design."
	var joints: Dictionary = data.connections
	if joints.has("crane") or joints.has("welding"):
		return "Test saves do not support Hall crane or weld records."
	# The Hall reader has a fixed surface catalog. A department has its own
	# generated collision datums, resolved again against the live shell.
	var anchors := {}
	for item: Dictionary in doc.items:
		if item.kind in LayoutPlaceholder.FASTENABLE_TABLES:
			anchors["layout:%s/PlaceholderCollision" % item.id] = true
	if joints.get("bolts") is Array:
		for bolt in joints.bolts:
			if not bolt is Dictionary: return "Invalid bolt."
			for k in ["a","b","root"]:
				var id: Variant = bolt.get(k)
				if id is String and id.begins_with("fixed:"): anchors[id] = true
	var endpoints := e.duplicate()
	endpoints.layout_anchors = anchors
	issue = WorldConnections.validate_joints(joints,endpoints)
	if not issue.is_empty(): return issue
	return WorldRobotics.validate(data)

static func validate_data(doc: Dictionary, data: Dictionary) -> String:
	var expected := VERSION
	for r: Dictionary in doc.rooms:
		if r.get("wake",false):
			expected = WAKE_VERSION
			var saved: Variant = data.get("wake")
			if not saved is Dictionary or saved.get("room")!=r.id or not saved.get("service") is Dictionary:
				return "Missing wake room or service manifest."
			var manifest_issue: String = preload("res://scripts/awakening/service.gd").validate_manifest(doc,saved.service)
			if manifest_issue!="": return manifest_issue
			if not saved.get("start") is String or not saved.get("gravity") is bool or not saved.get("consumed") is bool or saved.gravity!=saved.consumed:
				return "Cannot restore a transient power cycle."
			var start := preload("res://scripts/builder/plan.gd").get_record(doc,str(saved.get("start","")))
			if not saved.gravity and (not start.get("floating",false) or start.get("kind")!="spawn" or start.get("room")!=r.id):
				return "Missing airborne start."
	if not WorldEntitySchema.integer(data.get("version"),expected,expected):
		return "Unsupported test checkpoint version."
	for key in ["entities","environment","doors","connections","items","administration"]:
		if not data.get(key) is Dictionary: return "Missing test checkpoint section %s." % key
	var rooms := []
	for room: Dictionary in doc.rooms: rooms.append(room.id)
	var issue := WorldEnvironmentState.validate_actors(data.environment,false,rooms,rooms)
	if issue.is_empty(): issue = _doors(doc,data)
	if issue.is_empty(): issue = _equipment(doc,data)
	if issue.is_empty() and expected==WAKE_VERSION:
		if data.wake.has("links"):
			issue = ProbeRemote.validate_links(data.wake.links,data.entities.records)
		if issue.is_empty():
			issue = preload("res://scripts/awakening/press_stock.gd").validate_owners(data)
	if issue.is_empty(): issue = WorldAdministration.validate(data.administration)
	return issue

static func validate(world: Node3D, doc: Dictionary, data: Dictionary) -> String:
	var issue := validate_data(doc,data)
	if not issue.is_empty(): return issue
	for key in ["otis","aurora"]:
		var row: Dictionary = data.environment[key]
		var pose: Transform3D = InventoryItem.parse_pose(row.pose)
		var room: FacilityRoom = world.location_at(pose.origin)
		if room==null or row.room!=room.room_id:
			return "Saved %s pose is outside %s." % [key,row.room]
	for id in data.items:
		var article: Node = world.builder_items.get(id)
		if WorldEntities.id_for(article)!=data.items[id] or WorldEntities.resolve(world,data.items[id])!=article:
			return "Missing or ambiguous article %s." % id
		var probe: Dictionary = data.entities.records[data.items[id]].get("probe",{})
		if probe.has("support") and not WorldEntities.resolve(world,probe.support) is PhysicsBody3D:
			return "Missing OP/01 support for %s." % id
	for bolt: Dictionary in data.connections.bolts:
		for k in ["a","b","root"]:
			var id: String = bolt[k]
			if id.begins_with("fixed:") and not WorldFixedAnchors.resolve(world,id):
				return "Missing or ambiguous bolt surface %s." % id
	return ""

static func capture(world: Node3D, doc: Dictionary) -> Dictionary:
	if not world.world_ready: return {"error":"Wait for the department to finish loading."}
	if world.wake:
		var reason: String = world.wake.refusal()
		if reason!="": return {"error":reason}
	var actor: OtisController = world.get_node("Otis")
	if actor.placement.is_active() or actor.equipment.dumping or actor.equipment.placing or actor.locomotion.climbing:
		return {"error":"Finish climbing or placing equipment before saving."}
	if actor.physical_grip.active: return {"error":"Release the physical grip before saving."}
	if world.get_node("InteractionUI").probe_remote.active() or world.optics.active():
		return {"error":"Exit pilot mode before saving."}
	if is_instance_valid(world.terminal_session) and world.terminal_session.active:
		return {"error":"Leave the terminal before saving."}
	for body: Node3D in [actor,world.aurora]:
		if world.location_at(body.global_position)==null:
			return {"error":"%s is outside the mapped department." % body.name}
	var doors := {}
	for id in world.builder_doors:
		var door: Node = world.builder_doors[id]
		if door.moving: return {"error":"Wait for sliding door %s to stop." % id}
		doors[id] = door.opened
	if not world.fastening.failed_welds.is_empty(): return {"error":"Cannot save failed welds in Builder."}
	for joint in world.fastening.connections:
		if not joint.welds.is_empty(): return {"error":"Cannot save welds in Builder."}
	var entities := WorldEntities.capture(world,_profile(doc))
	if entities.has("issue"): return {"error":entities.issue}
	var environment := WorldEnvironmentState.capture_actors(world)
	if environment.has("issue"): return {"error":environment.issue}
	var connections := WorldConnections.capture_joints(world)
	if connections.has("error"): return connections
	var data := {"version":VERSION,"robotics_version":1,"items":_serials(doc),
		"doors":doors,"entities":entities,"environment":environment,"connections":connections,
		"administration":WorldAdministration.capture(world)}
	if world.wake:
		data.version = WAKE_VERSION
		data.wake = world.wake.snapshot()
	var issue := validate(world,doc,data)
	return data if issue.is_empty() else {"error":issue}

# Kinematic leaves take one physics step to reach their target in Jolt.
# Apply them before staging equipment or checking a saved pose in the doorway.
static func stage_doors(world: Node3D, doc: Dictionary, data: Dictionary) -> String:
	var issue := validate_data(doc,data)
	if not issue.is_empty(): return issue
	for id in data.doors:
		if not world.builder_doors.has(id): return "Missing generated sliding door %s." % id
		world.builder_doors[id].set_open(data.doors[id])
	return ""

static func restore(world: Node3D, doc: Dictionary, data: Dictionary) -> String:
	var issue := validate(world,doc,data)
	if not issue.is_empty(): return issue
	var environment: Dictionary = data.environment
	WorldEnvironmentState.restore_hinges(world,environment.doors)
	issue = WorldEntities.restore(world,data.entities,_profile(doc))
	if issue.is_empty(): issue = WorldConnections.restore_joints(world,data.connections)
	var rooms := []
	for room: Dictionary in doc.rooms: rooms.append(room.id)
	if issue.is_empty(): issue = WorldEnvironmentState.restore(world,environment,false,rooms)
	if not issue.is_empty(): return issue
	var saved: Transform3D = InventoryItem.parse_pose(environment.otis.pose)
	if world.get_node("Otis").global_position.distance_to(saved.origin)>.0001:
		return "Saved Otis position in %s is obstructed." % environment.otis.room
	WorldAdministration.restore(world,data.administration,is_instance_valid(world.terminal_session))
	for id: String in data.entities.records:
		var row: Dictionary = data.entities.records[id]
		if not row.has("probe"): continue
		var probe := WorldEntities.resolve(world,id) as ObservationProbe
		probe.restore_state(world,row.probe)
		if row.probe.has("support") and (probe.support==null or probe.mode!=row.probe.mode):
			return "Cannot restore OP/01 support for %s." % id
	return ""
