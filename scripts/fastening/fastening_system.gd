class_name FasteningSystem
extends Node3D

signal bolt_installed(bolt: InstalledFastener)
signal bolt_failed(bolt: InstalledFastener)
## The logical graph owns fastener records. Each connected island has one
## simulated collider and no internal physics joints.
const REACH := 0.1524
const EXPOSED_TIP := 0.010
const TIP_LENGTH := 0.006
const SHEARED_LENGTH := 0.015
const HEAD_FACE_OFFSET := 0.008
const MAX_GAP := 0.025
const PROBE_LAYER := 8
const SUPPORT_FACE := &"compound_support_face"
var connections: Array[FastenerConnection] = []
var next_weld := 1
var failed_welds: Array[WeldSegment] = []
var failed: Array[InstalledFastener] = []
var last_seating_mm := 0.0
var last_seating_degrees := 0.0
var last_failed_group := 0
var last_load := 0.0
var load_debug := false
var topology_revision := 0
# Includes reinforcing bolts that leave island topology intact.
var connection_revision := 0
var visual_scale := 1.0
var _next_bolt := 1
var _issued := {}
var _installed := {}
var _next_group := 1
var _roots := {}
var _followers := {}
var _root_masses := {}
var _payload_centers := {}
var _contact_roots: Array[PhysicsBody3D] = []
var _copies: Array[CollisionShape3D] = []
var _proxies: Array[StaticBody3D] = []

func create_round(grade: FastenerGrade) -> InstalledFastener:
	var bolt := InstalledFastener.new()
	bolt.id = _next_bolt
	bolt.grade = grade
	_next_bolt += 1
	_issued[bolt.id] = weakref(bolt)
	return bolt

func compatible(body: PhysicsBody3D, actor: PhysicsBody3D = null) -> bool:
	if not usable_body(body) or body.has_meta(&"no_fasteners"):
		return false
	if body is InteractableObject:
		if body.fastened and not assembly_available(body):
			return false
		var controlled: bool = actor is OtisController and body.state == InteractableObject.State.CARRIED \
			and body.support_carrier == actor
		return (body.state == InteractableObject.State.WORLD or controlled) and not body is FasteningTool \
			and (not body is MechanicalComponent or not is_instance_valid(body.seating_mount))
	return body is StaticBody3D

func usable_body(body: Variant) -> bool:
	return is_instance_valid(body) and body.is_inside_tree() and not body.is_queued_for_deletion()

func valid_round(bolt: InstalledFastener) -> bool:
	return bolt != null and _issued.has(bolt.id) and _issued[bolt.id].get_ref() == bolt \
		and bolt.grade != null and is_finite(bolt.grade.strength) and bolt.grade.strength > 0.0

func anchored(body: PhysicsBody3D) -> bool:
	return body is StaticBody3D or (body is InteractableObject and body.mobility() == ObjectDefinition.Mobility.FIXED)

func structural_anchor(body: PhysicsBody3D) -> PhysicsBody3D:
	var support := connected_root(body)
	return support if support != null and anchored(support) else null

func cast(from: Vector3, to: Vector3, exclusions: Array[RID] = [], inside := false,
		mask := 1 | PROBE_LAYER | PrecisionPlacement.WORKPIECE_LAYER) -> Dictionary:
	var params := PhysicsRayQueryParameters3D.create(from, to, mask, exclusions)
	params.hit_from_inside = inside
	return get_world_3d().direct_space_state.intersect_ray(params)

## A second bolt inside one rigid island is legal. Bridging a bearing
## or combining two independently simulated shafts is not.
func joint_conflict(a: PhysicsBody3D,b: PhysicsBody3D) -> bool:
	var left := physics_root(a)
	var right := physics_root(b)
	if left == right: return false
	if left.has_meta(&"oem_cartridge") and (anchored(right) or right.has_meta(&"oem_cartridge")): return true
	if right.has_meta(&"oem_cartridge") and anchored(left): return true
	return b in articulated_members(a)

func mounting_hit(body: PhysicsBody3D, hit: Dictionary) -> bool:
	if not body.has_meta(&"oem_cartridge"): return true
	var collider: PhysicsBody3D = hit.collider
	var owner := collider.shape_owner_get_owner(collider.shape_find_owner(hit.shape))
	return owner != null and owner.has_meta(&"oem_pad")

# The tool drills along the face normal. Allow an oblique sight line under
# overhanging equipment only onto the broad face of a real mounting pad.
# The original first hit, side walls and all backing tests remain authoritative.
static func approach_valid(hit: Dictionary,forward: Vector3) -> bool:
	var cosine: float = hit.normal.dot(-forward)
	if cosine >= .5: return true
	if cosine < cos(deg_to_rad(72.0)): return false
	var body: PhysicsBody3D = hit.collider
	var shape := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
	if not shape or not shape.has_meta(&"oem_pad") or not shape.shape is BoxShape3D: return false
	var size: Vector3 = shape.shape.size
	return absf(hit.normal.dot(shape.global_basis[size.min_axis_index()])) > .999

