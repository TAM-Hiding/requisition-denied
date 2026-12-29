class_name AuroraPerception
extends Node
## Evidence enters through simulation events and a short-range optical sample.
## Memory stores catalog categories and world IDs. Dialogue cannot write facts.
signal opportunity(observation: Dictionary)

const FACT := {
	"module_dispensed": "A vehicle component arrived at the delivery pad.",
	"stock_dispensed": "A piece of structural stock arrived at the delivery pad.",
	"wheel_dispensed": "A wheel module arrived at the delivery pad.",
	"battery_dispensed": "A vehicle battery arrived at the delivery pad.",
	"fastener_installed": "A Uni-Bolt seated in the assembly.",
	"fastener_broken": "A fastener sheared.",
	"assembly_anchored": "A Uni-Bolt joined a workpiece to a fixed support.",
	"vehicle_seen": "A wheeled chassis is in view.",
	"vehicle_moving": "A wheeled chassis is moving.",
	"vehicle_overturned": "The wheeled chassis is tipped onto its side or back.",
	"crane_moving": "The overhead crane is travelling.",
	"crane_lifting": "A suspended load is rising with the crane hook.",
	"crane_failure": "There was an impact and a disturbance at the overhead crane.",
	"maintenance_complete": "Maintenance work was completed at the crane service panel.",
	"generator_started": "The auxiliary generator has started.",
	"panel_removed": "The generator service cover was removed.",
	"hammer_impact": "A hammer struck nearby.",
	"container_opened": "A storage compartment was opened.",
	"idle": "Otis has remained in place for an extended interval.",
	"contact": "Something physically displaced my chassis.",
	"investigation": "I examined the exterior of nearby workshop equipment.",
	"mechanical_noise": "A mechanical noise was audible nearby. Its cause was out of sight."
}
const MAJOR := ["crane_failure", "vehicle_overturned", "fastener_broken", "maintenance_complete", "assembly_anchored"]
const ROUTINE := ["module_dispensed", "stock_dispensed", "wheel_dispensed", "battery_dispensed", "hammer_impact", "fastener_installed", "mechanical_noise", "investigation"]
const IMMEDIATE_LIMIT := 32
const MEMORY_LIMIT := 16
const MEMORY_LIFETIME := 3600.0
const HISTORY_WINDOW := 180.0
const RELEVANCE_WINDOW := 12.0
const CRANE_HISTORY_WINDOW := 27.0
const SAMPLE_SECONDS := 1.0
const VIEW_RANGE := 11.0
const HEARING_RANGE := 8.0
const FIXED_IDS := ["", "@crane", "@otis", "@probe"]

const COUNTERS := {"received":0,"seen":0,"heard":0,"felt":0,"recorded":0,"opportunities":0,"habituated":0}
var counts := COUNTERS.duplicate()

var probe: AuroraProbe
var facility: Node
var recent: Array[Dictionary] = []
var memories: Array[Dictionary] = []
var sequence := 0
var clock := 0.0
var sample_at := 0.0
var _available := false
var _last_contact := 0.0
var _last_investigated := ""
var _last_crane_motion := ""
var _idle_seconds := 0.0
var _idle_anchor := Vector3.INF
var _vehicle_states := {}
var _vehicle_cursor := 0
var _tracked_cart: VehicleModule
var _cart_interest_until := 0.0
var _tick := -1
var _event_budget := 0

func setup(owner_probe: AuroraProbe) -> void:
	probe = owner_probe
	facility = probe.get_parent()
	_connect_sources.call_deferred()

