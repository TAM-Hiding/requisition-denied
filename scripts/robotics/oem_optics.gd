class_name OemOptics
extends Node
## The viewport is a transient instrument. Hardware remains on the original
## bodies and camera selection neither turns nor takes over a machine.
const OpticSkin := preload("res://scripts/robotics/optic_skin.gd")
const AXIS := ^"Azimuth/Elevation/EntrancePupil"
const FAN := ^"Azimuth/Elevation/EntrancePupil/Sight"
const FIELD := {"oem_stub":65.0, "oem_stalk":73.0, "oem_head_1":86.0, "oem_head_2":65.0, "oem_head_3":38.0}
const PITCH := deg_to_rad(82.)
const Actions := preload("res://scripts/actions/body_actions.gd")
const PITCH_RATE := PI*1.5
const PAN := [70.0,85.0,55.0]
const UV_RANGE := 3.0
const Pilot := preload("res://scripts/robotics/oem_pilot.gd")
const Steering := preload("res://scripts/robotics/pilot_steering.gd")
var steering := Steering.new()
var pilot := Pilot.new(self)
var _inputs := preload("res://scripts/actions/remote_input.gd").new()
var world: Node
var actor: OtisController
var camera: Camera3D
var selected: VehicleModule
var control: VehicleModule
var status := ""
var _pitch_target := 0.0
var _yaw_target := 0.0
var _connected := false
var external := false
var _orbit_pitch := .35
var _orbit_yaw := 0.0
var _aim_look := Vector2.ZERO
var _external_ready := false
var shoulder_view := false
var zoom := 1.0
var camera_relative := false
var precision_walk := false
var _travel_heading := Vector3.ZERO
var _travel_keys := Vector2.ZERO
var _intent := preload("res://scripts/locomotion/motion_intent.gd").new()
var _focus := Vector3.ZERO
var _radius := 0.
var _probe := SphereShape3D.new()
var _revealed: Array[Label3D] = []

static func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row in [
		["oem_stub","OC-1 · Stub camera",1,.72,3.0,.120,.134,.060,"Visible"],
		["oem_stalk","OC-3 · Stalk camera",1,1.23,4.0,.120,.418,.240,"Visible · 300 mm stalk"],
		["oem_head_1","OH-I · Survey head",1,3.5,6.0,.190,.190,.108,"Wide"],
		["oem_head_2","OH-II · Service head",2,9.0,11.0,.290,.260,.150,"Visible + UV receiver and illuminator"],
		["oem_head_3","OH-III · Mill head",3,21.0,18.0,.380,.345,.205,"Telephoto"]]:
		var head: bool = row[0].begins_with("oem_head")
		var width: float = OpticSkin.PLATES[row[2]-1] if head else .120
		var entry := VehicleCatalog.item(row[0],"head" if head else "camera",row[1],row[3],Vector3(row[5],row[6],width))
		entry.stage = row[2]
		entry.power_w = row[4]
		entry.center_of_mass = Vector3.UP*float(row[7])
		entry.interface = "%.0f mm square · %.0f mm centres" % [width*1000,(width-.032)*1000]
		entry.rating = "%s · %d° vertical · 360° pan · ±82° tilt" % [row[8],FIELD[row[0]]]
		entry.description = "Optical axis follows the flange arrow. Seat the base flush and fasten the exposed pads."
		result.append(entry)
	return result

static func build(body: VehicleModule,entry: Dictionary) -> void:
	OpticSkin.build(body,entry)
	var origin := body.get_node(AXIS) as Node3D
	origin.set_meta(&"vfov", FIELD[entry.recipe])
	var sight := MeshInstance3D.new()
	sight.name = "Sight"
	sight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sight.hide()
	origin.add_child(sight)

static func pose(body: VehicleModule,value: float) -> void:
	if body.module_kind == &"head":
		body.get_node("Azimuth").rotation.y = deg_to_rad(PAN[body.stage-1]*clampf(value,-1.0,1.0))

