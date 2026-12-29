class_name StrapMode
extends RefCounted
## Player rigging inputs. The crane owns the physical attachment and its validation.

const TOGGLE := &"strap_mode_toggle"

var active := false
var overlay: StrapMassOverlay
var hovered: LiftMassProperties.Result
var second_body: RigidBody3D
var second_point := Vector3.ZERO
var extra_slack := 0.0
var selected_body: RigidBody3D
var selected_point := Vector3.ZERO
var _actor: OtisController
var _hall: Node3D
var _crane: BridgeCrane
var _mass := LiftMassProperties.new()
var _hit := {}


func configure(actor: OtisController, hall: Node3D) -> void:
	_actor = actor
	_hall = hall
	overlay = StrapMassOverlay.new()
	overlay.name = "StrapMassOverlay"
	hall.add_child(overlay)


func can_enter() -> bool:
	if not is_instance_valid(_hall) or not is_instance_valid(_actor):
		return false
	if is_instance_valid(_hall.get_parent()) and _hall.get_parent().has_meta("builder_world"): return false
	var at := _hall.to_local(_actor.global_position)
	return absf(at.x) < float(_hall.get("width")) * 0.5 and at.z >= 0.0 and at.z < float(_hall.get("depth"))


func enter() -> bool:
	if not can_enter():
		return false
	_crane = _hall.get_node_or_null("OverheadCrane") as BridgeCrane
	active = is_instance_valid(_crane)
	return active


func leave() -> void:
	active = false
	hovered = null
	_hit.clear()
	if is_instance_valid(overlay):
		overlay.clear_center()
		overlay.clear_strap()


func update(gameplay_ready: bool) -> void:
	if not active:
		return
	if not gameplay_ready or not can_enter() or not is_instance_valid(_crane):
		leave()
		return
	_refresh_hit()
	if hovered == null or not is_instance_valid(hovered.root):
		overlay.clear_center()
	else:
		var center := hovered.world_center()
		if center.is_finite():
			overlay.show_center(center, hovered.confidence)
		else:
			overlay.clear_center()
	if not is_instance_valid(selected_body):
		_clear_selection()
	else:
		overlay.show_strap(selected_body.to_global(selected_point))
		overlay.second_marker.visible = is_instance_valid(second_body)
		if is_instance_valid(second_body):
			overlay.second_marker.global_position = second_body.to_global(second_point)


func route(event: InputEvent, feedback: Callable) -> bool:
	if not active:
		return false
	if event.is_action_pressed(&"ui_cancel") and not event.is_echo():
		leave()
		return true
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and is_instance_valid(second_body):
		if event.pressed:
			extra_slack = clampf(extra_slack + (0.05 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -0.05), 0.0, 1.0)
			feedback.call("Second sling extra length %.2f m" % extra_slack)
		return true
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if event.pressed:
			_refresh_hit()
			var message := _select_surface() if event.button_index == MOUSE_BUTTON_LEFT else _cancel_or_release()
			feedback.call(message)
		return true
	if event.is_action(&"interact"):
		if event.is_action_pressed(&"interact") and not event.is_echo():
			_refresh_hit()
			feedback.call(_connect())
		return true
	return false


func status_text() -> String:
	var text := "OC-01 / STRAP MODE"
	if is_instance_valid(_crane.rigged_body()):
		text += "\n%s CONNECTED  •  Aim at load or hook, RMB to release" % ("2 LEGS" if _crane.rigging.second_length_m > 0 else "LOAD")
		if _crane.rigging.second_length_m > 0:
			text += "\n" + _crane.bridle_readout()
		var obstruction := _crane.load_obstruction.message()
		if not obstruction.is_empty():
			text += "\n" + obstruction
	elif _aiming_at_hook():
		text += "\n[E] Connect selected strap" if is_instance_valid(selected_body) else "\nSelect a load surface with LMB"
	elif is_instance_valid(second_body):
		text += "\nHook + E Connect bridle"
	elif is_instance_valid(selected_body):
		text += "\nLMB Add second point  •  Hook + E Connect  •  RMB Undo"
	else:
		text += "\nLMB Select load surface"
	if is_instance_valid(selected_body):
		var root_name := _mass.resolve(selected_body).display_name
		if is_instance_valid(second_body):
			var throat := _crane.hook_attachment().origin
			var first := _preview_length(throat, selected_body.to_global(selected_point))
			var second := _preview_length(throat, second_body.to_global(second_point)) + extra_slack
			text += "\n2 points on %s  •  A %.2f m  B %.2f m  •  Wheel adjusts B  •  RMB Remove" % [root_name, first, second]
		else:
			text += "\n1 point on %s" % root_name
	var anchor_issue := _crane.structural_lift_issue(_hit.get("collider") as PhysicsBody3D)
	if not anchor_issue.is_empty():
		return text + "\n" + anchor_issue
	if hovered != null and is_instance_valid(hovered.root):
		var confidence: String = LiftMassProperties.Confidence.keys()[hovered.confidence]
		var measure := "%.1f kg" % hovered.mass_kg if hovered.mass_kg > 0.0 else "MASS UNKNOWN"
		var total := _crane.suspended_mass(hovered)
		if is_finite(total) and total > hovered.mass_kg:
			measure += " rigid section  •  %.1f kg suspended" % total
		var membership := " · %d components" % hovered.members.size() if hovered.members.size() > 1 else ""
		text += "\n%s  •  %s%s  •  %s" % [hovered.display_name, measure, membership, confidence]
		var member := _hit.get("collider") as RigidBody3D
		if BridgeCrane.eye_marker(member):
			text += "\nLifting eye  •  %.0f kg" % (BridgeCrane.leg_capacity(member) / 9.80665)
		if not hovered.is_liftable():
			text += "\nFixed or unavailable for lifting"
	return text


