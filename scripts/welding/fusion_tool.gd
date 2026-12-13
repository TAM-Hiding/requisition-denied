class_name FusionTool
extends RefCounted

const WHIP := FusionEffects.WHIP_M
const REACH := 1.45
const STANDOFF := 0.62
const TACK := 0.006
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
		elif cart.held and event.is_action("tool_primary"):
			trigger = event.is_pressed() and ui.gameplay_input_allowed()
			if not trigger:
				clear()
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
	elif not cart.parked:
		ui.show_feedback("P · Park LF-01 before taking the handpiece")
	else:
		clear()
		cart.held = true
	return true

static func in_range(socket: Vector3, nozzle: Transform3D) -> bool:
	return socket.distance_to(nozzle * FusionEffects.TAIL) <= WHIP

func tick(ui: CanvasLayer, hit: Dictionary, delta: float) -> void:
	var pose := actor.camera.global_transform
	var target := Vector3.INF
	var normal := Vector3.UP
	firing = false
	var socket := cart.socket_position()
	if cart.held:
		var eye := pose.origin
		var goal: Vector3 = hit.get("position", eye - pose.basis.z * REACH)
		var reach := eye.distance_to(goal)
		var tip := eye + pose.basis * Vector3(.135,-.13,-clampf(reach - .17, .24, .81))
		pose = Transform3D(Basis.looking_at(tip.direction_to(goal), pose.basis.y),tip)
		if not in_range(socket,pose):
			release()
			ui.show_feedback("Whip limit · Handpiece returned to LF-01")
		elif not ui.gameplay_input_allowed() or actor.view_camera.orbiting:
			clear()
		else:
			var exclude: Array[RID] = [actor.get_rid()]
			var blocked := system.cast(eye, tip, exclude, true, 1 | PrecisionPlacement.WORKPIECE_LAYER)
			var seam := {}
			if not blocked.is_empty():
				message = "Nozzle obstructed"
			elif hit.is_empty() or reach > REACH or tip.distance_to(goal) > STANDOFF:
				message = "Move closer or crouch over the seam"
			else:
				var guide := system.cast(tip,goal,exclude,true,1 | PrecisionPlacement.WORKPIECE_LAYER)
				target = guide.get("position",goal)
				seam = WeldSeam.find(system.get_parent(),tip,goal,exclude)
				if seam.ok:
					target = seam.point
					normal = seam.normal
					message = "Joint ready"
				else:
					message = seam.error
			if trigger and seam.get("ok",false):
				message = deposit(seam, tip, exclude)
				firing = message.is_empty()
				if firing:
					message = "Fusing"
			else:
				last.clear()
			ui.prompt.text = message
			ui.tool_readout.text = "LF-01   ·   %.2f / 6.10 m" % socket.distance_to(pose * FusionEffects.TAIL)
			ui.help.text = "Hold LMB and trace the seam   ·   E Return handpiece"
	elif cart.handling:
		ui.prompt.text = "LF-01   ·   Rolling"
		ui.help.text = "Walk and steer   ·   G Release handle   ·   P Park"
	elif hit.get("collider") == cart and pose.origin.distance_to(hit.position) <= 2.0 and not actor.placement.is_active() and not ui.menu_open:
		ui.prompt.text = "LF-01  ·  120 kg  ·  %s" % ("Parked" if cart.parked else "Rolling")
		ui.help.text = "G Grip handle   ·   P Toggle brake   ·   E Take handpiece"
	fx.update_tool(delta,socket,pose,target,normal,cart.held,firing,cart.socket_basis(),cart.dock_position())

## Track in material coordinates. Moving the assembly under a stationary
## camera counts only the new length actually traversed on the member.
func deposit(seam: Dictionary, tip: Vector3, exclude: Array[RID]) -> String:
	var a: PhysicsBody3D = seam.a
	var b: PhysicsBody3D = seam.b
	var p: Vector3 = seam.point
	var axis: Vector3 = seam.tangent
	var from := p - axis * (TACK * .5)
	var to := p + axis * (TACK * .5)
	if last.get("a") in [a,b] and last.get("b") in [a,b]:
		var prev: Vector3 = last.a.to_global(last.local)
		var travel := p - prev
		if travel.length() < .001:
			return "Tack complete · Move along seam"
		if travel.length() <= WeldSegment.MAX_LENGTH and travel.cross(axis).length() < .0004:
			from = prev
			to = p
	# Aim assist cannot carry a stroke behind a lip or beyond arm reach.
	for sample: Vector3 in [from, (from+to)*.5, to]:
		if tip.distance_to(sample) > STANDOFF or actor.camera.global_position.distance_to(sample) > REACH:
			last.clear()
			return "Move closer to the joint"
		var hit := system.cast(tip,sample,exclude,true,1 | PrecisionPlacement.WORKPIECE_LAYER)
		if not hit.is_empty() and (FasteningSystem.logical_body(hit.collider,hit.shape) not in [a,b] or hit.position.distance_to(sample) > WeldSeam.GAP):
			last.clear()
			return "Expose the complete weld path"
	last = {"a":a,"b":b,"local":a.to_local(p)}
	return system.weld(a,b,from,to,seam.normal)
