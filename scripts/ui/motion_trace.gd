extends Node2D
## F11 enables both the projected geometry and a six-second physics history.
## F12 exports the current window. No world, grip or camera writes.
const Probe := preload("res://scripts/ui/sole_probe.gd")
const LENGTH := 360
const AMBER := Color("ffc956")
const MINT := Color("65ffe0")
const ALERT := Color("ff684b")
const BLUE := Color("8ad1ff")
var enabled := false
var frames: Array[Dictionary] = []
var latest := {}
var _world: Node
var _actor: OtisController
var _pilot: OemPilot
var _subject: VehicleModule
var _tips: Array[Node3D] = []
var _probe := Probe.new()
var _camera: Camera3D
var _jump_edge := false
var _last_state := ""
var _writer := Thread.new()
var _last_export := ""
var _banner := ""
var _banner_until := 0

func setup(world: Node) -> void:
	_world = world
	_actor = world.get_node("Otis")
	_pilot = world.optics.pilot
	process_physics_priority = 20
	process_priority = 20
	z_index = 50

func toggle() -> void:
	enabled = not enabled
	visible = enabled
	set_process(enabled or _writer.is_started())
	set_physics_process(enabled)
	if enabled:
		frames.clear()
		latest = {}
		_subject = null
		_last_state = ""
		_probe = Probe.new()
		_banner = ""
		_jump_edge = false

func _physics_process(_delta: float) -> void:
	if not _world.world_ready: return
	var start := Time.get_ticks_usec()
	var tick := Engine.get_physics_frames()
	var rig: WayfarerRig = _actor.get_node("ICF01_Wayfarer")
	latest = {"tick":tick,"otis":_actor.global_transform,"otis_velocity":_actor.velocity,
		"posture":OtisLocomotion.Posture.keys()[_actor.locomotion.posture],
		"palm":rig.passive.reason,"weight":rig.passive.weight,"hands":[],"feet":[],
		"mode":"Otis","move":Input.get_vector("move_left","move_right","move_back","move_forward"),
		"jump":_jump_edge}
	_jump_edge = false
	for limb in rig.limbs:
		latest.hands.append({"name":"Otis "+limb.label,"pose":limb.hand.global_position,
			"owner":String(rig.owners.owner(limb.hand)),"target":rig.owners.target(limb.hand)})
	_tips.clear()
	if is_instance_valid(_pilot.control): _subject = _pilot.control
	if is_instance_valid(_subject) and _world.fastening.usable_body(_subject):
		_machine(_world.machines.describe(_subject))
	var state := "%s / %s / %s / %s / %s" % [latest.mode,latest.posture,latest.get("power",false),
		latest.get("stance",""),latest.get("steering","")]
	latest.transition = state if state!=_last_state else ""
	_last_state = state
	latest.sampling_us = Time.get_ticks_usec()-start
	if frames.size()>=LENGTH: frames.pop_front()
	frames.append(latest)