func _connect_sources() -> void:
	facility.activity.connect(_activity)
	facility.fastening.bolt_installed.connect(_installed)
	facility.fastening.bolt_failed.connect(_broken)
	facility.scrap_supply.delivered.connect(_delivery)
	var crane: BridgeCrane = facility.overhead_crane
	if not crane:
		facility.get_node("InteractionUI").container_search.opened_container.connect(_container)
		_available = true
		return
	crane.maintenance.event_recorded.connect(_crane_failure)
	for component: MaintenanceComponent in crane.maintenance.components.values():
		component.repaired.connect(_maintenance)
	var generator: PlantSwitch = facility.plant[&"generator"]
	generator.operating_changed.connect(_generator_change)
	var panel: MechanicalMount = generator.assembly.mount(&"access_panel")
	panel.occupancy_changed.connect(_panel_change.bind(panel))
	facility.get_node("InteractionUI").container_search.opened_container.connect(_container)
	_available = true

func _active() -> bool:
	return _available and facility.world_ready and facility.pending_world.is_empty() and is_physics_processing()

func _activity(kind: String, point: Vector3) -> void:
	var categories := {"break": "fastener_broken", "hammer": "hammer_impact", "locker": "container_opened"}
	if categories.has(kind):
		_observe(categories[kind], point, null, kind != "locker")

func _installed(bolt: InstalledFastener) -> void:
	if not _active() or not is_instance_valid(bolt.a):
		return
	var anchored := bolt.a is StaticBody3D or bolt.b is StaticBody3D
	var subject := bolt.a if bolt.a is InteractableObject else bolt.b
	_observe("assembly_anchored" if anchored else "fastener_installed", bolt.head(), subject, true)

func _broken(bolt: InstalledFastener) -> void:
	if is_instance_valid(bolt.a):
		_observe("fastener_broken", bolt.head(), bolt.a, true)

func _delivery(part: InteractableObject) -> void:
	var category := "stock_dispensed"
	if part is VehicleModule:
		category = "module_dispensed"
		match part.module_kind:
			&"wheel": category = "wheel_dispensed"
			&"battery": category = "battery_dispensed"
	_observe(category, part.global_position, part)

func _crane_failure(event: Dictionary) -> void:
	# Use the actual location of the disturbance, never its service journal text.
	var crane: BridgeCrane = facility.overhead_crane
	var component := crane.maintenance.component(event.components[0])
	_observe("crane_failure", component.global_position, null, true, "@crane")

func _maintenance() -> void:
	var crane: BridgeCrane = facility.overhead_crane
	_observe("maintenance_complete", crane.maintenance.access_panel.global_position, null, false, "@crane")

func _generator_change(running: bool) -> void:
	if running:
		_observe("generator_started", facility.generator.global_position, facility.generator, true)

func _panel_change(panel: MechanicalMount) -> void:
	if panel.occupant == null:
		_observe("panel_removed", panel.global_position, facility.generator)

func _container(body: InteractableObject) -> void:
	if body.storage_owner == null:
		_observe("container_opened", body.global_position, body)

func _physics_process(delta: float) -> void:
	if not _active():
		return
	clock += delta
	if clock < sample_at:
		return
	sample_at = clock + SAMPLE_SECONDS
	while not recent.is_empty() and clock - float(recent.front().at) > HISTORY_WINDOW:
		recent.pop_front()
	for index in range(memories.size() - 1, -1, -1):
		if clock - float(memories[index].at) > MEMORY_LIFETIME:
			memories.remove_at(index)
	_sample_crane()
	_sample_vehicles()
	if probe.recover_until > _last_contact and probe.age - probe.recover_until < SAMPLE_SECONDS:
		_last_contact = probe.recover_until
		_record("contact", "@probe", "felt", probe.room(probe.global_position))
	_sample_idle()
	if probe.behavior == "Investigate" and probe.interest_priority == 0 and probe.global_position.distance_to(probe.attention) < 3.1:
		var key := probe.target_layout_id if not probe.target_layout_id.is_empty() else probe.target_name
		var entity := "layout:" + probe.target_layout_id + "/." if not probe.target_layout_id.is_empty() else ""
		if _last_investigated != key and _observe("investigation", probe.attention, null, false, entity):
			_last_investigated = key