func probe(origin: Vector3, direction: Vector3, reach: float, actor: PhysicsBody3D = null) -> Dictionary:
	if not origin.is_finite() or not direction.is_finite() or direction.is_zero_approx() or not is_finite(reach) or reach <= 0.0:
		return {"issue": "NO TARGET SURFACE"}
	sync_probes()
	var workpiece: InteractableObject = null
	if actor is OtisController:
		workpiece = actor.placement.fastening_workpiece()
		if is_instance_valid(workpiece):
			if workpiece.state != InteractableObject.State.CARRIED or workpiece.support_carrier != actor \
					or (workpiece.collision_layer & PrecisionPlacement.WORKPIECE_LAYER) == 0:
				return {"issue": "HELD WORKPIECE UNAVAILABLE"}
			# A carried rigid body is frozen, but precision placement can write
			# its pose before Godot flushes the transform to Jolt.
			sync_body_transform(workpiece)
	var exclude: Array[RID] = []
	if actor is OtisController:
		exclude = actor.physical_tool_exclusions()
	elif actor != null:
		exclude.append(actor.get_rid())
	for root in _roots.values():
		if not usable_body(root):
			continue
		var rid: RID = root.get_rid()
		if not exclude.has(rid):
			exclude.append(rid)
	var forward := direction.normalized()
	var hit := cast(origin, origin + forward * reach, exclude)
	if hit.is_empty():
		return {"issue": "NO PRIMARY SURFACE · AIM AT WORKPIECE"} if workpiece != null else {"issue": "NO TARGET SURFACE"}
	var first := hit.collider as PhysicsBody3D
	var a := logical_body(first)
	var result := {"issue": "INVALID SURFACE", "a": a, "point": hit.position, "normal": hit.normal}
	if not is_instance_valid(a) or not compatible(a, actor) or not mounting_hit(a,hit):
		return result
	if not approach_valid(hit,forward):
		result.issue = "INVALID APPROACH DIRECTION"
		return result
	# The normal sets the drilling direction. Use the exit face and second hit
	# to enforce both usable length and proximity between the workpieces.
	var inward: Vector3 = -hit.normal
	exclude.append(first.get_rid())
	var entry: Vector3 = hit.position
	var backing := cast(entry + inward * 0.0005, entry + inward * 2.0, exclude, true)
	if backing.is_empty():
		result.issue = "NO SECONDARY MATERIAL"
		return result
	var b := logical_body(backing.collider)
	result.b = b
	result.depth = entry.distance_to(backing.position)
	result.backing = backing.position
	if not is_instance_valid(b) or b == a or not compatible(b, actor) or not mounting_hit(b,backing):
		result.issue = "FASTENER OBSTRUCTED"
		return result
	if joint_conflict(a,b):
		result.issue = "KEEP ARTICULATED JOINTS FREE"
		return result
	if anchored(a) and anchored(b):
		result.issue = "INVALID SURFACE · BOTH BODIES FIXED"
		return result
	if result.depth < 0.002:
		result.issue = "FASTENER OBSTRUCTED"
		return result
	if result.depth > REACH - 0.006:
		result.issue = "FASTENER TOO SHORT"
		return result
	# Backcast with only the primary included. An inside hit also permits
	# slightly overlapping workpieces at their collision margins.
	var reverse_exclude := exclude.duplicate()
	reverse_exclude.erase(first.get_rid())
	reverse_exclude.append(backing.rid)
	var exit := cast(backing.position, entry - inward * 0.005, reverse_exclude, true)
	# Preserve measured material boundaries on a failed contact too.
	# Never quote an air gap if the reverse ray struck a different part.
	if exit.is_empty() or exit.rid != first.get_rid():
		result.issue = "NO SECONDARY MATERIAL IN CONTACT"
		return result
	result.exit = exit.position
	result.gap = exit.position.distance_to(backing.position)
	if result.gap > MAX_GAP:
		result.issue = "NO SECONDARY MATERIAL IN CONTACT"
		return result
	result.exit_normal = exit.normal
	result.back_normal = backing.normal
	result.flat_faces = FastenerSeating.planar(exit) and FastenerSeating.planar(backing)
	result.backing_rid = backing.rid
	for body in [a, b]:
		if body is InteractableObject and body.state == InteractableObject.State.CARRIED:
			if not actor is OtisController or not actor.placement.can_handoff_workpiece(body):
				result.issue = "WORKPIECE NEEDS CLEARANCE"
				return result
	if connections.any(func(group: FastenerConnection) -> bool:
		return group.bolts.any(func(bolt: InstalledFastener) -> bool:
			return record_matches(group, bolt) and usable_body(bolt.a) and bolt.head().distance_to(entry) < 0.025)):
		result.issue = "FASTENER OBSTRUCTED"
		return result
	var root_a := physics_root(a) as RigidBody3D
	var root_b := physics_root(b) as RigidBody3D
	if root_a != null and root_b != null and root_a != root_b and not anchored(root_a) and not anchored(root_b) \
			and (root_a.has_meta(CraneRigging.ATTACHED_META) or root_b.has_meta(CraneRigging.ATTACHED_META)) \
			and root_a.mass + root_b.mass > BridgeCrane.NOMINAL_CAPACITY_KG:
		result.issue = "OC-01 RATED LOAD EXCEEDED"
		return result
	result.issue = ""
	return result

static func logical_body(body: PhysicsBody3D, shape_index := -1) -> PhysicsBody3D:
	if not is_instance_valid(body):
		return null
	if body.has_meta(&"oem_host"):
		return body.get_meta(&"oem_host")
	if body.has_meta(&"fastener_body"):
		return body.get_meta(&"fastener_body")
	if shape_index >= 0:
		var shape := body.shape_owner_get_owner(body.shape_find_owner(shape_index))
		if is_instance_valid(shape) and shape.has_meta(&"fastener_body"):
			return shape.get_meta(&"fastener_body")
	return body