## Godot KEEP_HEIGHT. The four sides show the rectangular sensor bounds
## rather than an approximate circular field. Centre ray is local -Z.
static func cone(part: VehicleModule,show: bool) -> void:
	if not is_instance_valid(part) or not part.has_node(FAN):
		return
	var mesh := part.get_node(FAN) as MeshInstance3D
	mesh.visible = show
	if not show or not part.is_inside_tree():
		return
	var size := part.get_viewport().get_visible_rect().size
	if mesh.get_meta(&"viewport_size",Vector2.ZERO) == size:
		return
	mesh.set_meta(&"viewport_size",size)
	var h := tan(deg_to_rad(float(mesh.get_parent().get_meta(&"vfov")))*.5)*.45
	var w := h*size.x/maxf(1.0,size.y)
	var corners := [Vector3(w,h,-.45),Vector3(-w,h,-.45),Vector3(-w,-h,-.45),Vector3(w,-h,-.45)]
	var surface := ImmediateMesh.new()
	for edge in [false,true]:
		var ink := StandardMaterial3D.new()
		ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.cull_mode = BaseMaterial3D.CULL_DISABLED
		ink.albedo_color = Color(.21,.92,1,.86 if edge else .09)
		surface.surface_begin(Mesh.PRIMITIVE_LINES if edge else Mesh.PRIMITIVE_TRIANGLES,ink)
		for i in 4:
			surface.surface_add_vertex(Vector3.ZERO)
			surface.surface_add_vertex(corners[i])
			if edge:
				surface.surface_add_vertex(corners[i])
			surface.surface_add_vertex(corners[(i+1)%4])
		if edge:
			surface.surface_add_vertex(Vector3.ZERO)
			surface.surface_add_vertex(Vector3.FORWARD*.45)
		surface.surface_end()
	mesh.mesh = surface

static func _ordered(machine: Dictionary) -> Array[VehicleModule]:
	var parts: Array[VehicleModule] = []
	for part in machine.members:
		if part is VehicleModule and part.module_kind in [&"camera",&"head"] and part.has_node(AXIS):
			parts.append(part)
	parts.sort_custom(func(a,b): return WorldEntities.id_for(a).naturalnocasecmp_to(WorldEntities.id_for(b)) < 0)
	return parts

## Explicit assignments take precedence. Keep offline slots reserved.
## A merge collision is settled by serial without rewriting either module.
static func registry(machine: Dictionary) -> Dictionary:
	var views := {}
	var waiting: Array[VehicleModule] = []
	for part in _ordered(machine):
		if part.oem_slot > 0 and not views.has(part.oem_slot):
			views[part.oem_slot] = part
		else:
			waiting.append(part)
	for i in range(1,11):
		if waiting.is_empty(): break
		if not views.has(i): views[i] = waiting.pop_front()
	return views

static func primary(machine: Dictionary) -> VehicleModule:
	var head: VehicleModule
	var first: VehicleModule
	for part in _ordered(machine):
		if not part.functional(): continue
		if part.oem_primary: return part
		if first == null: first = part
		if head == null and part.module_kind == &"head": head = part
	return head if head != null else first

func configure(facility: Node) -> void:
	world = facility
	actor = world.get_node("Otis")
	camera = Camera3D.new()
	camera.name = "OnboardView"
	camera.near = .005
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.cull_mask = actor.view_camera.cull_mask
	add_child(camera)
	actor.view_camera.rig.remote_camera = camera

func active() -> bool:
	return _connected

func start(part: VehicleModule) -> String:
	if not is_instance_valid(part) or not part.has_node(AXIS) or not part.functional():
		return "Optical package offline"
	var machine: Dictionary = world.machines.describe(part)
	if not machine.controlled or not machine.oem_powered:
		return "Camera requires control and available power"
	var ui := world.get_node("InteractionUI")
	if _connected or actor.vehicle_seated or actor.placement.is_active() or actor.physical_grip.active or actor.view_camera.orbiting or ui.probe_remote.active() or ui.crane_control.active() or ui.strap_mode.active:
		return "Finish the current operation"
	_inputs.begin_input()
	actor.locomotion.cancel_input()
	ui.cancel_hold()
	ui.suspend_tool_input()
	actor.controls_enabled = false
	control = machine.cluster
	_connected = true
	camera_relative = true
	_select(part,machine)
	camera.make_current()
	return ""

func _select(part: VehicleModule,machine: Dictionary) -> void:
	if not is_instance_valid(part) or not part.functional():
		status = "View unavailable · Ctrl+Tab Primary"
		return
	steering.cancel()
	selected = part
	external = false
	_external_ready = false
	_yaw_target = selected.get_node("Azimuth").rotation.y
	_pitch_target = selected.get_node("Azimuth/Elevation").rotation.x
	cone(part,false)
	var slot: Variant = registry(machine).find_key(part)
	var label := part.oem_label if not part.oem_label.is_empty() else String(part.definition.display_name)
	status = "%s   ·   %s   ·   %s" % ["Ctrl+%d" % (int(slot)%10) if slot != null else "AUX",label,WorldEntities.id_for(part)]
	_follow()

