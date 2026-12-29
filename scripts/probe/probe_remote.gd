class_name ProbeRemote
extends "res://scripts/actions/remote_input.gd"
## A transient pilot, independent optics and one physically simulated chassis.
const MAX_BANK := deg_to_rad(65.0)
const ROLL_RATE := deg_to_rad(105.0)
const TILT_STEP := deg_to_rad(14.0)
var actor: OtisController
var probe: ObservationProbe
var camera: Camera3D
var fpv := true
var roll_angle := 0.0
var roll_target := 0.0
var aim := Quaternion.IDENTITY
var exterior := false
var nesting := false
var connected := false
var _tilt_hold := 0.0

func active() -> bool:
	return connected

# Scene groups and item serials span sessions. Resolve the nearest registered
# Facility on each side, including when staging beneath an existing scene.
static func _facility(node: Node) -> Node:
	var facility: Node
	while node != null:
		if node.is_queued_for_deletion(): return null
		if facility == null and node.has_meta(WorldEntities.AUTHORED):
			facility = node
		node = node.get_parent()
	return facility

static func can_link(source: Node3D, item: ObservationProbe) -> bool:
	if not is_instance_valid(source) or not is_instance_valid(item) or not source.is_inside_tree() or not item.is_inside_tree():
		return false
	if not item.deployable() or source.get_world_3d() != item.get_world_3d():
		return false
	var facility := _facility(source)
	return facility != null and facility.world_ready and facility == _facility(item)

func start(item: ObservationProbe) -> bool:
	if connected or not can_link(actor, item) or not actor.controls_enabled or actor.vehicle_seated or actor.physical_grip.active or actor.placement.is_active() or actor.locomotion.climbing: return false
	var ui := actor.get_parent().get_node("InteractionUI")
	if ui.crane_control.active() or ui.strap_mode.active or actor.equipment.dumping or actor.view_camera.orbiting:
		return false
	if item.mode == "idle" and not item.launch(): return false
	probe = item
	if probe.mode == "nested": probe.mode = "surface"
	begin_input()
	connected = true
	exterior = false
	nesting = false
	roll_angle = 0.0
	roll_target = 0.0
	_tilt_hold = 0.0
	# Heading is also present in older world saves. Select a well-defined
	# meridian when reconnecting to a probe looking directly up or down.
	var reference := Vector3.BACK if absf(probe.heading.y) > 0.999 else Vector3.UP
	aim = Basis.looking_at(probe.heading, reference).get_rotation_quaternion()
	actor.set_tool_aiming(false)
	actor.locomotion.cancel_input()
	ui.cancel_hold()
	ui.suspend_tool_input()
	ui.turning = null
	actor.controls_enabled = false
	actor.probe_piloting = true
	camera = Camera3D.new()
	camera.near = .006
	camera.fov = 76
	camera.cull_mask = actor.view_camera.cull_mask
	actor.get_parent().add_child(camera)
	probe.tree_exiting.connect(finish,CONNECT_ONE_SHOT)
	FacilitySound.play(probe,&"probe_latch",.45)
	tick(0.0)
	camera.make_current()
	return true

func finish() -> void:
	if not connected: return
	connected = false
	if is_instance_valid(probe):
		if probe.tree_exiting.is_connected(finish): probe.tree_exiting.disconnect(finish)
		probe.set_command(Vector3.ZERO,false)
		probe.shell.show()
		FacilitySound.play(probe,&"probe_latch",.35)
	end_input()
	if is_instance_valid(actor) and actor.is_inside_tree():
		actor.controls_enabled = true
		actor.probe_piloting = false
		actor.locomotion.cancel_input()
		actor.view_camera.restore_view()
	if is_instance_valid(camera): camera.queue_free()
	camera = null
	probe = null

func optical_basis() -> Basis:
	return Basis(aim * Quaternion(Vector3.FORWARD, roll_angle))

func _steer(motion: Vector2) -> void:
	var delta := motion * actor.mouse_sensitivity
	var bank := Quaternion(Vector3.FORWARD, roll_angle)
	var view := aim * bank
	var yaw_axis := view * Vector3.UP if fpv else Vector3.UP
	view = Quaternion(yaw_axis, -delta.x) * view * Quaternion(Vector3.RIGHT, -delta.y)
	aim = (view * bank.inverse()).normalized()