func install(bolt: InstalledFastener, origin: Vector3, direction: Vector3, reach: float, actor: PhysicsBody3D = null) -> String:
	reconcile()
	if not valid_round(bolt) or bolt.state != InstalledFastener.State.RECOVERED or bolt.group_id != 0:
		return "INVALID FASTENER"
	var target := probe(origin, direction, reach, actor)
	if not target.issue.is_empty():
		return target.issue
	var a: PhysicsBody3D = target.a
	var b: PhysicsBody3D = target.b
	var workpiece: InteractableObject = null
	for body in [a, b]:
		if active_shapes(body).is_empty():
			return "INVALID SURFACE"
		if body is InteractableObject and body.state == InteractableObject.State.CARRIED:
			if (workpiece != null or not actor is OtisController
					or not actor.placement.can_handoff_workpiece(body)):
				return "WORKPIECE NEEDS CLEARANCE"
			workpiece = body
	var seating := FastenerSeating.new()
	var seating_issue := seating.try_seat(self,target,workpiece)
	if not seating_issue.is_empty():
		return seating_issue
	if seating.body != null:
		target = probe(origin,direction,reach,actor)
		if not target.issue.is_empty() or target.a != a or target.b != b:
			seating.rollback(self)
			return "SEATING BLOCKED · FINAL BORE NOT CLEAR"
	var local_a := a.to_local(target.point)
	var local_b := b.to_local(target.backing)
	var normal: Vector3 = target.normal
	var up := Vector3.RIGHT if absf(normal.dot(Vector3.UP)) > 0.95 else Vector3.UP
	var orientation := rigid_basis(a.global_basis.inverse() * Basis.looking_at(-normal, up))
	if not local_a.is_finite() or not local_b.is_finite() or not orientation.is_finite():
		seating.rollback(self)
		return "INVALID SURFACE"

	# Stage the visual before ownership changes. A rejected handoff has no
	# effect on the magazine, the original grab or the connection graph.
	var display_length := estimate_visual_length(target)
	var visual := make_bolt_visual(bolt, display_length)
	if workpiece != null and not actor.placement.handoff_workpiece(workpiece):
		visual.free()
		seating.rollback(self)
		return "WORKPIECE NEEDS CLEARANCE"
	var group := between(a, b)
	var new_connection := group == null
	if new_connection:
		group = FastenerConnection.new()
		group.a = a
		group.b = b
		group.id = _next_group
		group.created_revision = topology_revision + 1
		_next_group += 1
	last_seating_mm = seating.distance*1000
	last_seating_degrees = rad_to_deg(seating.angle)
	bolt.a = a
	bolt.b = b
	bolt.local_a = local_a
	bolt.local_b = local_b
	bolt.local_orientation = orientation
	bolt.group_id = group.id
	bolt.state = InstalledFastener.State.INSTALLED
	bolt.load_estimate = 0.0
	bolt.visual_length = display_length
	attach_visual(bolt, visual)
	_installed[bolt.id] = bolt
	group.bolts.append(bolt)
	connection_revision += 1
	if new_connection:
		connections.append(group)
		rebuild()
	bolt_installed.emit(bolt)
	return ""

## Repeated rigid rotations and keep-global reparenting accumulate float32
## scale in compound followers. A bolt stores a rotation, never that scale.
## Leave larger errors untouched for strict validation. Never apply on load.
static func rigid_basis(value: Basis) -> Basis:
	const DRIFT := 0.0001
	if not value.is_finite() or absf(value.determinant() - 1.0) > DRIFT:
		return value
	var rigid := value.orthonormalized()
	for axis in 3:
		if value[axis].distance_to(rigid[axis]) > DRIFT:
			return value
	return rigid

## A tack creates the same physical edge used by bolts. Reinforcing an
## existing edge changes strength only, never the two member poses.
func weld(a: PhysicsBody3D, b: PhysicsBody3D, start: Vector3, end: Vector3, normal: Vector3) -> String:
	if a == b or not compatible(a) or not compatible(b) or anchored(a) or anchored(b):
		return "Use two free structural parts or mounting plates"
	if joint_conflict(a,b): return "Keep articulated joints free"
	if not start.is_finite() or not end.is_finite() or not normal.is_finite() or normal.is_zero_approx():
		return "Invalid seam"
	var length := start.distance_to(end)
	if length < 0.00051 or length > WeldSegment.MAX_LENGTH + 0.00001:
		return "Trace the joint more slowly"
	var left := physics_root(a) as RigidBody3D
	var right := physics_root(b) as RigidBody3D
	if left != null and right != null and left != right and (left.has_meta(CraneRigging.ATTACHED_META) or right.has_meta(CraneRigging.ATTACHED_META)) and left.mass + right.mass > BridgeCrane.NOMINAL_CAPACITY_KG:
		return "OC-01 rated load exceeded"
	var group := between(a,b)
	var spans := WeldSegment.uncovered(group, start, end)
	if spans.is_empty():
		return "Already fused"
	var axis := start.direction_to(end)
	var additions: Array[WeldSegment] = []
	for span: Vector2 in spans:
		var p := start + axis * span.x
		var q := start + axis * span.y
		if not WeldSeam.valid_pair(a,b,p) or not WeldSeam.valid_pair(a,b,q) or not WeldSeam.valid_pair(a,b,(p+q)*0.5):
			return "Fit the parts together at an accessible edge"
		var bead := WeldSegment.new()
		bead.a = a
		bead.b = b
		bead.start = a.to_local(p)
		bead.end = a.to_local(q)
		if bead.start.distance_to(bead.end) < 0.00051:
			continue
		bead.back_start = b.to_local(p)
		bead.back_end = b.to_local(q)
		bead.normal = (a.global_basis.inverse() * normal).normalized()
		additions.append(bead)
	if additions.is_empty():
		return "Already fused"
	if next_weld + additions.size() - 1 > WorldWelding.MAX_SEGMENTS:
		return "Weld history full · save this build and start a fresh Hall trial"
	var joining := group == null
	if joining:
		group = FastenerConnection.new()
		group.a = a
		group.b = b
		group.id = _next_group
		group.created_revision = topology_revision + 1
		_next_group += 1
		connections.append(group)
	for bead in additions:
		bead.group_id = group.id
		bead.failed_a_id = WorldEntities.id_for(a)
		bead.failed_b_id = WorldEntities.id_for(b)
		bead.id = next_weld
		next_weld += 1
		group.welds.append(bead)
		bead.show_bead(true)
	connection_revision += 1
	if joining:
		rebuild()
	return ""

