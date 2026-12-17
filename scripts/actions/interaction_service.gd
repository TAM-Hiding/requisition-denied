class_name InteractionService
extends RefCounted
## Engine-side permission gate, independent of UI and any future AI actor.
func permitted(actor: Node3D, camera: Camera3D, target: InteractableObject, reach: float) -> bool:
	if not is_instance_valid(actor) or not is_instance_valid(camera) or not is_instance_valid(target):
		return false
	if target.definition == null or not actor.is_inside_tree() or not target.is_inside_tree():
		return false
	if actor is OtisController and camera == actor.camera:
		return actor.target_hit(true, reach).get("collider") == target
	var query := PhysicsRayQueryParameters3D.create(camera.global_position,
		camera.global_position - camera.global_basis.z * reach, 5 | AuroraProbe.SENSOR_LAYER)
	if actor is CollisionObject3D:
		query.exclude = [actor.get_rid()]
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit.collider is PhysicsBody3D \
		and FasteningSystem.logical_body(hit.collider, hit.shape) == target

func request(action: StringName, actor: Node3D, camera: Camera3D,
		target: InteractableObject, reach: float, knowledge: PlayerKnowledge) -> Dictionary:
	if not permitted(actor, camera, target, reach):
		return {"ok": false, "message": "Object is no longer within reach or sight."}
	if action != &"move" and not target.query_actions().has(action):
		return {"ok": false, "message": "Action unavailable."}
	if action == &"repair" and target is MaintenanceAccessPoint:
		if knowledge == null or not knowledge.has_inspected(target.definition.object_id):
			return {"ok": false, "message": "Inspect the component before repair."}
		var issue: String = target.component.repair()
		return {"ok": issue.is_empty(), "message": issue if not issue.is_empty() else "%s repaired." % target.definition.display_name}
	if action == &"remove" and target is MechanicalComponent:
		if actor is OtisController and actor.placement.is_active():
			return {"ok": false, "message": "Place or cancel the current object first."}
		var issue: String = target.installed_mount.remove()
		return {"ok": issue.is_empty(), "message": issue}
	if action in [&"pick_up", &"move", &"store"]:
		if not actor is OtisController:
			return {"ok": false, "message": "Actor has no equipment controller."}
		if actor.placement.is_active():
			return {"ok": false, "message": "Place or cancel the current object first."}
		if action == &"store":
			return actor.equipment.store_world(target)
		if action == &"pick_up":
			return actor.equipment.pick_up(target)
		var accepted: bool = (actor as OtisController).placement.begin_world(target)
		return {"ok": accepted, "message": actor.placement.last_grab_feedback}
	if action != &"inspect":
		return {"ok": false, "message": "Action unavailable."}
	return inspect_visible(target,knowledge)

## Both callers have already reconciled the view with the physical eye.
static func inspect_visible(target: InteractableObject,knowledge: PlayerKnowledge) -> Dictionary:
	if knowledge == null:
		return {"ok": false, "message": "No actor knowledge state."}
	var information := target.inspection_information()
	knowledge.record_inspection(target.definition.object_id, information)
	return {"ok": true, "information": information}

func request_actor_action(action: StringName, actor: OtisController) -> Dictionary:
	if not is_instance_valid(actor) or actor.equipment == null or not actor.controls_enabled:
		return {"ok": false, "message": "Equipment unavailable."}
	if actor.placement.is_active():
		var first := actor.equipment.first_equippable()
		if not (action == &"equip_first" and actor.placement.is_grabbing()
				and not actor.placement.is_seating() and first is FasteningTool):
			return {"ok": false, "message": "Place or cancel the current object first."}
	match action:
		&"stow": return actor.equipment.stow()
		&"equip_first": return actor.equipment.equip_first()
		&"drop": return actor.equipment.drop()
	return {"ok": false, "message": "Action unavailable."}

static func is_control(part: PhysicsBody3D) -> bool:
	return part is LockerDoor or part is PlantSwitch

## Physical access is checked by the hand ray or jaw before dispatch.
static func operate_control(part: PhysicsBody3D,opened: Callable) -> String:
	if part is PlantSwitch: return part.toggle_machine()
	if part is LockerDoor:
		if not part.opened.is_connected(opened): part.opened.connect(opened)
		part.toggle()
		return ""
	return "No service action"
