class_name FusionTool
extends RefCounted

const WHIP := FusionEffects.WHIP_M
const REACH := 1.885
const STANDOFF := 0.806
const RETAIN := 0.125
const LEAD := 0.125
const TRAVEL := 0.050
const BATCH := 0.0025
const TACK := 0.006
const MASK := 1 | PrecisionPlacement.WORKPIECE_LAYER
var terminated := false
var target := Vector3.INF
var normal := Vector3.UP
var cart: WelderCart
var fx: FusionEffects
var actor: OtisController
var system: FasteningSystem
var last := {}
var trigger := false
var message := ""
var firing := false

func configure(world: Node) -> void:
	cart = world.welder
	actor = world.get_node("Otis")
	actor.locomotion.cart = cart
	system = world.fastening
	fx = FusionEffects.new()
	world.add_child(fx)

func clear() -> void:
	if is_instance_valid(fx):
		fx.stop_arc()
	actor.fusion_aiming = false
	_end_stroke()

func _end_stroke() -> void:
	terminated = false
	last.clear()
	trigger = false
	firing = false

func release() -> void:
	clear()
	cart.held = false
	cart.set_handle(false, actor)

func route(event: InputEvent, ui: CanvasLayer) -> bool:
	if event is InputEventMouseMotion or event.is_action("locomotion_posture") or event.is_action("debug_overlay"):
		return false
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.physical_keycode if event.physical_keycode else event.keycode
	var use := event.is_action_pressed("interact") and not event.is_echo()
	if cart.held or cart.handling:
		if use or event.is_action_pressed("ui_cancel") or (cart.handling and key == KEY_G):
			release()
		elif cart.handling and key == KEY_P:
			cart.parked = true
		elif cart.held and event.is_action("tool_secondary_aim"):
			actor.fusion_aiming = event.is_pressed() and ui.gameplay_input_allowed()
		elif cart.held and event.is_action("tool_primary"):
			trigger = event.is_pressed() and ui.gameplay_input_allowed()
			if not trigger:
				_end_stroke()
		return true
	if not (use or key in [KEY_G, KEY_P]) or not ui.gameplay_input_allowed() or actor.vehicle_seated or actor.placement.is_active() or actor.physical_grip.active:
		return false
	if actor.target_hit(true, 2.0).get("collider") != cart:
		return false
	ui.cancel_hold()
	if actor.view_camera.orbiting:
		ui.show_feedback("K · Exit camera orbit before using LF-01")
	elif key == KEY_P:
		cart.parked = not cart.parked
	elif actor.equipment.held_item() != null:
		ui.show_feedback("Stow your tool first")
	elif key == KEY_G:
		cart.set_handle(true,actor)
		if not cart.handling:
			ui.show_feedback("Move closer to the handle")
	else:
		clear()
		cart.held = true
	return true

static func in_range(socket: Vector3, nozzle: Transform3D) -> bool:
	return socket.distance_to(nozzle * FusionEffects.TAIL) <= WHIP