func break_bead(group: FastenerConnection, bead: WeldSegment, source: String) -> void:
	group.welds.erase(bead)
	bead.broken = true
	if usable_body(bead.a):
		bead.failed_a_id = WorldEntities.id_for(bead.a)
	if usable_body(bead.b):
		bead.failed_b_id = WorldEntities.id_for(bead.b)
	bead.failure_source = source
	bead.show_bead(false)
	failed_welds.append(bead)
	last_failed_group = group.id
	connection_revision += 1
	if group.empty():
		connections.erase(group)

func attach_visual(bolt: InstalledFastener, visual: Node3D) -> void:
	bolt.a.add_child(visual)
	bolt.visual = visual
	update_bolt_visual(bolt)

func record_matches(group: FastenerConnection, bolt: InstalledFastener) -> bool:
	return valid_round(bolt) and _installed.get(bolt.id) == bolt \
		and bolt.state == InstalledFastener.State.INSTALLED and bolt.group_id == group.id \
		and ((bolt.a == group.a and bolt.b == group.b) or (bolt.a == group.b and bolt.b == group.a)) \
		and bolt.local_a.is_finite() and bolt.local_b.is_finite() and bolt.local_orientation.is_finite()

func reconcile() -> void:
	var topology_changed := false
	var members := {}
	for group: FastenerConnection in connections.duplicate():
		var endpoints_valid := usable_body(group.a) and usable_body(group.b) and group.a != group.b
		if not endpoints_valid:
			if group.latched:
				group.latched = false
				if usable_body(group.a):
					OemFrames.latch(group.a,false)
				if usable_body(group.b):
					group.b.remove_meta(&"no_fasteners")
			for bead in group.welds.duplicate():
				break_bead(group, bead, "MEMBER LOST")
		var retained: Array[InstalledFastener] = []
		for bolt in group.bolts:
			if not endpoints_valid or not record_matches(group, bolt) or members.has(bolt.id):
				continue
			members[bolt.id] = true
			retained.append(bolt)
			if not is_instance_valid(bolt.visual) or bolt.visual.is_queued_for_deletion() or bolt.visual.get_parent() != bolt.a:
				discard_visual(bolt)
				attach_visual(bolt, make_bolt_visual(bolt))
			update_bolt_visual(bolt)
			bolt.visual.show()
		if retained.size() != group.bolts.size():
			group.bolts.assign(retained)
			connection_revision += 1
		if group.empty():
			connections.erase(group)
			topology_changed = true
	for id in _installed.keys():
		if members.has(id):
			continue
		var bolt: InstalledFastener = _installed[id]
		discard_visual(bolt)
		bolt.group_id = 0
		bolt.a = null
		bolt.b = null
		bolt.state = InstalledFastener.State.INVALIDATED
		_installed.erase(id)
	if topology_changed:
		rebuild()

func _physics_process(_delta: float) -> void:
	reconcile()

func sync_probes() -> void:
	for proxy in _proxies:
		if usable_body(proxy):
			var source := proxy.get_parent() as PhysicsBody3D
			if source != null and physics_root(source) == source and (not source is RigidBody3D or source.freeze):
				sync_body_transform(source)
			sync_body_transform(proxy)

func sync_body_transform(body: PhysicsBody3D) -> void:
	body.force_update_transform()
	var rid := body.get_rid()
	var current: Transform3D = PhysicsServer3D.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
	if not current.is_equal_approx(body.global_transform):
		PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM, body.global_transform)

func set_visual_scale_percent(percent: int) -> void:
	visual_scale = clampi(percent, 75, 250) / 100.0
	for bolt: InstalledFastener in _installed.values():
		update_bolt_visual(bolt)
	for bolt in failed:
		update_bolt_visual(bolt)

## The backwards probe is presentation-only. A missing or ambiguous far
## face leaves a short shaft embedded near the entry into the backing.
func estimate_visual_length(target: Dictionary) -> float:
	var start: Vector3 = target.point
	var normal: Vector3 = target.normal
	var fallback := minf(REACH, float(target.depth) + EXPOSED_TIP)
	var far := cast(start - normal * (REACH + 0.002), target.backing, [], true)
	if far.is_empty() or far.rid != target.backing_rid or far.normal.dot(-normal) < 0.5:
		return fallback
	return clampf(start.distance_to(far.position) + EXPOSED_TIP, fallback, REACH)

func update_bolt_visual(bolt: InstalledFastener) -> void:
	if not is_instance_valid(bolt.visual):
		return
	bolt.visual.transform = Transform3D(
		bolt.local_orientation.scaled_local(Vector3(visual_scale, visual_scale, 1.0)), bolt.local_a)

func between(a: PhysicsBody3D, b: PhysicsBody3D) -> FastenerConnection:
	for group in connections:
		if (group.a == a and group.b == b) or (group.a == b and group.b == a):
			return group
	return null

