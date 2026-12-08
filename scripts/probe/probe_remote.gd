class_name ProbeRemote
extends RefCounted
## One transient operator session. Cameras and held keys never enter a world save.
var actor: OtisController
var probe: ObservationProbe
var camera: Camera3D
var keys := {}
var yaw := 0.0
var pitch := 0.0
var exterior := false
var nesting := false
var connected := false

func active() -> bool:
	return connected

func start(item: ObservationProbe) -> bool:
	if connected or not actor.controls_enabled or not is_instance_valid(item) or actor.vehicle_seated or actor.physical_grip.active or actor.placement.is_active() or actor.locomotion.climbing or not item.deployable(): return false
	var ui := actor.get_parent().get_node("InteractionUI")
	if ui.crane_control.active() or ui.strap_mode.active or actor.equipment.dumping or actor.view_camera.orbiting:
		return false
	probe = item
	if probe.mode == "idle" and not probe.launch(): return false
	if probe.mode == "nested": probe.mode = "surface"
	keys.clear()
	connected = true
	exterior = false
	nesting = false
	yaw = atan2(-probe.heading.x,-probe.heading.z)
	pitch = asin(clampf(probe.heading.y,-1,1))
	actor.set_tool_aiming(false)
	actor.locomotion.cancel_input()
	actor.physical_grip.release()
	actor.controls_enabled = false
	actor.probe_piloting = true
	camera = Camera3D.new()
	camera.near = .006
	camera.fov = 76
	camera.cull_mask = actor.view_camera.cull_mask
	actor.get_parent().add_child(camera)
	probe.tree_exiting.connect(finish,CONNECT_ONE_SHOT)
	FacilitySound.play(probe,&"probe_latch",.45)
	tick()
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
	var movement := {KEY_W:"move_forward",KEY_S:"move_back",KEY_A:"move_left",KEY_D:"move_right",KEY_SHIFT:"locomotion_sprint",KEY_SPACE:"locomotion_jump"}
	for key in keys:
		if movement.has(key): Input.action_release(movement[key])
	keys.clear()
	if is_instance_valid(actor) and actor.is_inside_tree():
		actor.controls_enabled = true
		actor.probe_piloting = false
		actor.view_camera.restore_view()
	if is_instance_valid(camera): camera.queue_free()
	camera = null
	probe = null

func route(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		finish()
		return
	if not is_instance_valid(probe) or not probe.deployable():
		finish()
		return
	if event is InputEventMouseMotion:
		yaw -= event.relative.x*actor.mouse_sensitivity
		pitch = clampf(pitch-event.relative.y*actor.mouse_sensitivity,-1.50,1.50)
	elif event is InputEventKey and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if event.pressed:
			match key:
				KEY_C: exterior = not exterior
				KEY_E:
					nesting = false
					if probe.mode == "flight": probe.attach_surface(-camera.global_basis.z)
					else: probe.detach_surface()
				KEY_N:
					nesting = probe.nest(-camera.global_basis.z)
			keys[key] = true
		else: keys.erase(key)

func tick() -> void:
	if not connected: return
	if not is_instance_valid(probe) or not probe.deployable() or (nesting and probe.mode=="nested"):
		finish()
		return
	var look := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	var forward := -look.z
	var right := look.x
	var ascend := float(keys.has(KEY_SPACE))-float(keys.has(KEY_CTRL))
	if probe.mode=="surface":
		right = right.slide(probe.up_normal)
		if right.length_squared() < .01: right = forward.cross(probe.up_normal)
		right = right.normalized()
		forward = probe.up_normal.cross(right).normalized()
		# A wall seen head-on maps forward to climb. Keep sideways views intuitive.
		if forward.dot(-look.z)<-.1 or (absf(forward.dot(-look.z))<=.1 and forward.y<0): forward = -forward
		ascend = 0
	var direction := forward*(float(keys.has(KEY_W))-float(keys.has(KEY_S))) + right*(float(keys.has(KEY_D))-float(keys.has(KEY_A))) + Vector3.UP*ascend
	probe.heading = -look.z
	probe.set_command(direction,keys.has(KEY_SHIFT))
	probe.shell.visible = exterior
	var eye := probe.global_position-look.z*.018
	if exterior:
		var wanted := probe.global_position+look*Vector3(0,.095,.32)
		var hit := probe.ray(probe.global_position,wanted)
		eye = wanted if hit.is_empty() else Vector3(hit.position)+Vector3(hit.normal)*.009
		look = Basis.looking_at(eye.direction_to(probe.global_position),Vector3.UP)
	camera.global_transform = Transform3D(look,eye)