func _machine(m: Dictionary) -> void:
	var active := _subject==_pilot.control
	var gait: OemGait = _world.robotics.gait if active else _world.robotics._stances.get(_subject)
	var steering = _world.optics.steering
	latest.mode = "Pilot" if active else "Parked"
	latest.merge({"id":m.machine_id,"root":m.root.global_transform,
		"forward":m.forward,"mass_kg":m.mass_kg,"power":m.oem_powered,"bank_wh":m.charge_wh,
		"available_w":m.available_w,"allocated_oem_w":m.oem_w,"scale":m.oem_scale,
		"parts":[],"stance":gait.status if gait else m.status,
		"assist_nm":gait.last_torque if gait else Vector3.ZERO})
	if active:
		var selected: VehicleModule = _world.optics.selected
		if is_instance_valid(selected):
			latest.optic = WorldEntities.id_for(selected)
			latest.pan_tilt_rad = Vector2(_world.optics._yaw_target,_world.optics._pitch_target)
		latest.move = _pilot.move
		latest.merge({"steering":steering.label(),"error_deg":rad_to_deg(steering.residual),
			"follow_deg":Vector2(rad_to_deg(steering.ENTER),rad_to_deg(steering.EXIT)),
			"turn":steering.command,"rejected":steering.reason,"manual_yaw":_pilot.yaw,
			"boost":_pilot.boost,"crouch":_pilot.crouch,"engineering":_pilot.engineering,
			"chase":_world.optics.external,"arm_status":_pilot.status})
	var center := Vector3.ZERO
	for body in m.roots:
		if body is RigidBody3D:
			var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
			if state: center += body.to_global(state.center_of_mass_local)*body.mass
	if m.mass_kg>0.: latest.com = center/m.mass_kg
	if m.root is RigidBody3D:
		latest.angular_velocity = m.root.angular_velocity
		latest.linear_velocity = m.root.linear_velocity
	for part in m.members:
		if part.has_meta(&"stock_recipe"):
			latest.parts.append([WorldEntities.id_for(part),String(part.get_meta(&"stock_recipe"))])
	_probe.begin(_actor,m.roots)
	for leg: VehicleModule in m.roles.get(&"leg",[]):
		if not leg.has_meta(&"oem_rig"): continue
		var foot := _probe.foot(_world.fastening,leg)
		if gait and leg.functional() and m.oem_powered and m.oem_scale>0.:
			foot.owner = "manual" if active and _pilot._pose.has(leg) else ("gait" if active else "balance")
		latest.feet.append(foot)
		_tips.append(leg.get_meta(&"oem_rig").joints.back())
	latest.hull = _probe.hull()
	for arm: VehicleModule in m.roles.get(&"arm",[]):
		if not arm.has_meta(&"oem_rig"): continue
		var rig: Dictionary = arm.get_meta(&"oem_rig")
		var limits := []
		for link in rig.joints: limits.append(link.range_deg)
		var grip = _pilot.grips.get(arm) if active else null
		latest.hands.append({"name":WorldEntities.id_for(arm),"pose":rig.datum.global_position,
			"owner":String(_pilot.owners.owner(arm)) if active else "parked",
			"target":_pilot.owners.target(arm) if active else Vector3.ZERO,
			"swing_deg":rig.get("actual_swing",Vector3.ZERO),"target_swing_deg":rig.get("swing",Vector3.ZERO),
			"limits_deg":limits,"angles_deg":rig.angles.duplicate(),"targets_deg":rig.targets.duplicate(),
			"grip_n":grip.load_n if grip else 0.,"status":grip.status if grip else ""})

func _process(_delta: float) -> void:
	if _writer.is_started() and not _writer.is_alive():
		var result: Dictionary = _writer.wait_to_finish()
		_banner_until = Time.get_ticks_msec()+3500
		if result.issue==OK:
			_last_export = result.path
			_banner = "Saved  "+_last_export
			print("Motion trace · ",ProjectSettings.globalize_path(_last_export))
		else:
			_banner = "Motion export failed · "+error_string(result.issue)
		_world.get_node("InteractionUI").show_feedback(_banner)
		set_process(enabled)
	if not enabled or latest.is_empty(): return
	# Sample presentation transforms only on an actual process frame. A
	# missing sample means no frame ran between adjacent physics ticks.
	latest.frame = Engine.get_process_frames()
	for i in _tips.size():
		if is_instance_valid(_tips[i]) and _tips[i].is_inside_tree():
			latest.feet[i].presented = _tips[i].get_global_transform_interpolated()
	_camera = get_viewport().get_camera_3d()
	if _camera: latest.camera = _camera.global_transform
	queue_redraw()

# Portable JSON numbers and arrays, including column vectors for each
# transform. Keep the expensive conversion out of the physics callback.
static func _encode(value: Variant) -> Variant:
	if value is Transform3D:
		return [_encode(value.basis.x),_encode(value.basis.y),_encode(value.basis.z),_encode(value.origin)]
	if value is Vector2: return [value.x,value.y]
	if value is Vector3: return [value.x,value.y,value.z]
	if value is Array or value is PackedVector3Array:
		var items := []
		for item in value: items.append(_encode(item))
		return items
	if value is Dictionary:
		var record := {}
		for key in value: record[key] = _encode(value[key])
		return record
	return value

func save() -> String:
	if frames.is_empty(): return "No motion samples yet"
	if _writer.is_started(): return "Motion export in progress"
	# Older records contain only immutable samples. The process callback
	# can still add presentation fields to the current tick.
	var snapshot := frames.duplicate()
	snapshot[-1] = latest.duplicate(true)
	var data := {"version":1,"positions":"metres","transform_columns":["x","y","z","origin"],
		"hz":Engine.physics_ticks_per_second,"threshold_mm":Probe.DEPTH_MM,"frames":snapshot}
	var path := "user://motion-%d-%d.json" % [int(Time.get_unix_time_from_system()),Time.get_ticks_usec()]
	var error := _writer.start(_publish.bind(path,data))
	if error!=OK: return "Motion trace unavailable · "+error_string(error)
	set_process(true)
	return "Exporting motion trace…"