func target_bolt(origin: Vector3, direction: Vector3, reach: float, actor: PhysicsBody3D = null) -> InstalledFastener:
	var exclude: Array[RID] = []
	if actor is OtisController:
		exclude = actor.physical_tool_exclusions()
	elif actor != null:
		exclude.append(actor.get_rid())
	var dir := direction.normalized()
	var wall := cast(origin, origin + dir * reach, exclude, false, 1)
	var limit: float = reach if wall.is_empty() else minf(reach, origin.distance_to(wall.position) + 0.004)
	var nearest: InstalledFastener = null
	for group in connections:
		for bolt in group.bolts:
			if (not record_matches(group, bolt) or not usable_body(bolt.a) or not usable_body(bolt.b)
					or not is_instance_valid(bolt.visual) or bolt.visual.is_queued_for_deletion()
					or not bolt.visual.is_visible_in_tree()):
				continue
			var normal := (bolt.a.global_basis * bolt.local_orientation.z).normalized()
			if normal.dot(dir) >= -0.1:
				continue
			var offset := bolt.head() + normal * HEAD_FACE_OFFSET - origin
			var depth := offset.dot(dir)
			if depth > 0.0 and depth < limit and (offset - dir * depth).length() < minf(0.014 * visual_scale, 0.035):
				limit = depth
				nearest = bolt
	return nearest

func assembly_available(body: PhysicsBody3D) -> bool:
	var root := physics_root(body) as InteractableObject
	return root == null or root.state == InteractableObject.State.WORLD

func remove(bolt: InstalledFastener) -> bool:
	reconcile()
	if bolt == null or bolt.state != InstalledFastener.State.INSTALLED:
		return false
	var group := between(bolt.a, bolt.b)
	if group == null or not group.bolts.has(bolt) or not assembly_available(group.a):
		return false
	unlink(group, bolt, false)
	bolt.a = null
	bolt.b = null
	if group.empty():
		rebuild()
	return true

func unlink(group: FastenerConnection, bolt: InstalledFastener, broken: bool) -> void:
	group.bolts.erase(bolt)
	connection_revision += 1
	_installed.erase(bolt.id)
	bolt.state = InstalledFastener.State.FAILED if broken else InstalledFastener.State.RECOVERED
	if broken:
		bolt.failed_a_id = WorldEntities.id_for(bolt.a)
		bolt.failed_b_id = WorldEntities.id_for(bolt.b)
		failed.append(bolt)
		last_failed_group = group.id
		# A blunt nub replaces the tapered shaft and keeps the local datum.
		discard_visual(bolt)
		attach_visual(bolt, make_bolt_visual(bolt))
	else:
		discard_visual(bolt)
		bolt.group_id = 0
		bolt.load_estimate = 0.0
	if group.empty():
		connections.erase(group)

func discard_visual(bolt: InstalledFastener) -> void:
	if is_instance_valid(bolt.visual):
		bolt.visual.hide()
		bolt.visual.queue_free()
	bolt.visual = null

func physics_root(body: PhysicsBody3D) -> PhysicsBody3D:
	return _roots.get(body, body)

func connected_root(body: PhysicsBody3D) -> PhysicsBody3D:
	var root: PhysicsBody3D = _roots.get(body)
	return root if usable_body(root) else null

## Members of a compound rigid island, including its solver root.
func connected_members(body: PhysicsBody3D) -> Array[PhysicsBody3D]:
	var root := physics_root(body)
	var result: Array[PhysicsBody3D] = [root]
	for member in _roots:
		if member != root and _roots[member] == root and usable_body(member):
			result.append(member)
	return result

## Bearings carry power and control but never compound the adjacent bodies.
func articulated_members(body: PhysicsBody3D) -> Array[PhysicsBody3D]:
	var pending := [body]
	var visited := {}
	var result: Array[PhysicsBody3D] = []
	while pending:
		var next = pending.pop_back()
		if not usable_body(next): continue
		var root := physics_root(next)
		if visited.has(root): continue
		visited[root] = true
		for member in connected_members(root):
			result.append(member)
			if member.has_meta(&"oem_cartridge"):
				pending.append(member.get_meta(&"oem_cartridge"))
			if member.has_meta(&"oem_rig"):
				pending.append_array(member.get_meta(&"oem_rig").joints)
	return result

# Contents change mass without changing the identity of a solver island.
func update_payload(body: RigidBody3D, gross: float) -> void:
	var root := physics_root(body) as RigidBody3D
	if not root or not _root_masses.has(root):
		body.mass = gross
		return
	if root==body: _root_masses[root] = gross
	else: body.mass = gross
	_payload_balance(root,connected_members(root))

func _payload_balance(root: RigidBody3D, island: Array) -> void:
	var total := 0.
	var moment := Vector3.ZERO
	for member in island:
		if not member is RigidBody3D: continue
		var kg := uncombined_mass(member)
		var center: Vector3 = member.definition.properties.get(&"center_of_mass_local",Vector3.ZERO) if member is InteractableObject else Vector3.ZERO
		moment += root.to_local(member.to_global(center))*kg
		total += kg
	if not _payload_centers.has(root):
		_payload_centers[root] = [root.center_of_mass_mode, root.center_of_mass]
	root.mass = total
	root.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	root.center_of_mass = moment/total
	root.sleeping = false

## The root's RigidBody mass includes its followers while compounded.
func uncombined_mass(body: RigidBody3D) -> float:
	return _root_masses.get(body, body.mass)

func incident(body: PhysicsBody3D) -> Array[FastenerConnection]:
	return connections.filter(func(edge: FastenerConnection) -> bool: return edge.a == body or edge.b == body)