func route(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		finish()
		return
	if not can_link(actor, probe):
		finish()
		return
	if event is InputEventMouseMotion:
		# Physical screen pixels keep captured mouse sensitivity independent of viewport stretch.
		var motion: Vector2 = event.screen_relative
		_steer(event.relative if motion.is_zero_approx() else motion)
	elif event is InputEventMouseButton:
		var button: MouseButton = event.button_index
		if button in [MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT] and event.pressed:
			var step := -1.0 if button == MOUSE_BUTTON_WHEEL_LEFT else 1.0
			var factor: float = event.factor if event.factor > 0.0 else 1.0
			roll_target = clampf(roll_target + step * factor * TILT_STEP * _sensitivity(), -MAX_BANK, MAX_BANK)
			_tilt_hold = 0.30
		elif button in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if event.pressed: buttons[button] = true
			else: buttons.erase(button)
	elif event is InputEventKey and not event.echo:
		var key := _key(event)
		if event.pressed:
			keys[key] = true
			match key:
				KEY_C: exterior = not exterior
				KEY_V: fpv = not fpv
				KEY_SPACE:
					if probe.mode == "surface":
						nesting = false
						probe.jump_from_surface()
				KEY_E:
					nesting = false
					if probe.mode == "flight": probe.attach_surface(-optical_basis().z)
					else: probe.detach_surface()
				KEY_N:
					nesting = probe.nest(-optical_basis().z)
		else: keys.erase(key)

func _sensitivity() -> float:
	return actor.placement.mechanical_settings.values.controls.probe_roll_sensitivity

func _update_bank(delta: float) -> void:
	var direction := float(keys.has(KEY_R)) - float(keys.has(KEY_Q))
	var rate := ROLL_RATE * _sensitivity()
	_tilt_hold = maxf(0, _tilt_hold - delta)
	if not is_zero_approx(direction):
		roll_target = clampf(roll_target + direction * rate * delta, -MAX_BANK, MAX_BANK)
	elif not fpv and _tilt_hold <= 0:
		roll_target = move_toward(roll_target, 0, rate * delta)
	roll_angle = move_toward(roll_angle, roll_target, rate * delta)
	if not fpv:
		# Gently correct incidental bank towards the nearest level horizon.
		# Near a pole the horizon has no unique direction. Keeping the
		# current meridian there avoids a sudden half-turn during loops.
		var base := Basis(aim)
		var level := Vector3.UP.cross(base.z)
		if level.length_squared() > 0.02:
			level = level.normalized()
			if level.dot(base.x) < 0: level = -level
			var correction := base.x.signed_angle_to(level, -base.z)
			aim = (aim * Quaternion(Vector3.FORWARD, clampf(correction, -delta, delta))).normalized()

func tick(delta := 1.0 / 60.0) -> void:
	if not connected: return
	if not can_link(actor, probe) or (nesting and probe.mode=="nested"):
		finish()
		return
	if nesting and probe.mode == "flight": nesting = false
	_update_bank(delta)
	var look := optical_basis()
	var forward := -look.z
	var right := look.x
	var ascend := float(buttons.has(MOUSE_BUTTON_RIGHT)) - float(buttons.has(MOUSE_BUTTON_LEFT))
	if probe.mode=="surface":
		right = right.slide(probe.up_normal)
		if right.length_squared() < .01: right = forward.cross(probe.up_normal)
		right = right.normalized()
		forward = probe.up_normal.cross(right).normalized()
		if forward.dot(-look.z)<-.1 or (absf(forward.dot(-look.z))<=.1 and forward.y<0): forward = -forward
		ascend = 0
	var direction := forward*(float(keys.has(KEY_W))-float(keys.has(KEY_S))) + right*(float(keys.has(KEY_D))-float(keys.has(KEY_A))) + Vector3.UP*ascend
	probe.set_optical_basis(look)
	var fine := keys.has(KEY_CTRL)
	probe.set_command(direction, fine, keys.has(KEY_SHIFT) and not fine)
	probe.shell.visible = exterior
	var eye := probe.global_position-look.z*.018
	if exterior:
		var wanted := probe.global_position+look*Vector3(0,.095,.32)
		var hit := probe.ray(probe.global_position,wanted)
		eye = wanted if hit.is_empty() else Vector3(hit.position)+Vector3(hit.normal)*.009
		var sight := eye.direction_to(probe.global_position)
		if sight.length_squared() > 0.99:
			var up := look.y if absf(sight.dot(look.y)) < .99 else look.x
			look = Basis.looking_at(sight,up)
	camera.global_transform = Transform3D(look,eye)

# A department owns its own ten channels. The save records identities only.
# Resolve live bodies from this department again on every request, including
# after retrieving a probe from a satchel, or replacing a world on Continue.
const CHANNELS := 10
var _links: Array = []
var link_message := ""
var link_notice := 0.0
var show_links := false

static func validate_links(value: Variant, records: Dictionary) -> String:
	if not value is Array or value.size()!=CHANNELS:
		return "Expected ten OP/01 link slots."
	var seen := {}
	for serial in value:
		if not serial is String: return "Invalid OP/01 serial."
		if serial=="": continue
		var row: Variant = records.get(serial)
		if seen.has(serial) or not row is Dictionary or row.get("definition")!="op01" or not row.get("probe") is Dictionary:
			return "Unknown or repeated OP/01 link."
		seen[serial]=true
	return ""

func _index_probes() -> void:
	if not _links.is_empty(): return
	var world := _facility(actor)
	if not world or not world.get("wake"): return
	_links.resize(CHANNELS)
	_links.fill("")
	var index := 0
	for item in world.builder_items.values():
		if not is_instance_valid(item) or not item is ObservationProbe: continue
		var id := WorldEntities.id_for(item)
		if id.is_empty() or id in _links: continue
		_links[index] = id
		index += 1
		if index == CHANNELS: break

func snapshot_links() -> Array:
	_index_probes()
	return _links.duplicate()

func restore_links(value: Array) -> void:
	# The checkpoint reader has already checked these against the inventory.
	_links=value.duplicate()

func channel(item: ObservationProbe) -> int:
	_index_probes()
	var serial := WorldEntities.id_for(item)
	return -1 if serial.is_empty() else _links.find(serial)

func _resolve(id: String) -> ObservationProbe:
	if id.is_empty(): return null
	var world := _facility(actor)
	if not world or not world.world_ready or not world.get("wake"): return null
	for item in world.builder_items.values():
		if not is_instance_valid(item) or not item is ObservationProbe or WorldEntities.id_for(item)!=id: continue
		if _facility(item)!=world or not item.is_inside_tree() or item.get_world_3d()!=actor.get_world_3d(): return null
		return item
	return null

func availability(id: String) -> String:
	if id=="": return "EMPTY"
	var item := _resolve(id)
	if not item: return "OFFLINE"
	if item == probe: return "PILOT"
	if item.storage_owner == actor.equipment.container: return "SATCHEL"
	if item.storage_owner: return "STORED"
	if item == actor.equipment.held_item(): return "IN HAND"
	if not item.deployable(): return "BUSY"
	return "READY" if item.mode=="idle" else item.mode.to_upper()

func _assign(index: int) -> String:
	var item := probe if active() else actor.target_hit().get("collider") as ObservationProbe
	if not can_link(actor,item): return "Aim at an OP/01 in reach or pilot one to assign it."
	var id := WorldEntities.id_for(item)
	if _resolve(id)!=item: return "Unavailable in this department."
	var before := _links.find(id)
	if before==index:
		_links[index]=""
		return "Link cleared. The probe stays in place."
	if before>=0: _links[before]=_links[index]
	_links[index]=id
	return "Assigned %s. F7 saves after returning to Otis." % id

func _select_link(index: int) -> String:
	var id: String = _links[index]
	if id=="": return "Unassigned. Aim at an OP/01 and press Ctrl+Shift+%d."%((index+1)%10)
	var item := _resolve(id)
	if not item: return "Signal lost. Check the probe in this department."
	if item==probe:
		finish()
		return "Returned to Otis."
	var in_bag := item.storage_owner == actor.equipment.container
	var held := item == actor.equipment.held_item()
	if in_bag or held:
		if active(): return "Return to Otis to deploy this unit."
		if actor.get_tree().current_scene!=_facility(actor): return "Deployment unavailable."
		if actor.awakening.arms_out==2: return "Service a hand drive to deploy this unit."
		if in_bag and actor.equipment.held_item(): return "Free your hand to deploy this unit."
		# Use the ordinary hand or inventory transaction. A swept path and
		# clearance check succeed before ownership changes. Remote containers
		# are deliberately excluded. No spare instance is created.
		var outcome := actor.equipment.retrieve(item) if in_bag else actor.equipment.drop()
		if not outcome.ok: return outcome.message
	if not can_link(actor,item):
		return "Retrieve this probe at its container." if item.storage_owner else "Release the probe into clear space."
	if active(): finish()
	if not start(item): return "Finish the current interaction first."
	return "Linked to %s." % id

func link_key(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.alt_pressed or event.meta_pressed: return false
	var key := _key(event)
	if key==KEY_F2 and not event.shift_pressed and not event.ctrl_pressed:
		if not event.echo:
			show_links=not show_links
			link_notice=0.
		return true
	if not event.shift_pressed or key<KEY_0 or key>KEY_9: return false
	if event.echo: return true
	_index_probes()
	if _links.size()!=CHANNELS: return false
	var index := 9 if key==KEY_0 else key-KEY_1
	var message := _assign(index) if event.ctrl_pressed else _select_link(index)
	link_message = "%02d     %s"%[index+1,message]
	link_notice = 3.
	return true
