extends RefCounted
## Shared operator actions. Third-person targeting needs both a visible
## reticle hit and a clear path from the body's real eye to that point.
## Include projection offsets and the live viewport's stretch/letterbox.
## The basis is used only for sight rays, never to drive the camera.
static func center_view(camera: Camera3D) -> Transform3D:
	var center := camera.get_viewport().get_visible_rect().get_center()
	var view := camera.get_camera_transform()
	var direction := camera.project_ray_normal(center)
	if not direction.is_zero_approx():
		view.basis = Basis.looking_at(direction,view.basis.y)
	view.origin = camera.project_ray_origin(center)
	return view

static func sight(space: PhysicsDirectSpaceState3D, view: Transform3D, eye: Vector3, reach: float,
		mask: int, exclusions: Array[RID], third: bool, inside := true, housing: PhysicsBody3D = null) -> Dictionary:
	var origin := view.origin
	var query := PhysicsRayQueryParameters3D.create(origin,origin-view.basis.z*(reach+origin.distance_to(eye)),mask,exclusions)
	var hit := _ray(space,query,null if third else housing)
	if hit.is_empty() or not third: return hit
	var point: Vector3 = hit.position
	var offset := point-eye
	if offset.length() > reach or offset.is_zero_approx(): return {}
	query.from = eye
	query.to = point+offset.normalized()*.012
	query.hit_from_inside = inside
	var check := _ray(space,query,housing)
	if check.is_empty() or check.rid != hit.rid or check.position.distance_to(point) > .025: return {}
	return hit

## Step just inside each intersected optical proxy, still testing the
## rest of the same compound body, including its mounting surface.
static func _ray(space: PhysicsDirectSpaceState3D,query: PhysicsRayQueryParameters3D,housing: PhysicsBody3D) -> Dictionary:
	var hit := space.intersect_ray(query)
	if not housing: return hit
	for i in 4:
		if hit.is_empty() or FasteningSystem.logical_body(hit.collider,hit.shape) != housing: return hit
		var body: PhysicsBody3D = hit.collider
		var source := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
		if not source or not source.shape.has_meta(&"optical_sweep"): return hit
		if hit.position.distance_to(query.to) < .0005: return {}
		query.from = hit.position + query.from.direction_to(query.to)*.0005
		hit = space.intersect_ray(query)
	return {}

static func hold_ready(start: int, now := -1) -> bool:
	return (Time.get_ticks_usec() if now < 0 else now) - start >= PrecisionPlacement.HOLD_THRESHOLD_USEC

static func digit(event: InputEvent) -> int:
	if not event is InputEventKey or not event.pressed or event.alt_pressed or event.ctrl_pressed or event.meta_pressed or event.shift_pressed:
		return 0
	var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	return int(key)-KEY_0 if key>=KEY_1 and key<=KEY_9 else 0

# Translate the active InputMap once, including virtual actions. Fall
# back to logical keys for replay events without a physical keycode.
const BINDINGS := {
	&"move_forward": KEY_W, &"move_back": KEY_S, &"move_left": KEY_A, &"move_right": KEY_D,
	&"locomotion_jump": KEY_SPACE, &"locomotion_posture": KEY_ALT, &"locomotion_sprint": KEY_SHIFT,
	&"interact": KEY_E, &"drop_item": KEY_G, &"inventory_toggle": KEY_T
}

static func binding(event: InputEvent) -> int:
	for action in BINDINGS:
		if event.is_action(action): return BINDINGS[action]
	if event is InputEventKey:
		return event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	return KEY_NONE