func route(body: PhysicsBody3D, contact_support: PhysicsBody3D = null) -> Array[FastenerConnection]:
	# A full reaction exists only along a path to a fixed support.
	var queue: Array[PhysicsBody3D] = [body]
	var paths := {body: []}
	while not queue.is_empty():
		var current: PhysicsBody3D = queue.pop_front()
		if current != body and (current == contact_support or (contact_support == null and anchored(current))):
			var path: Array[FastenerConnection] = []
			path.assign(paths[current])
			return path
		for group in incident(current):
			var next := group.other(current)
			if not paths.has(next):
				paths[next] = paths[current] + [group]
				queue.append(next)
	return []

func apply_structural_load(body: PhysicsBody3D, point: Vector3, force: Vector3,
		ram_contact := false, contact_support: PhysicsBody3D = null) -> void:
	if not is_instance_valid(body) or not point.is_finite() or not force.is_finite():
		return
	reconcile()
	last_load = force.length()
	var changed := false
	var processed: Array[FastenerConnection] = []
	# Re-route after a complete break, without loading unrelated branches of
	# a now-separated island. Each bolt can fail at most once per call.
	var failures_before := failed.size()
	var path := route(body, contact_support)
	var source := "EXPLICIT LOAD"
	if ram_contact:
		source = "RAM SUPPORT PATH" if contact_support == null else "RAM CONTACT REACTION"
		if load_debug:
			print("RAM LOAD revision=", topology_revision, " driven=", body.name,
				" contact support=", contact_support, " force=", force, " route=", path.map(
					func(edge: FastenerConnection) -> int: return edge.id))
	if path.is_empty():
		if ram_contact:
			if contact_support == null:
				apply_ram_inertia(body, force)
			return
		path = incident(body)
	while not path.is_empty():
		var group: FastenerConnection = path.pop_front()
		if processed.has(group):
			continue
		processed.append(group)
		if overload_group(group, point, force, source):
			changed = true
			# Once the support path breaks, only another live support can
			# carry this same reaction. Free motion is evaluated separately.
			path = route(body, contact_support)
	if changed:
		rebuild()
	report_failures(failures_before)

func overload_group(group: FastenerConnection, point: Vector3, force: Vector3, source: String) -> bool:
	if group.latched: return false
	while not group.empty():
		group.estimate(point, force)
		var weakest: InstalledFastener = null
		var worst_ratio := 1.0
		for bolt in group.bolts:
			var ratio := bolt.load_estimate / bolt.grade.strength
			if load_debug:
				print("STRUCTURAL LOAD ", source, " revision=", topology_revision, " group=", group.id,
					" created=", group.created_revision, " bodies=", group.a.name, "/", group.b.name,
					" bolt=", bolt.id, " load=", bolt.load_estimate, " rating=", bolt.grade.strength)
			if ratio > worst_ratio:
				weakest = bolt
				worst_ratio = ratio
		var rupture: WeldSegment
		for bead in group.welds:
			var ratio := bead.load_estimate / bead.strength()
			if ratio > worst_ratio:
				rupture = bead
				worst_ratio = ratio
		if rupture != null:
			break_bead(group, rupture, source)
			continue
		if weakest == null:
			return false
		weakest.failure_source = source
		if load_debug:
			print("STRUCTURAL FAILURE group=", group.id, " bolt=", weakest.id, " reason=load exceeds rating")
		unlink(group, weakest, true)
	return true

## Free assemblies are accelerated by the ram. A branch transmits the
## inertia of its downstream bodies, rather than the full contact force.
## The centroid approximates the lever arm; cycles share no inferred load.
func apply_ram_inertia(body: PhysicsBody3D, force: Vector3, angular_acceleration := Vector3.ZERO,
		angular_velocity := Vector3.ZERO) -> void:
	var root := physics_root(body) as RigidBody3D
	if root == null or root.freeze:
		return
	var failures_before := failed.size()
	var topology_changed := false
	var center := root.global_position
	if not angular_acceleration.is_zero_approx() or not angular_velocity.is_zero_approx():
		var state := PhysicsServer3D.body_get_direct_state(root.get_rid())
		if state != null:
			center = root.to_global(state.center_of_mass_local)
	var queue: Array[PhysicsBody3D] = [body]
	var visited := {body: true}
	while not queue.is_empty():
		var current: PhysicsBody3D = queue.pop_front()
		for group in incident(current):
			var next := group.other(current)
			if visited.has(next):
				continue
			var branch := branch_mass(next, current, group)
			visited[next] = true
			if branch.is_empty():
				continue
			var offset: Vector3 = branch.center - center
			var acceleration := force / root.mass + angular_acceleration.cross(offset) \
				+ angular_velocity.cross(angular_velocity.cross(offset))
			if overload_group(group, branch.center, acceleration * float(branch.mass), "RAM INERTIA"):
				topology_changed = true
			else:
				queue.append(next)
	if topology_changed:
		rebuild()
	report_failures(failures_before)

func branch_mass(start: PhysicsBody3D, upstream: PhysicsBody3D, excluded: FastenerConnection) -> Dictionary:
	var queue: Array[PhysicsBody3D] = [start]
	var visited := {start: true}
	var total := 0.0
	var weighted := Vector3.ZERO
	while not queue.is_empty():
		var body: PhysicsBody3D = queue.pop_front()
		if body == upstream or not body is RigidBody3D:
			return {}
		var kilograms: float = _root_masses.get(body, body.mass)
		total += kilograms
		weighted += body.global_position * kilograms
		for group in incident(body):
			if group == excluded:
				continue
			var next := group.other(body)
			if not visited.has(next):
				visited[next] = true
				queue.append(next)
	return {"mass": total, "center": weighted / total}

func report_failures(previous_count: int) -> void:
	for index in range(previous_count, failed.size()):
		bolt_failed.emit(failed[index])

func installed_count() -> int:
	var count := 0
	for group in connections:
		count += group.bolts.size()
	return count

