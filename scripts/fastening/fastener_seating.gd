class_name FastenerSeating
extends RefCounted
## Temporary pose transaction for the first fastener on two distinct islands.
## The normal probe owns compatibility, original shank length and head clearance.
const DRAW_IN := 0.0075
const ALIGN := PI/72.0 # 2.5 degrees.
const FACE_CLEARANCE := 0.00020
const MIN_TURN := 0.00035
const MAX_EDGE_TRAVEL := 0.025
const PATH_STEP := 0.001
const SOLID_MASK := 1 | 2 | 16 | PrecisionPlacement.WORKPIECE_LAYER
var body: InteractableObject
var original := Transform3D.IDENTITY
var distance := 0.0
var angle := 0.0

func try_seat(system: FasteningSystem, hit: Dictionary, held: InteractableObject) -> String:
	var a: PhysicsBody3D = hit.a
	var b: PhysicsBody3D = hit.b
	if system.physics_root(a) == system.physics_root(b) or not hit.flat_faces:
		return ""
	var gap: float = hit.exit.distance_to(hit.backing)
	var opposite: Vector3 = -hit.back_normal
	var mismatch: float = hit.exit_normal.angle_to(opposite)
	if gap > DRAW_IN or mismatch > ALIGN or (gap <= FACE_CLEARANCE and mismatch < MIN_TURN):
		return ""
	# A constrained assembly is a fixture for this operation. Never pull its
	# followers, mounted components, crane attachment or standing operator.
	var movable_a := independent(a)
	var movable_b := independent(b)
	if not movable_a and not movable_b:
		return ""
	if held != null:
		if not independent(held):
			return ""
		body = held
	elif movable_a and (not movable_b or a.mass <= b.mass):
		body = a
	else:
		body = b
	var backing := system.physics_root(b if body == a else a)
	original = body.global_transform
	var face: Vector3 = hit.exit if body == a else hit.backing
	var other_face: Vector3 = hit.backing if body == a else hit.exit
	var normal: Vector3 = hit.exit_normal if body == a else hit.back_normal
	var other_normal: Vector3 = hit.back_normal if body == a else hit.exit_normal
	var turn := Basis(Quaternion(normal,-other_normal)) if mismatch >= MIN_TURN else Basis.IDENTITY
	var target := Transform3D(turn*original.basis,other_face + other_normal*FACE_CLEARANCE + turn*(original.origin-face))
	var shapes := system.active_shapes(body)
	var radius := 0.0
	for part in shapes:
		var bounds := part.transform * part.shape.get_debug_mesh().get_aabb()
		radius = maxf(radius,bounds.position.abs().max(bounds.end.abs()).length())
	var edge_travel := target.origin.distance_to(original.origin)+radius*mismatch
	if edge_travel > MAX_EDGE_TRAVEL:
		body = null
		return ""
	if not clear_path(shapes,backing,target,radius,edge_travel):
		body = null
		return "SEATING BLOCKED · REPOSITION WORKPIECE"
	body.global_transform = target
	system.sync_body_transform(body)
	distance = gap
	angle = mismatch
	return ""

func independent(part: PhysicsBody3D) -> bool:
	if part.has_meta(&"oem_cartridge") or part.has_meta(&"oem_rig"): return false
	if not part is InteractableObject or part.fastened or part.has_meta(CraneRigging.ATTACHED_META) or part.mobility() == ObjectDefinition.Mobility.FIXED:
		return false
	if part.freeze and part.state != InteractableObject.State.CARRIED:
		return false
	if part is MechanicalComponent and is_instance_valid(part.installed_mount):
		return false
	return true