func _follow() -> void:
	var pupil := selected.get_node(AXIS) as Node3D
	camera.global_transform = pupil.global_transform.orthonormalized()
	camera.fov = float(pupil.get_meta(&"vfov")) * _aim_scale()
	_hide_uv()
	if selected.get_meta(&"stock_recipe","") == "oem_head_2":
		for label in get_tree().get_nodes_in_group(&"uv_service_ink"):
			if not world.is_ancestor_of(label) or selected.is_ancestor_of(label):
				continue
			var offset: Vector3 = label.global_position-camera.global_position
			if offset.length() <= UV_RANGE and -camera.global_basis.z.dot(offset.normalized()) > .87:
				# The label is on the material and uses normal scene depth.
				label.show()
				_revealed.append(label)

func _aim_scale() -> float:
	return .68 if pilot.control and pilot.tool.aiming else 1.

## Keep the optical housing in the query. Its swept collision proxy
## encloses the pupil, so ignore initial overlap, never the entire RID
## which can also contain the deck, a wall or a tool rack.
func aim_hit(max_distance: float,exclude: Array[RID]=[]) -> Dictionary:
	if not active() or not is_instance_valid(selected) or not selected.functional(): return {}
	var pupil := selected.get_node(AXIS) as Node3D
	var hit := Actions.sight(camera.get_world_3d().direct_space_state,Actions.center_view(camera),
		pupil.global_position,max_distance,1|2,exclude,external,false,selected)
	return hit

## Stable mounting points define the framing, independent of the solver
## root, carried stock, battery placement and articulated link positions.
func _chase_frame(machine: Dictionary) -> Vector4:
	var roles: Dictionary = machine.roles
	var mounts: Array = [control]
	for kind in [&"leg",&"wheel",&"frame",&"deck",&"arm"]:
		if roles.has(kind):
			mounts = roles[kind]
			break
	var bounds := AABB(mounts[0].global_position,Vector3.ZERO)
	var span := 0.
	var depth := 0.
	for part in mounts:
		bounds = bounds.expand(part.global_position)
		if part.module_kind==&"leg" and part.has_meta(&"oem_rig"):
			var rig: Dictionary = part.get_meta(&"oem_rig")
			var reach: float = rig.datum.position.length()
			for length in rig.chain.lengths: reach += length
			depth = maxf(depth,reach)
	var center := bounds.get_center()
	for part in mounts: span = maxf(span,part.global_position.distance_to(center))
	# Fit the nominal sole and the top of the actual fixed mast at the
	# default pitch. Shoulder travel is covered without following a jaw.
	var height := .24
	for kind in [&"camera",&"head",&"arm",&"cluster"]:
		for part in roles.get(kind,[]):
			var offset: Vector3 = part.global_position-center
			height = maxf(height,offset.y+.20)
			span = maxf(span,offset.slide(Vector3.UP).length())
	var boom := maxf(1.35,maxf(2.4*span+.62,(height+depth+.15)*1.18))
	if roles.has(&"arm"): boom = maxf(boom,1.95)
	center.y += .5*(height-depth)
	return Vector4(center.x,center.y,center.z,boom)

## A transient chase view, not an additional optical module or operator.
func _follow_external(machine: Dictionary, delta: float) -> void:
	_hide_uv()
	var exclusions: Array[RID] = []
	for island in machine.roots:
		if island is PhysicsBody3D: exclusions.append(island.get_rid())
	var frame := _chase_frame(machine)
	var blend := 1. - exp(-10. * delta) if _external_ready else 1.
	_focus = _focus.lerp(Vector3(frame.x,frame.y,frame.z),blend)
	_radius = lerpf(_radius,frame.w,blend)
	var forward: Vector3 = machine.forward.slide(Vector3.UP).normalized()
	if forward.length_squared() < .1: forward = Vector3.FORWARD
	var back := -forward.rotated(Vector3.UP,_orbit_yaw)
	var distance := maxf(.24,_radius * zoom)
	var offset := (back*cos(_orbit_pitch)+Vector3.UP*sin(_orbit_pitch))*distance
	# Shift+C deliberately clears the reticle for manipulation. Filter
	# the whole boom together, then retract immediately on obstruction.
	var shoulder := Vector3.UP.cross(back)*_radius*.545 if shoulder_view else Vector3.ZERO
	offset += shoulder
	if _external_ready:
		offset = (camera.global_position-_focus).lerp(offset,blend)
	var safe := _clear_boom(_focus,offset,exclusions)
	camera.global_position = _focus + safe
	var target := _focus+shoulder*clampf(safe.length()/maxf(.001,offset.length()),0.,1.)
	var ray := camera.global_position-target
	if ray.length_squared() > .000001 and absf(ray.normalized().y) < .9999:
		camera.look_at(target,Vector3.UP)
	else:
		camera.global_basis = Basis.looking_at(-back,Vector3.UP)
	if (pilot.engineering and pilot.aim_assist) or (not pilot.engineering and pilot.equipped):
		camera.rotate_object_local(Vector3.UP,_aim_look.x)
		camera.rotate_object_local(Vector3.RIGHT,_aim_look.y)
	else:
		_aim_look = Vector2.ZERO
	camera.fov = 70.*_aim_scale()
	_external_ready = true