func make_bolt_visual(bolt: InstalledFastener, length_override := 0.0) -> Node3D:
	var visual := Node3D.new()
	visual.name = "Bolt_%d" % bolt.id
	make_cylinder(visual, 0.010, 0.005, 0.0035, 6, bolt.grade.finish)
	make_cylinder(visual, 0.008, 0.002, 0.007, 6, bolt.grade.finish, 0.010)
	var ring := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.inner_radius = 0.0058
	mesh.outer_radius = 0.0074
	mesh.rings = 12
	mesh.ring_segments = 5
	ring.mesh = mesh
	ring.material_override = bolt.grade.accent
	ring.rotation.x = PI * 0.5
	ring.position.z = HEAD_FACE_OFFSET
	visual.add_child(ring)
	var length := length_override if length_override > 0.0 else bolt.visual_length
	if bolt.state == InstalledFastener.State.FAILED:
		make_cylinder(visual, 0.00635, SHEARED_LENGTH, -SHEARED_LENGTH * 0.5, 8, bolt.grade.finish).name = "ShearedNub"
	else:
		var shaft_length := length - TIP_LENGTH
		make_cylinder(visual, 0.00635, shaft_length, -shaft_length * 0.5, 8, bolt.grade.finish).name = "Shaft"
		make_cylinder(visual, 0.00635, TIP_LENGTH, -length + TIP_LENGTH * 0.5, 8, bolt.grade.finish, 0.002).name = "Tip"
	return visual

func make_cylinder(parent: Node3D, radius: float, length: float, z: float, sides: int,
		material: Material, bottom := -1.0) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius if bottom < 0.0 else bottom
	mesh.height = length
	mesh.radial_segments = sides
	mesh.rings = 0
	instance.mesh = mesh
	instance.material_override = material
	instance.rotation.x = PI * 0.5
	instance.position.z = z
	parent.add_child(instance)
	return instance

func rebuild(preferred_roots: Dictionary = {}) -> void:
	topology_revision += 1
	connection_revision += 1
	var velocities := {}
	for body in _roots:
		var old: PhysicsBody3D = _roots[body]
		if is_instance_valid(body) and is_instance_valid(old) and old is RigidBody3D:
			velocities[body] = [old.linear_velocity + old.angular_velocity.cross(body.global_position - old.global_position),
				old.angular_velocity]
	for collider in _copies:
		if is_instance_valid(collider):
			if collider.get_parent() != null:
				collider.get_parent().remove_child(collider)
			collider.queue_free()
	for proxy in _proxies:
		if is_instance_valid(proxy):
			if proxy.get_parent() != null:
				proxy.get_parent().remove_child(proxy)
			proxy.queue_free()
	for body in _followers:
		if not is_instance_valid(body):
			continue
		var saved: Dictionary = _followers[body]
		var parent := get_parent()
		if is_instance_valid(saved.parent):
			parent = saved.parent
		if body.get_parent() != parent:
			body.reparent(parent)
			# Stop round-off compounding across split/rejoin cycles, including
			# the final split where this member becomes a loose body.
			body.global_basis = rigid_basis(body.global_basis)
		body.collision_layer = saved.layer
		body.collision_mask = saved.mask
		# The island owns the follower freeze. A loose world body gets its
		# physics mode from its current mobility when ownership is handed back.
		if body is InteractableObject and body.state == InteractableObject.State.WORLD:
			body.freeze = anchored(body)
		else:
			body.freeze = saved.frozen
		sync_body_transform(body)
		body.sleeping = false
		if velocities.has(body):
			body.linear_velocity = velocities[body][0]
			body.angular_velocity = velocities[body][1]
	# Reporting one point keeps per-subshape contact manifolds in Jolt.
	# Release only settings acquired by the old island.
	for contact_root in _contact_roots:
		if is_instance_valid(contact_root):
			set_compound_contact_reporting(contact_root,0)
	_contact_roots.clear()
	for body in _payload_centers:
		if is_instance_valid(body):
			body.center_of_mass_mode = _payload_centers[body][0]
			if body.center_of_mass_mode == RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM:
				body.center_of_mass = _payload_centers[body][1]
	_payload_centers.clear()
	for body in _root_masses:
		if is_instance_valid(body):
			body.mass = _root_masses[body]
	for body in _roots:
		if is_instance_valid(body) and body is InteractableObject:
			body.fastened = false
			body.fastening_system = null
			if body.has_meta(&"machine_module") and not body.has_meta(CraneRigging.ATTACHED_META):
				body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
				body.center_of_mass = body.definition.properties.get(&"center_of_mass_local",Vector3.ZERO)
	_followers.clear()
	_root_masses.clear()
	_roots.clear()
	_copies.clear()
	_proxies.clear()
	for edge in connections:
		if _roots.has(edge.a):
			continue
		var island: Array[PhysicsBody3D] = [edge.a]
		var index := 0
		while index < island.size():
			var member := island[index]
			for link in incident(member):
				var next := link.other(member)
				if not island.has(next):
					island.append(next)
			index += 1
		build_island(island, preferred_roots)
	if is_inside_tree():
		for part in get_tree().get_nodes_in_group(&"vehicle_modules"):
			if part.has_meta(&"oem_rig") and get_parent().is_ancestor_of(part):
				OemLimbs.rebind(part,self)

## A grabbed member can become a follower before manipulation gets its
## topology notification. Restore its ordinary filters for future unbolting.
func restore_follower_collision(member: PhysicsBody3D, layer: int, mask: int) -> void:
	if _followers.has(member):
		_followers[member].layer = layer
		_followers[member].mask = mask