func _sample_idle() -> void:
	var point := probe.actor.camera.global_position
	if probe.room(point) != probe.room(probe.global_position) or not _visible(point, probe.actor):
		_idle_seconds = 0
		_idle_anchor = Vector3.INF
		return
	if point.distance_to(_idle_anchor) > 0.14:
		_idle_anchor = point
		_idle_seconds = 0
		return
	var previous := _idle_seconds
	_idle_seconds += SAMPLE_SECONDS
	if previous < 45.0 and _idle_seconds >= 45.0:
		_observe("idle", point, probe.actor, false, "@otis")

func _sample_crane() -> void:
	var crane: BridgeCrane = facility.overhead_crane
	if not crane: return
	var category := ""
	var load_body := crane.rigged_body()
	var point := crane.hook.global_position
	var subject: PhysicsBody3D = crane.hook
	if is_instance_valid(load_body) and load_body.linear_velocity.y > 0.10 and crane.hook.linear_velocity.y > 0.10:
		category = "crane_lifting"
		point = load_body.global_position
		subject = load_body
	elif absf(crane.bridge.velocity) + absf(crane.trolley.velocity) > 0.20:
		category = "crane_moving"
	if category != _last_crane_motion and not category.is_empty():
		if not _observe(category, point, subject, false, "@crane"):
			return
	_last_crane_motion = category

func _sample_vehicles() -> void:
	var drive: VehicleDrive = facility.vehicle_drive
	var clusters := drive.commissioned_clusters
	for i in mini(3, clusters.size()):
		_vehicle_cursor %= clusters.size()
		var cluster := clusters[_vehicle_cursor]
		_vehicle_cursor += 1
		if not is_instance_valid(cluster) or cluster.is_queued_for_deletion() or probe.global_position.distance_squared_to(cluster.global_position) > VIEW_RANGE * VIEW_RANGE:
			continue
		var data := drive.configuration_cached(cluster)
		var chassis := data.root as RigidBody3D
		if not is_instance_valid(chassis) or data.wheels.is_empty():
			continue
		var entity := WorldEntities.id_for(cluster)
		var kind := _vehicle_state(data.wheels, chassis)
		var wheel := _nearest_wheel(data.wheels)
		if _vehicle_states.get(entity) == kind:
			if _tracked_cart == cluster and probe.age < _cart_interest_until and kind == "vehicle_moving" and probe.behavior in ["Investigate", "Observe"] and probe.target_name == "moving cart":
				if _visible(cluster.global_position, cluster) or _visible(wheel.global_position, wheel):
					probe.track_seen_cart(cluster.global_position)
			continue
		var last_visit := _remembered(kind, entity, probe.room(cluster.global_position))
		var novel := last_visit.is_empty() or clock - float(last_visit.at) > 90.0
		if _observe(kind, cluster.global_position, cluster, false, entity) or _observe(kind, wheel.global_position, wheel, false, entity):
			if _vehicle_states.size() >= IMMEDIATE_LIMIT and not _vehicle_states.has(entity):
				_vehicle_states.erase(_vehicle_states.keys()[0])
			_vehicle_states[entity] = kind
			if novel and kind == "vehicle_moving" and probe.consider_seen_cart(cluster.global_position):
				_tracked_cart = cluster
				_cart_interest_until = minf(probe.dwell_until, probe.age + 9.0)
			break

func _remembered(kind: String, entity: String, room: String) -> Dictionary:
	for entry in memories:
		if entry.kind == kind and entry.entity == entity and entry.room == room:
			return entry
	return {}

func _nearest_wheel(wheels: Array) -> VehicleModule:
	var nearest: VehicleModule = wheels[0]
	for i in range(1, mini(4, wheels.size())):
		var candidate: VehicleModule = wheels[i]
		if candidate.global_position.distance_squared_to(probe.global_position) < nearest.global_position.distance_squared_to(probe.global_position):
			nearest = candidate
	return nearest