func _preview_length(throat: Vector3, point: Vector3) -> float:
	return maxf(_crane.rigging.minimum_length_m, throat.distance_to(point) + _crane.rigging.initial_slack_m)

func _refresh_hit() -> void:
	_hit = _actor.target_hit()
	var body := _hit.get("collider") as PhysicsBody3D
	hovered = _mass.resolve(body) if is_instance_valid(body) and not _aiming_at_hook() else null


func _aiming_at_hook() -> bool:
	var hook := _crane.hook_collision_body()
	return is_instance_valid(hook) and _hit.get("collider") == hook


func _select_surface() -> String:
	if is_instance_valid(_crane.rigged_body()):
		return "Release the current load before selecting a strap point."
	var anchor_issue := _crane.structural_lift_issue(_hit.get("collider") as PhysicsBody3D)
	if not anchor_issue.is_empty():
		return anchor_issue
	if hovered == null or not hovered.is_liftable():
		return "Aim at a movable load surface."
	var member := _hit.get("collider") as RigidBody3D
	var point: Vector3 = _hit.get("position", Vector3.INF)
	if not is_instance_valid(member) or not point.is_finite():
		return "The load surface is unavailable."
	var issue := _crane.rig_candidate(member, point)
	if not issue.is_empty():
		return issue
	var eye := BridgeCrane.eye_marker(member)
	if eye:
		point = eye.global_position
	if is_instance_valid(selected_body):
		if is_instance_valid(second_body):
			return "Two points selected. Remove a point with RMB."
		if _mass.resolve(selected_body).root != hovered.root:
			return "Select a second point on the same connected assembly."
		if selected_body.to_global(selected_point).distance_to(point) < CraneRigging.MIN_SPREAD:
			return "Choose a different lifting point at least 100 mm away."
		second_body = member
		second_point = member.to_local(point)
		return "Second %s selected. Aim at the hook and press E." % ("lifting eye" if eye else "point")
	selected_body = member
	selected_point = member.to_local(point)
	return "%s selected. Add a second point or aim at the hook and press E." % ("Lifting eye" if eye else "Strap point")


func _connect() -> String:
	if is_instance_valid(_crane.rigged_body()):
		return "OC-01 already has a load attached."
	if not is_instance_valid(selected_body):
		return "Select a load surface with LMB first."
	if not _aiming_at_hook():
		return "Aim at the hook within reach to connect."
	var other := second_body if is_instance_valid(second_body) else null
	var issue := _crane.attach_load(selected_body, selected_body.to_global(selected_point), other,
		other.to_global(second_point) if other else Vector3.ZERO, extra_slack)
	if not issue.is_empty():
		return issue
	_clear_selection()
	return "Load connected to OC-01."


func _cancel_or_release() -> String:
	var load_body := _crane.rigged_body()
	if is_instance_valid(load_body):
		if not _aiming_at_hook() and (hovered == null or hovered.root != load_body):
			return "Aim at the attached load or hook within reach."
		var issue := _crane.detach_load()
		return "Rigging released." if issue.is_empty() else issue
	if is_instance_valid(second_body):
		# Undo the aimed selection when possible, otherwise remove the latest.
		if _hit.get("collider") == selected_body and (_hit.get("collider") != second_body or
				selected_body.to_global(selected_point).distance_squared_to(_hit.position) < second_body.to_global(second_point).distance_squared_to(_hit.position)):
			selected_body = second_body
			selected_point = second_point
		second_body = null
		extra_slack = 0.0
		overlay.second_marker.hide()
		return "One strap point remains."
	if is_instance_valid(selected_body):
		_clear_selection()
		return "Strap point cleared."
	return "No strap point selected."


func _clear_selection() -> void:
	selected_body = null
	second_body = null
	extra_slack = 0.0
	overlay.clear_strap()
