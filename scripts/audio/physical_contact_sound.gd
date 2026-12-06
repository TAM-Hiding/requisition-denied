class_name PhysicalContactSound
extends RefCounted
## Read-only physics observations. Contact reporting would change Jolt's
## manifold reduction for compound stock, so inspect existing collision shapes
## only after a significant momentum change.
const MATERIAL := &"acoustic_surface"
const MIN_SPEED := 0.55
static var _pair_until := {}
var _velocity := Vector3.ZERO
var _spin := Vector3.ZERO
var _next_frame := 0
var _last_frame := -1

static func surface(body: Object) -> StringName:
	if body == null:
		return &"steel"
	if body.has_meta(MATERIAL):
		return body.get_meta(MATERIAL)
	if body.has_meta(&"stock_recipe"):
		return &"stock"
	if body is PhysicalContainer:
		return &"plastic" if body.interior_style == &"bin" else &"container"
	if body is WorkshopWearable:
		return &"fabric" if body.accepted_tools.is_empty() and not body.integrated else &"plastic"
	if body is CraneRemote:
		return &"plastic"
	return &"steel"

static func impact_cue(first: StringName, second: StringName, effective_mass: float) -> StringName:
	if first == &"fabric" or second == &"fabric":
		return &"impact_fabric"
	if first == &"container" or second == &"container":
		return &"impact_container"
	if first == &"plastic" or second == &"plastic":
		return &"impact_plastic"
	if effective_mass >= 18 and (first == &"stock" or second == &"stock"):
		return &"impact_stock"
	if first == &"concrete" or second == &"concrete":
		return &"impact_concrete"
	return &"impact_steel"

static func intensity(speed: float, effective_mass: float) -> float:
	var energy := 0.5 * clampf(effective_mass, 0.02, 5000.0) * speed * speed
	return clampf(0.16 + 0.15 * log(1.0 + energy), 0.16, 1.0)

static func placed(item: InteractableObject) -> void:
	# An item released in midair makes its sound on the subsequent collision.
	var query := PhysicsShapeQueryParameters3D.new()
	query.exclude = [item.get_rid()]
	query.collision_mask = 1
	query.margin = 0.025
	for child in item.get_children():
		if child is CollisionShape3D and not child.disabled and child.shape != null:
			query.shape = child.shape
			query.transform = child.global_transform
			var hit := item.get_world_3d().direct_space_state.get_rest_info(query)
			if not hit.is_empty():
				var support := instance_from_id(hit.collider_id)
				FacilitySound.play(item, impact_cue(surface(item), surface(support), item.mass), 0.32, hit.point)
				return

func observe(owner: InteractableObject, state: PhysicsDirectBodyState3D) -> void:
	var prior := _velocity
	var previous_spin := _spin
	_velocity = state.linear_velocity
	_spin = state.angular_velocity
	var frame := Engine.get_physics_frames()
	var continuous_sample := frame == _last_frame + 1
	_last_frame = frame
	# Frozen followers and stowed items never submit a collision. A mobile
	# assembly reports from its single solver root and includes copied shapes.
	if not continuous_sample or frame < _next_frame or owner.freeze or owner.state != InteractableObject.State.WORLD:
		return
	if prior.distance_squared_to(_velocity) < 0.12 and previous_spin.distance_squared_to(_spin) < 0.36:
		return
	var space := state.get_space_state()
	var query := PhysicsShapeQueryParameters3D.new()
	query.exclude = [owner.get_rid()]
	query.collision_mask = owner.collision_mask
	query.margin = 0.018
	for child in owner.get_children():
		if not child is CollisionShape3D or child.disabled or child.shape == null:
			continue
		query.shape = child.shape
		query.transform = state.transform * child.transform
		var hit := space.get_rest_info(query)
		if hit.is_empty():
			continue
		var other := instance_from_id(hit.collider_id) as PhysicsBody3D
		if other == null:
			continue
		var offset: Vector3 = hit.point - state.transform * state.center_of_mass_local
		var previous_point_velocity := prior + previous_spin.cross(offset)
		var speed := (Vector3(hit.linear_velocity) - previous_point_velocity).dot(hit.normal)
		if speed < MIN_SPEED:
			continue
		var first_id := owner.get_instance_id()
		var second_id := other.get_instance_id()
		var pair := "%d/%d" % [mini(first_id, second_id), maxi(first_id, second_id)]
		if _pair_until.get(pair, -1) > frame:
			continue
		var mass_kg := owner.mass
		if other is RigidBody3D and not other.freeze:
			mass_kg = owner.mass * other.mass / (owner.mass + other.mass)
		# Expire a quiet scene's old pairs when the next batch arrives.
		if _pair_until.size() >= 64:
			for key in _pair_until.keys():
				if _pair_until[key] <= frame:
					_pair_until.erase(key)
			if _pair_until.size() >= 64:
				return
		_next_frame = frame + maxi(1, ceili(0.16 * Engine.physics_ticks_per_second))
		_pair_until[pair] = _next_frame
		var first: Object = child.get_meta(&"fastener_body") if child.has_meta(&"fastener_body") else owner
		var second := FasteningSystem.logical_body(other, hit.shape)
		FacilitySound.play(owner, impact_cue(surface(first), surface(second), mass_kg), intensity(speed, mass_kg), hit.point)
		return