func _vehicle_state(wheels: Array, body: RigidBody3D) -> String:
	# Custom builders can mount a control cluster sideways. Require agreement
	# among the sampled wheel mounts before reporting an overturned chassis.
	var sample_size := mini(4, wheels.size())
	var tipped := 0
	for i in sample_size:
		var wheel: VehicleModule = wheels[i]
		if wheel.global_basis.y.dot(Vector3.UP) < 0.42:
			tipped += 1
	if sample_size >= 2 and tipped == sample_size:
		return "vehicle_overturned"
	return "vehicle_moving" if body.linear_velocity.slide(Vector3.UP).length() > 0.40 else "vehicle_seen"

func _visible(point: Vector3, subject: Node3D) -> bool:
	var optic := probe.chassis.optic
	var direction := point - optic.global_position
	if direction.length_squared() > VIEW_RANGE * VIEW_RANGE or (-optic.global_basis.z).dot(direction.normalized()) < -0.16:
		return false
	var query := PhysicsRayQueryParameters3D.create(optic.global_position, point, AuroraProbe.WORLD, [probe.get_rid()])
	var hit := probe.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.position.distance_to(point) < 0.12:
		return true
	var surface := hit.collider as PhysicsBody3D
	if subject != null and surface != null:
		return surface == subject or FasteningSystem.logical_body(surface, hit.shape) == subject or subject.is_ancestor_of(surface)
	return false

func _observe(kind: String, point: Vector3, subject: Node3D, audible := false, entity := "") -> bool:
	counts.received += 1
	if not _active() or probe.global_position.distance_squared_to(point) > VIEW_RANGE * VIEW_RANGE:
		return false
	var witness_room: FacilityRoom = facility.location_at(probe.global_position)
	if witness_room == null or witness_room != facility.location_at(point):
		return false
	# Limit bursts from bulk dispensing or reference-cart construction in one tick.
	if _tick != Engine.get_physics_frames():
		_tick = Engine.get_physics_frames()
		_event_budget = 0
	if _event_budget >= 16:
		return false
	_event_budget += 1
	var source := "seen"
	if not _visible(point, subject):
		if not audible or probe.global_position.distance_to(point) > HEARING_RANGE:
			return false
		kind = "mechanical_noise"
		entity = ""
		source = "heard"
	elif entity.is_empty() and subject is InteractableObject:
		entity = WorldEntities.id_for(subject)
	return _record(kind, entity, source, probe.room(point))

func recently_saw(kinds: Array, room: String, seconds: float) -> bool:
	for i in range(recent.size() - 1, -1, -1):
		var event := recent[i]
		if clock - float(event.at) > seconds:
			break
		if event.room == room and event.source == "seen" and event.category in kinds:
			return true
	return false