func _clear_boom(origin: Vector3, offset: Vector3, exclusions: Array[RID]) -> Vector3:
	if offset.is_zero_approx(): return Vector3.ZERO
	var space := camera.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	_probe.radius = clampf(_radius * .035,.035,.115)
	probe.shape = _probe
	probe.collision_mask = 1|2
	probe.exclude = exclusions
	probe.transform = Transform3D(Basis.IDENTITY,origin)
	probe.motion = offset
	var fraction := space.cast_motion(probe)[0]
	# A cast ignores an initial intersection. Keep a center-line guard
	# for very close surfaces and a narrow frame built around an obstacle.
	var ray := PhysicsRayQueryParameters3D.create(origin,origin+offset,1|2,exclusions)
	ray.hit_from_inside = true
	var hit := space.intersect_ray(ray)
	if not hit.is_empty():
		fraction = minf(fraction,origin.distance_to(hit.position)/offset.length())
	return offset * maxf(0.,fraction - .012/offset.length())

func orbit_motion(relative: Vector2) -> void:
	if (pilot.engineering and pilot.aim_assist) or (not pilot.engineering and pilot.tool.aiming):
		_aim_look.x = clampf(_aim_look.x-relative.x*actor.mouse_sensitivity,-1.25,1.25)
		_aim_look.y = clampf(_aim_look.y-relative.y*actor.mouse_sensitivity,-1.1,1.1)
		return
	_aim_look = Vector2.ZERO
	_orbit_yaw = fposmod(_orbit_yaw-relative.x*actor.mouse_sensitivity,TAU)
	_orbit_pitch = clampf(_orbit_pitch+relative.y*actor.mouse_sensitivity,-.18,1.2)

## A free orbit, aim or optic switch cannot redirect a held movement.
## Locked onboard yaw, like Otis, carries an active walk into a turn.
func motion_intent(machine: Dictionary):
	var axis := pilot.move
	var follow_turn := steering.is_locked() and not external and absf(steering.command)>.001 and not pilot.steering_constrained()
	if axis != _travel_keys or follow_turn:
		_travel_keys = axis
		_travel_heading = Vector3.ZERO
		if camera_relative and not axis.is_zero_approx():
			_travel_heading = -camera.global_basis.z.slide(Vector3.UP).normalized()
	if not _travel_heading.is_zero_approx():
		var fwd: Vector3 = machine.forward.slide(Vector3.UP).normalized()
		var wish := _travel_heading * axis.y + _travel_heading.cross(Vector3.UP) * axis.x
		axis = Vector2(wish.dot(fwd.cross(Vector3.UP)),wish.dot(fwd))
	var yaw := pilot.yaw
	if is_zero_approx(yaw) and not pilot.steering_constrained(): yaw = steering.command
	_intent.sample(axis,yaw,pilot.boost,pilot.crouch,pilot.jump)
	return _intent

func _hide_uv() -> void:
	for label in _revealed:
		if is_instance_valid(label): label.hide()
	_revealed.clear()

func tilt(pixels: float) -> void:
	if is_instance_valid(selected):
		_pitch_target = clampf(_pitch_target-pixels*actor.mouse_sensitivity,-PITCH,PITCH)

func _physics_process(delta: float) -> void:
	if not active(): return
	if not is_instance_valid(selected) or not selected.functional() or not is_instance_valid(control):
		finish()
		return
	var machine: Dictionary = world.machines.describe(selected)
	if machine.cluster != control or not machine.controlled or not machine.oem_powered or (pilot.control and machine.owner != "Remote pilot"):
		finish()
		return
	if pilot.control: steering.update(self,machine,delta)
	if external:
		_follow_external(machine,delta)
		return
	var pan := selected.get_node("Azimuth") as Node3D
	var carrier := selected.get_node("Azimuth/Elevation") as Node3D
	pan.rotation.y = rotate_toward(pan.rotation.y,_yaw_target,PITCH_RATE*delta)
	carrier.rotation.x = move_toward(carrier.rotation.x,_pitch_target,PITCH_RATE*delta)
	_follow()