static func _publish(path: String,data: Dictionary) -> Dictionary:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if not file: return {"issue":FileAccess.get_open_error()}
	file.store_string(JSON.stringify(_encode(data)))
	file.flush()
	var result := file.get_error()
	file.close()
	return {"path":path,"issue":result}

func _exit_tree() -> void:
	if _writer.is_started(): _writer.wait_to_finish()

func _marker(point: Vector3,color: Color,radius: float) -> void:
	if not _camera.is_position_behind(point):
		draw_circle(_camera.unproject_position(point),radius,color)

func _segment(a: Vector3,b: Vector3,color: Color) -> void:
	if not _camera.is_position_behind(a) and not _camera.is_position_behind(b):
		draw_line(_camera.unproject_position(a),_camera.unproject_position(b),color,2.)

func _limits(spans: Array,angles: Array) -> String:
	var values := PackedStringArray()
	for i in mini(spans.size(),angles.size()):
		values.append("%d ‹%d› %d" % [roundi(spans[i].x),roundi(angles[i]),roundi(spans[i].y)])
	return "   ".join(values)

func _draw() -> void:
	if not is_instance_valid(_camera) or latest.is_empty(): return
	var lines := PackedStringArray(["F11   MOTION   /   %s      %d ticks    F12 export" % [latest.mode,frames.size()],
		"%s   ·   Palm %s   %.0f%%" % [latest.posture,latest.palm,latest.weight*100.]])
	if _banner_until>Time.get_ticks_msec(): lines.append(_banner)
	if latest.has("steering"):
		lines.append("%s   %.1f°   /   Follow %.0f° → %.0f°   %s" % [latest.steering,latest.error_deg,
			latest.follow_deg.x,latest.follow_deg.y,latest.rejected])
	if latest.has("power"):
		lines.append("%s   ·   %.0f W   ·   %s" % [latest.id,latest.allocated_oem_w,latest.stance])
		lines.append("Gold COM · Mint hull · Red collider depth > 3 mm")
		var hull: PackedVector3Array = latest.hull
		for i in hull.size():
			_marker(hull[i],MINT,3.)
			if i>0: _segment(hull[i-1],hull[i],MINT)
		if latest.has("com"):
			_marker(latest.com,AMBER,6.)
			if hull.size()>0:
				_segment(latest.com,Vector3(latest.com.x,hull[0].y,latest.com.z),AMBER)
	for foot in latest.feet:
		for box in foot.boxes:
			for sample in box.corners:
				var color := BLUE if sample.depth_mm==null else (ALERT if sample.depth_mm>Probe.DEPTH_MM else MINT)
				_marker(sample.point,color,3.)
		if lines.size()<14:
			var mm := "—" if foot.depth_mm==null else "%+.1f mm" % foot.depth_mm
			lines.append("%s %s  %s  %s   rubber %.1f mm%s" % [foot.family,foot.owner,
				"floor" if foot.supported else "free",mm,foot.compression_mm,
				" part" if foot.limited else (" 100ms+" if foot.over_budget_ticks>=6 else "")])
			lines.append("  "+_limits(foot.limits_deg,foot.limbs))
	for hand in latest.hands:
		if hand.target!=Vector3.ZERO:
			_marker(hand.target,BLUE,5.)
			_segment(hand.pose,hand.target,BLUE)
		if lines.size()<20:
			var detail := "  %.0f N  %s" % [hand.grip_n,hand.status] if hand.has("grip_n") else ""
			lines.append("%s   %s%s" % [hand.name,hand.owner,detail])
			if hand.has("angles_deg"): lines.append("  "+_limits(hand.limits_deg,hand.angles_deg))
	var zone := get_viewport_rect().size
	var width := minf(424.,zone.x*.48)
	# Leave the pilot tool readout on the right. When F3 occupies the
	# left edge put the trace below the readout instead.
	var ui := _world.get_node("InteractionUI")
	var other: bool = ui.debug_label.is_visible_in_tree()
	var top := maxf(72.,ui.tool_readout.position.y+ui.tool_readout.size.y+6.) if other else 72.
	var left := zone.x-width-14 if other else 16.
	var area := Rect2(left,top,width,lines.size()*18.+18.)
	draw_rect(area,Color(.02,.055,.075,.9))
	for i in lines.size():
		draw_string(ThemeDB.fallback_font,area.position+Vector2(10,20+18*i),lines[i],HORIZONTAL_ALIGNMENT_LEFT,
			width-20,13,AMBER if i==0 else Color("e1efee"))