func _record(kind: String, entity: String, source: String, room: String) -> bool:
	if room.is_empty(): return false
	if source == "felt":
		counts.received += 1
	counts[source] += 1
	var count := 1
	var since_last := INF
	var remembered := false
	var importance := 3 if kind in MAJOR else (1 if kind in ROUTINE else 2)
	for memory in memories:
		if memory.kind == kind and memory.entity == entity and memory.room == room:
			since_last = clock - float(memory.at)
			count = mini(255, int(memory.count) + 1)
			remembered = true
			# Ignore sensor echo inside one second, and recurring scans of identical scenery.
			if clock - float(memory.at) < (45.0 if kind == "investigation" else 1.0):
				counts.habituated += 1
				return false
			memory.count = count
			memory.at = clock
			break
	# A wheel delivery followed by a fresh joint, and the first motion of
	# recently assembled equipment, compete ahead of repeated installations.
	if source == "seen" and not remembered:
		if kind == "fastener_installed" and recently_saw(["wheel_dispensed", "battery_dispensed"], room, 45.0):
			importance = 3
		elif kind == "vehicle_moving" and recently_saw(["fastener_installed", "assembly_anchored"], room, 60.0):
			importance = 3
	if not remembered:
		var row := {"kind":kind, "entity":entity, "room":room, "count":1, "at":clock}
		_retain(row, importance)
	counts.recorded += 1
	sequence += 1
	var facts: Array[String] = [FACT[kind]]
	if count > 1:
		facts.append("I previously observed the same event here." if count == 2 else "I have observed this event here repeatedly.")
	if entity == "@crane" and source == "seen":
		if kind == "crane_failure" and not _remembered("maintenance_complete", entity, room).is_empty():
			facts.append("I previously observed maintenance at this crane.")
		elif kind == "maintenance_complete" and not _remembered("crane_failure", entity, room).is_empty():
			facts.append("I previously observed a disturbance at this crane.")
	if kind in ["vehicle_seen", "vehicle_moving"] and not _remembered("vehicle_overturned", entity, room).is_empty():
		var cluster := WorldEntities.resolve(facility, entity) as VehicleModule
		if is_instance_valid(cluster):
			var wheels: Array = facility.vehicle_drive.configuration_cached(cluster).get("wheels", [])
			var upright := wheels.size() >= 2
			for i in mini(4, wheels.size()):
				if wheels[i].global_basis.y.dot(Vector3.UP) < 0.75:
					upright = false
			if upright:
				facts.append("I previously observed this chassis tipped over. It is upright now.")
	var obs := {"observation_id":"obs-%d" % sequence, "category":kind, "facts":facts, "activity":_activity_summary(room),
		"source":source, "entity_id":entity, "significance":importance, "occurrences":count, "room":room, "at":clock}
	if recent.size() >= IMMEDIATE_LIMIT:
		recent.pop_front()
	recent.append(obs)
	# A burst can strengthen memory without repeatedly soliciting a line.
	if count <= 2 or count == 4 or (importance == 3 and since_last >= 30.0) or since_last >= 120.0:
		counts.opportunities += 1
		opportunity.emit(obs.duplicate(true))
	else:
		counts.habituated += 1
	return true

func _retain(row: Dictionary, importance: int) -> void:
	if memories.size() == MEMORY_LIMIT:
		var weakest := 0
		var low := INF
		for i in memories.size():
			var m := memories[i]
			var rank := (3 if m.kind in MAJOR else (1 if m.kind in ROUTINE else 2)) * 120.0 + float(m.at)
			if rank < low:
				low = rank
				weakest = i
		if importance * 120.0 + clock < low:
			return
		memories.remove_at(weakest)
	memories.append(row)

func _activity_summary(room: String) -> String:
	var kinds := {}
	for record in memories:
		if record.room == room and clock - float(record.at) < HISTORY_WINDOW:
			kinds[record.kind] = true
	if kinds.has("wheel_dispensed") and kinds.has("fastener_installed") and (kinds.has("battery_dispensed") or kinds.has("vehicle_seen")):
		return "Possible activity: vehicle construction, inferred from wheel delivery and fastening."
	if kinds.has("panel_removed") and kinds.has("generator_started"):
		return "Possible activity: generator servicing, inferred from cover removal and startup."
	return ""

func is_relevant(observation_id: String) -> bool:
	for i in range(recent.size()-1, -1, -1):
		var old := recent[i]
		if old.observation_id != observation_id:
			continue
		var window := RELEVANCE_WINDOW
		if old.source == "seen" and old.entity_id == "@crane" and old.category in ["maintenance_complete", "crane_failure"]:
			# An already completed, witnessed event can outlast a slow worker.
			# Supersede the whole account as soon as this crane changes again.
			window = CRANE_HISTORY_WINDOW
			for j in range(i + 1, recent.size()):
				var newer := recent[j]
				if newer.entity_id == old.entity_id and newer.category in ["crane_failure", "maintenance_complete"]:
					return false
		return clock - float(old.at) <= window and old.room == probe.room(probe.global_position) and _entity_present(old.entity_id) and _still_happening(old)
	return false