func tick(ui: CanvasLayer, hit: Dictionary, delta: float) -> void:
	var pose := actor.camera.global_transform
	var socket := cart.socket_position()
	firing = false
	target = Vector3.INF
	normal = Vector3.UP
	if cart.held:
		var eye := pose.origin
		var goal: Vector3 = hit.get("position", eye - pose.basis.z * REACH)
		# Extend the wrist with reach. While tracing, keep the tip near the
		# work even when the cursor passes over a much more distant surface.
		var distance := eye.distance_to(goal)
		if not last.is_empty() and is_instance_valid(last.a):
			distance = eye.distance_to(_at(last.cursor))
		var tip := eye + pose.basis * Vector3(.135,-.13,-clampf(distance - .40, .24, 1.115))
		var aim := goal if last.is_empty() or not is_instance_valid(last.a) else _at(last.cursor)
		pose = Transform3D(Basis.looking_at(tip.direction_to(aim), pose.basis.y),tip)
		if not in_range(socket,pose):
			release()
			ui.show_feedback("Whip limit · Handpiece returned to LF-01")
		elif not ui.gameplay_input_allowed() or actor.view_camera.orbiting:
			clear()
		else:
			var exclude: Array[RID] = [actor.get_rid()]
			if not terminated:
				var block := system.cast(eye, tip, exclude, true, MASK)
				if not block.is_empty():
					_stop("Nozzle obstructed")
				elif not last.is_empty():
					_trace(goal,tip,exclude,delta)
				elif hit.is_empty() or distance > REACH + WeldSeam.AIM:
					message = "Move closer or crouch over the seam"
				else:
					_acquire(goal,tip,exclude)
			ui.prompt.text = message
			ui.tool_readout.text = "LF-01   ·   %.2f / 6.10 m" % socket.distance_to(pose * FusionEffects.TAIL)
			ui.help.text = "Hold LMB to trace   ·   RMB Precision   ·   E Return handpiece"
	elif cart.handling:
		ui.prompt.text = "LF-01   ·   Rolling"
		ui.help.text = "Walk and steer   ·   G Release handle   ·   P Park"
	elif hit.get("collider") == cart and pose.origin.distance_to(hit.position) <= 2.0 and not actor.placement.is_active() and not ui.menu_open:
		ui.prompt.text = "LF-01  ·  %.0f kg  ·  %s" % [cart.mass, "Parked" if cart.parked else "Rolling"]
		ui.help.text = "G Grip handle   ·   P Toggle brake   ·   E Take handpiece"
	fx.update_tool(delta,socket,pose,target,normal,cart.held,firing,cart.socket_basis(),cart.dock_position())

func _stop(reason: String) -> void:
	message = reason
	firing = false
	target = Vector3.INF
	if not last.is_empty():
		terminated = true
		last.clear()

func _at(offset: float) -> Vector3:
	return last.a.to_global(last.origin + last.axis * offset)

func _access(seam: Dictionary, sample: Vector3, tip: Vector3, exclude: Array[RID]) -> String:
	var eye := actor.camera.global_position
	if eye.distance_to(sample) > REACH or tip.distance_to(sample) > STANDOFF:
		return "Move closer to the joint"
	if not WeldSeam.valid_span(seam,sample):
		return "Seam no longer fitted"
	for origin: Vector3 in [eye,tip]:
		var hit := system.cast(origin,sample,exclude,true,MASK)
		if not hit.is_empty() and (FasteningSystem.logical_body(hit.collider,hit.shape) not in [seam.a,seam.b] or hit.position.distance_to(sample) > WeldSeam.GAP):
			return "Expose the complete weld path"
	return ""

func _acquire(goal: Vector3, tip: Vector3, exclude: Array[RID]) -> void:
	var seam := WeldSeam.find(system.get_parent(),tip,goal,exclude)
	if not seam.ok:
		var guide := system.cast(tip,goal,exclude,true,MASK)
		target = guide.get("position",goal)
		message = seam.error
		return
	message = _access(seam,seam.point,tip,exclude)
	if not message.is_empty():
		return
	target = seam.point
	normal = seam.normal
	message = "Joint ready"
	if not trigger:
		return
	var a: PhysicsBody3D = seam.a
	var length: float = seam.start.distance_to(seam.end)
	var size := minf(length,TACK)
	var cursor: float = seam.start.distance_to(seam.point)
	var low := clampf(cursor-size*.5,0,length-size)
	var inverse := a.global_basis.inverse()
	last = {"a":a, "b":seam.b, "seam":seam, "origin":a.to_local(seam.start),
		"axis":(inverse * seam.tangent).normalized(), "normal":inverse * normal,
		"length":length, "cursor":cursor, "low":low, "high":low+size,
		"initial":cursor, "intent":cursor, "requested":cursor}
	_write(low,low+size,tip,exclude)
	if not last.is_empty():
		last.group = system.between(a,seam.b)