func _exit_tree() -> void:
	# Teardown bypasses the normal Esc/focus path. The departing camera
	# must not make Otis current over a replacement scene.
	_disconnect(true)

func finish() -> void:
	_disconnect(false)

func _disconnect(interrupted: bool) -> void:
	if not active(): return
	steering.cancel()
	_inputs.end_input(world if interrupted else null)
	pilot.clear()
	_intent.stop()
	_travel_keys = Vector2.ZERO
	_travel_heading = Vector3.ZERO
	zoom = 1.
	shoulder_view = false
	camera_relative = false
	precision_walk = false
	_connected = false
	external = false
	_external_ready = false
	selected = null
	control = null
	_hide_uv()
	actor.controls_enabled = true
	actor.locomotion.cancel_input()
	if not interrupted: actor.view_camera.restore_view()

func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT] and active(): finish()

func route(event: InputEvent) -> bool:
	if not active(): return _inputs.consume_pilot_release(event)
	_inputs.capture(event)
	if not is_instance_valid(selected) or not selected.functional() or not is_instance_valid(control):
		finish()
		return true
	if pilot.control and event is InputEventKey and event.shift_pressed and event.is_action(Steering.ACTION):
		if event.pressed and not event.echo and not (event.alt_pressed or event.ctrl_pressed or event.meta_pressed):
			steering.reset(pilot)
		return true
	if pilot.control and event.is_action(Steering.ACTION,true):
		if event.is_action_pressed(Steering.ACTION): steering.cycle(pilot)
		return true
	if event is InputEventMouseMotion:
		if DisplayServer.get_name()!="headless" and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED: return true
		var relative: Vector2 = event.screen_relative if not event.screen_relative.is_zero_approx() else event.relative
		if pilot.control and pilot.look(relative): return true
		if external:
			orbit_motion(relative*_aim_scale())
		else:
			var angles := actor.look_motion(event,_aim_scale())
			_yaw_target = wrapf(_yaw_target-angles.x,-PI,PI)
			_pitch_target = clampf(_pitch_target-angles.y,-PITCH,PITCH)
			if pilot.control: steering.look(self,angles)
		return true
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			var direction := -1. if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.
			var steps: float = direction * (event.factor if event.factor > 0. else 1.)
			if external:
				zoom = clampf(zoom*pow(1.14,steps),.48,2.4)
			elif pilot.control:
				pilot.scroll(steps)
			return true
	if event.is_action_pressed("ui_cancel") or (not pilot.control and event.is_action_pressed("interact")) or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE):
		finish()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if key == KEY_Y and pilot.control and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
			if event.shift_pressed:
				if pilot._has_legs:
					precision_walk = not precision_walk
					pilot.notify("Precision walk" if precision_walk else "Normal walk")
				else: pilot.notify("Precision walk needs legs")
			else:
				camera_relative = not camera_relative
				_travel_keys = Vector2.ZERO
				_travel_heading = Vector3.ZERO
			return true
		if key == KEY_C and pilot.control and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
			steering.cancel()
			shoulder_view = event.shift_pressed and not (external and shoulder_view)
			external = event.shift_pressed or not external
			_external_ready = false
			if external:
				_orbit_yaw = 0.
				_aim_look = Vector2.ZERO
				_orbit_pitch = .35 if shoulder_view else .58
				_follow_external(world.machines.describe(control),0.)
			else:
				_follow()
			return true
		var digit := key >= KEY_0 and key <= KEY_9
		if event.ctrl_pressed and not event.shift_pressed and not event.alt_pressed and not event.meta_pressed and (digit or key == KEY_TAB):
			if not is_instance_valid(control):
				finish()
				return true
			var machine: Dictionary = world.machines.describe(control)
			if machine.cluster != control or not machine.controlled or not machine.oem_powered:
				finish()
				return true
			_select(primary(machine) if key == KEY_TAB else registry(machine).get(10 if key == KEY_0 else key-KEY_0),machine)
			return true
		elif digit and not pilot.control and not event.shift_pressed and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
			_inputs.keys.erase(key)
			# Restore Otis before interpreting belt input in his own context.
			finish()
			return false
	if pilot.control: pilot.route(event)
	return true