func clear_path(shapes: Array[CollisionShape3D], backing: PhysicsBody3D, target: Transform3D, radius: float, travel: float) -> bool:
	var space := body.get_world_3d().direct_space_state
	var count := maxi(1,ceili(travel/PATH_STEP))
	var delta_angle := original.basis.get_rotation_quaternion().angle_to(target.basis.get_rotation_quaternion())/count
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = SOLID_MASK
	var self_only: Array[RID] = [body.get_rid()]
	# A flush workpiece may slide along the slab. Exclude a supporting RID
	# only after proving its entire geometry lies below the entire path.
	for support in tangent_supports(shapes,target,backing):
		self_only.append(support)
	var without_mate := self_only.duplicate()
	without_mate.append(backing.get_rid())
	for i in count:
		var from_pose := original.interpolate_with(target,float(i)/count)
		var to_pose := original.interpolate_with(target,float(i+1)/count)
		var middle := from_pose.interpolate_with(to_pose,0.5)
		for part in shapes:
			query.shape = part.shape
			var start := from_pose*part.transform
			var finish := to_pose*part.transform
			query.transform = middle*part.transform
			query.transform.origin = start.origin
			# Sweep the complete translation. Inflate by a bound on the
			# angular arc on either side of the midpoint orientation.
			query.motion = Vector3.ZERO
			query.margin = radius*delta_angle*0.51
			query.exclude = without_mate
			if not space.intersect_shape(query,1).is_empty():
				return false
			query.motion = finish.origin-start.origin
			if not query.motion.is_zero_approx() and space.cast_motion(query)[0] < 1.0:
				return false
			# The partner is excluded only from the inflated sweep. Test
			# the real unexpanded geometry, including ALL its compound shapes.
			query.exclude = self_only
			query.margin = 0.0
			if not query.motion.is_zero_approx() and space.cast_motion(query)[0] < 1.0:
				return false
			query.motion = Vector3.ZERO
			query.transform = finish
			if not space.intersect_shape(query,1).is_empty():
				var contacts := space.collide_shape(query,16)
				if contacts.is_empty() or contacts.size()>=32:
					return false
				for pair in range(0,contacts.size(),2):
					if contacts[pair].distance_to(contacts[pair+1])>PlacementClearance.WORLD_CONTACT_EPSILON:
						return false
	return true

func tangent_supports(shapes: Array[CollisionShape3D], target: Transform3D, backing: PhysicsBody3D) -> Array[RID]:
	var supports: Array[RID] = []
	# Yaw or translation preserves the vertical extrema. A pitch or roll
	# needs the unmodified sweep, even if both endpoints clear the slab.
	if (original.basis.inverse()*Vector3.UP).distance_to(target.basis.inverse()*Vector3.UP)>0.0000001:
		return supports
	var minimum_y := INF
	for part in shapes:
		var box := original*part.transform*part.shape.get_debug_mesh().get_aabb()
		minimum_y = minf(minimum_y,box.position.y)
	minimum_y += minf(0.0,target.origin.y-original.origin.y)
	var space := body.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.exclude = [body.get_rid(),backing.get_rid()]
	query.collision_mask = 1
	query.margin = 0.0001
	for part in shapes:
		query.shape = part.shape
		query.transform = original*part.transform
		for hit in space.intersect_shape(query,8):
			var base := hit.collider as PhysicsBody3D
			if base == null or supports.has(hit.rid):
				continue
			var owners := base.get_shape_owners()
			if owners.size()!=1 or base.shape_owner_get_shape_count(owners[0])!=1:
				continue
			var shape := base.shape_owner_get_shape(owners[0],0) as BoxShape3D
			if shape == null:
				continue
			var bounds := base.global_transform * base.shape_owner_get_transform(owners[0]) * AABB(-shape.size/2,shape.size)
			if bounds.end.y <= minimum_y+PlacementClearance.WORLD_CONTACT_EPSILON:
				supports.append(hit.rid)
	return supports

func rollback(system: FasteningSystem) -> void:
	if body != null:
		body.global_transform = original
		system.sync_body_transform(body)
		body = null

static func planar(hit: Dictionary) -> bool:
	if hit.normal.is_zero_approx():
		return false
	var collider: CollisionObject3D = hit.collider
	var owner: Object = collider.shape_owner_get_owner(collider.shape_find_owner(hit.shape))
	if not owner is CollisionShape3D:
		return false
	if owner.shape is CylinderShape3D:
		return absf(owner.global_basis.y.normalized().dot(hit.normal))>0.9999
	return owner.shape is BoxShape3D or owner.shape is ConvexPolygonShape3D