func _write(low: float, high: float, tip: Vector3, exclude: Array[RID]) -> void:
	for offset: float in [low,(low+high)*.5,high]:
		var issue := _access(last.seam,_at(offset),tip,exclude)
		if not issue.is_empty():
			_stop(issue+" · Release trigger")
			return
	var result := system.weld(last.a,last.b,_at(low),_at(high),normal)
	match result:
		"":
			firing = true
			message = "Fusing"
		"Already fused":
			firing = false
			message = "Existing bead"
		_:
			_stop(result+" · Release trigger")

## Requested and deposited distances share the original edge's local frame.
## Ignore transverse error, including a miss into the background beside a lip.
func _trace(goal: Vector3, tip: Vector3, exclude: Array[RID], delta: float) -> void:
	if not system.usable_body(last.a) or not system.usable_body(last.b) or system.between(last.a,last.b) != last.group:
		_stop("Joint separated · Release trigger")
		return
	var origin := _at(0)
	var axis: Vector3 = (last.a.global_basis * last.axis).normalized()
	normal = (last.a.global_basis * last.normal).normalized()
	var eye := actor.camera.global_position
	var request := goal
	var along := axis.dot(request-origin)
	if request.distance_to(origin+axis*along) > RETAIN:
		# Intersect the view ray with a plane through the line, facing the eye.
		var facing := (eye-origin).slide(axis).normalized()
		var ray := eye.direction_to(goal)
		if ray.dot(facing) < -.01:
			request = eye + ray * ((origin-eye).dot(facing) / ray.dot(facing))
			along = axis.dot(request-origin)
	var desired := clampf(along,0,last.length)
	# Ray/shape conversions at Hall coordinates can miss an end by microns.
	if desired < .00002:
		desired = 0
	elif last.length - desired < .00002:
		desired = last.length
	if request.distance_to(origin+axis*desired) > RETAIN:
		_stop("Left seam · Release trigger")
		return
	var current: float = last.cursor
	# A single long flick has a finite budget. Holding the cursor still
	# cannot refill that budget as the fusion point catches up.
	var changed := absf(desired-last.intent) > .00001
	if changed:
		last.intent = desired
		last.requested = clampf(desired,current-LEAD,current+LEAD)
	var next := move_toward(current,last.requested,TRAVEL * delta)
	target = _at(next)
	var issue := _access(last.seam,target,tip,exclude)
	if not issue.is_empty():
		_stop(issue+" · Release trigger")
		return
	var moved := absf(next-current) > .000001
	last.cursor = next
	var done: bool = moved and (next <= .00002 or next >= last.length - .00002)
	if next >= last.low and next <= last.high:
		message = "Existing bead" if moved else "Tack complete · Move along seam"
		last.hot = false
	else:
		_extend(next,done or (not changed and absf(next-last.requested)<.000001),tip,exclude)
	if done and not last.is_empty():
		_stop("SEAM COMPLETE — Release trigger")

## Use a 2.5 mm pitch from the original pick, independent of frame count.
## Stop on the actual endpoint or requested position, never round forward.
func _extend(next: float, flush: bool, tip: Vector3, exclude: Array[RID]) -> void:
	var forward: bool = next > last.high
	var key := "high" if forward else "low"
	var direction := 1.0 if forward else -1.0
	var distance := absf(next-last.initial)
	var quantized := floorf((distance+.000001)/BATCH)*BATCH
	var limit: float = next if flush else last.initial + direction * minf(quantized,distance)
	var remaining: float = last.length - limit if forward else limit
	if direction*(limit-last[key]) < .00052 or (not flush and remaining < .00052):
		firing = not flush and last.get("hot",false)
		message = "Fusing" if firing else ("Travel complete · Move along seam" if flush else "Tracing")
		return
	while absf(limit-last[key]) >= .00052:
		# Recheck a slight overlap so the graph's minimum span doesn't
		# strand a fraction of a millimetre on leaving an existing bead.
		var start: float = last[key] - direction * .0006
		var end := move_toward(start,limit,WeldSegment.MAX_LENGTH)
		_write(start,end,tip,exclude)
		if last.is_empty():
			return
		last[key] = end
	last.hot = firing