func build_island(island: Array[PhysicsBody3D], preferred_roots: Dictionary = {}) -> void:
	var root := island[0]
	for member in island:
		if anchored(member) and not anchored(root):
			root = member
		elif member is RigidBody3D and root is RigidBody3D and not anchored(root):
			# Keep the current suspension point when a heavier member is joined to a moving island.
			var member_rigged := member.has_meta(CraneRigging.ATTACHED_META)
			var root_rigged := root.has_meta(CraneRigging.ATTACHED_META)
			if (member_rigged and not root_rigged) or (member_rigged == root_rigged and member.mass > root.mass):
				root = member
	# A restored island may have acquired a heavier member while suspended.
	# Retain the saved solver body without overriding a fixed support.
	for member in island:
		if preferred_roots.has(member) and anchored(member) == anchored(root):
			root = member
			break
	if not anchored(root):
		for member in island:
			if member.has_meta(&"oem_cartridge"):
				root = member
				break
	if root is RigidBody3D and not anchored(root):
		_root_masses[root] = root.mass
	# Followers lose their solver bodies when their shapes move to the
	# root. Preserve the same contact mode on the actual collision body.
	if PhysicsServer3D.body_get_max_contacts_reported(root.get_rid()) == 0:
		for member in island:
			if member.has_meta(SUPPORT_FACE) or (member is RigidBody3D and member.max_contacts_reported > 0):
				set_compound_contact_reporting(root,1)
				_contact_roots.append(root)
				break
	for member in island:
		_roots[member] = root
		if member is InteractableObject:
			member.fastened = true
			member.fastening_system = self
	# Keep isolated query shapes to resolve material layers after compounding.
	make_probe(root)
	for member in island:
		if member == root or anchored(member):
			continue
		make_probe(member)
		_followers[member] = {"parent": member.get_parent(), "layer": member.collision_layer,
			"mask": member.collision_mask, "frozen": member.freeze}
		for shape_node in active_shapes(member):
			var copy := copy_shape(root, shape_node)
			copy.set_meta(&"fastener_body", member)
			_copies.append(copy)
		member.freeze = true
		member.collision_layer = 0
		member.collision_mask = 0
		member.reparent(root)
		if _root_masses.has(root):
			root.mass += member.mass
	if _root_masses.has(root) and island.any(func(piece): return piece.has_meta(&"machine_module")):
		_payload_balance(root,island)
	if root is RigidBody3D and not root.freeze:
		root.sleeping = false

func set_compound_contact_reporting(body: PhysicsBody3D, count: int) -> void:
	if body is RigidBody3D:
		body.max_contacts_reported = count
	else:
		PhysicsServer3D.body_set_max_contacts_reported(body.get_rid(),count)

func active_shapes(body: PhysicsBody3D) -> Array[CollisionShape3D]:
	var shapes: Array[CollisionShape3D] = []
	for child in body.get_children():
		if child is CollisionShape3D and not child.disabled and child.shape != null:
			shapes.append(child)
	return shapes

func make_probe(body: PhysicsBody3D) -> void:
	var proxy := StaticBody3D.new()
	proxy.collision_layer = PROBE_LAYER
	proxy.collision_mask = 0
	proxy.set_meta(&"fastener_body", body)
	body.add_child(proxy)
	for source in active_shapes(body):
		copy_shape(proxy, source)
	_proxies.append(proxy)

func copy_shape(parent: PhysicsBody3D, source: CollisionShape3D) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	collider.shape = source.shape
	if source.has_meta(&"oem_pad"): collider.set_meta(&"oem_pad",true)
	collider.transform = parent.global_transform.affine_inverse() * source.global_transform
	parent.add_child(collider)
	return collider

func diagnostics(aim: Dictionary, target: InteractableObject = null) -> String:
	var a := aim.get("a") as PhysicsBody3D
	var b := aim.get("b") as PhysicsBody3D
	var group := between(a, b) if is_instance_valid(a) and is_instance_valid(b) else null
	var links := PackedStringArray()
	var groups: Array[FastenerConnection] = []
	if is_instance_valid(target):
		var root := physics_root(target)
		for link in connections:
			if usable_body(link.a) and usable_body(link.b) and physics_root(link.a) == root:
				groups.append(link)
	if group != null and not groups.has(group):
		groups.append(group)
	for link: FastenerConnection in groups:
		if not link.welds.is_empty():
			links.append(link.weld_summary())
		for bolt in link.bolts:
			if record_matches(link, bolt):
				links.append("Group %d · %s ↔ %s · bolt %d · LOAD %.0f / RATING %.0f" % [
					link.id, link.a.name, link.b.name, bolt.id, bolt.load_estimate, bolt.grade.strength])
	var broken := PackedStringArray()
	for bead in failed_welds.slice(maxi(0, failed_welds.size()-3)):
		broken.append("Weld #%d · group %d · %s" % [bead.id, bead.group_id, bead.failure_source])
	for bolt in failed.slice(maxi(0, failed.size() - 3)):
		broken.append("#%d · group %d · %s %.1f / %.0f" % [
			bolt.id, bolt.group_id, bolt.failure_source, bolt.load_estimate, bolt.grade.strength])
	var summary := "\nACTIVE BOLTS %d · LAST STRUCTURAL LOAD %.1f" % [installed_count(), last_load]
	if not aim.is_empty():
		summary += "\nFASTENER SURFACE %s → %s · DEPTH %.3f m" % [
			a.name if is_instance_valid(a) else "—", b.name if is_instance_valid(b) else "—", aim.get("depth", 0.0)]
	if not links.is_empty():
		summary += "\nLINKS  " + "\n       ".join(links)
	summary += "\nFAILED " + ("NONE" if broken.is_empty() else "\n       ".join(broken))
	return summary