func _still_happening(old: Dictionary) -> bool:
	if old.category in ["vehicle_moving", "vehicle_overturned", "vehicle_seen"]:
		var cluster := WorldEntities.resolve(facility, old.entity_id) as VehicleModule
		if cluster == null:
			return false
		var data: Dictionary = facility.vehicle_drive.configuration_cached(cluster)
		var chassis := data.get("root") as RigidBody3D
		if not is_instance_valid(chassis) or data.wheels.is_empty() or _vehicle_state(data.wheels, chassis) != old.category:
			return false
		var wheel := _nearest_wheel(data.wheels)
		return _visible(cluster.global_position, cluster) or _visible(wheel.global_position, wheel)
	var crane: BridgeCrane = facility.overhead_crane
	match old.category:
		"crane_lifting":
			var load_body := crane.rigged_body()
			return is_instance_valid(load_body) and load_body.linear_velocity.y > 0.10 and crane.hook.linear_velocity.y > 0.10 and _visible(load_body.global_position, load_body)
		"crane_moving":
			return absf(crane.bridge.velocity) + absf(crane.trolley.velocity) > 0.20 and _visible(crane.hook.global_position, crane.hook)
		"idle":
			return probe.actor.camera.global_position.distance_to(_idle_anchor) <= 0.14 and _visible(probe.actor.camera.global_position, probe.actor)
	return true

func _entity_present(id: String) -> bool:
	if id in FIXED_IDS:
		return true
	# Only accept inventory and stock identities; never resolve saved arbitrary node paths.
	var known: Dictionary = facility.get_meta(WorldEntities.AUTHORED, {})
	if id.begins_with("layout:") and id.ends_with("/."):
		var key := id.trim_prefix("layout:").trim_suffix("/.")
		return facility.get_node("InteractionUI").layout_editor.workspace.items.has(key)
	if not known.has(id) and WorldEntitySchema.stock_serial(id) == 0:
		return false
	return is_instance_valid(WorldEntities.resolve(facility, id))

func persistent_state() -> Dictionary:
	var items := []
	for row in memories:
		items.append({"kind":row.kind, "entity":row.entity, "room":row.room, "count":row.count, "age":clampf(clock-float(row.at), 0, MEMORY_LIFETIME)})
	return {"records":items}

static func valid_state(value: Variant, rooms: Array = ["hall", "chamber"]) -> bool:
	if not value is Dictionary or not value.get("records") is Array or value.records.size() > MEMORY_LIMIT:
		return false
	var seen := {}
	for row in value.records:
		if not row is Dictionary or row.size() != 5 or not row.get("kind") is String or not FACT.has(row.kind) or not row.get("entity") is String or row.entity.length() > 96:
			return false
		if row.get("room") not in rooms or not WorldEntitySchema.integer(row.get("count"), 1, 255) or not WorldPersistence.number(row.get("age"), 0.0, MEMORY_LIFETIME):
			return false
		var key := JSON.stringify([row.kind, row.entity, row.room])
		if seen.has(key):
			return false
		seen[key] = true
	return true

func restore_state(state: Dictionary, rooms: Array = ["hall", "chamber"]) -> void:
	memories.clear()
	recent.clear()
	_vehicle_states.clear()
	_tracked_cart = null
	_cart_interest_until = 0
	counts = COUNTERS.duplicate()
	_last_investigated = ""
	_last_crane_motion = ""
	_last_contact = probe.recover_until
	_idle_seconds = 0.0
	_idle_anchor = Vector3.INF
	if not valid_state(state, rooms):
		return
	for row in state.records:
		if _entity_present(row.entity) and row.age < MEMORY_LIFETIME:
			memories.append({"kind":row.kind, "entity":row.entity, "room":row.room, "count":int(row.count), "at":clock-float(row.age)})

func diagnostics() -> String:
	var latest := "none" if recent.is_empty() else String(recent.back().category) + " (" + String(recent.back().source) + ")"
	return "Observation: %s | Target: %s | Recent %d/%d | Memory %d/%d\n%s" % [latest, probe.target_name.left(64), recent.size(), IMMEDIATE_LIMIT, memories.size(), MEMORY_LIMIT, _activity_summary(probe.room(probe.global_position))]
