extends RefCounted
## The spanner has a box collider. Find a bolt just beyond either cheek
## of its open end. This never projects a service ray from the camera.
var _turning: ServiceFastener
var _pressed := false
var _begin := false

func reset() -> void:
	_turning = null
	_pressed = false
	_begin = false

func route(event: InputEvent) -> bool:
	if not event.is_action("tool_primary"): return false
	_pressed = event.is_action_pressed("tool_primary")
	if _pressed: _begin = true
	return true

func operating() -> bool:
	return _pressed

func correct(relative: Vector2) -> bool:
	if not _pressed or not _turning: return false
	_turning.balance = clampf(_turning.balance+relative.x*.005,-1.,1.)
	return true

func readout() -> String:
	if _turning == null: return "Wrench · Seat jaws at bolt · Hold LMB"
	return "Turn %.0f%% · Balance %+.2f inside ±%.2f · Stress %.0f%% · Mouse ↔" % [
		_turning.effort*100.,_turning.balance,_turning.safe_width(),_turning.stress*100.]

func _seat(graph: FasteningSystem,tool: InteractableObject) -> Dictionary:
	var center := tool.to_global(Vector3(0,0,-.116))
	var shape: CollisionShape3D = tool.get_node("CollisionShape3D")
	var gap := (shape.shape as BoxShape3D).size.y*.5+.016
	for sign_y: float in [-1,1]:
		var axis := tool.global_basis.y*sign_y
		var hit := graph.cast(center,center+axis*gap,[tool.get_rid()],true,3)
		var body := hit.get("collider") as MechanicalComponent
		if not body or not body.installed_mount or not body.service_panel: continue
		var panel := body.service_panel
		if panel.global_basis.z.dot(axis)>-.94: continue
		var index := panel.hardware_at(hit.position)
		if index<0: continue
		var offset := panel.to_local(hit.position)-Vector3(ServicePanel.CENTERS[index])
		if Vector2(offset.x,offset.y).length()>.037: continue
		return {"panel":panel,"index":index,"point":hit.position}
	return {}

func tick(pilot,tool: InteractableObject,delta: float) -> void:
	if not _begin and (not _turning or not _pressed):
		_turning = null
		return
	var grip = pilot.grips[pilot.arm]
	var palm: Marker3D = pilot.arm.get_meta(&"oem_rig").datum
	if grip._anchor.z<.005 or tool.to_global(grip._anchor).distance_to(palm.to_global(grip._offset))>.03:
		reset()
		pilot.notify("Grip the wrench handle")
		return
	var contact := _seat(pilot.optics.world.fastening,tool)
	if contact.is_empty():
		reset()
		pilot.notify("Seat the open end on a bolt")
		return
	var panel: ServicePanel = contact.panel
	var index: int = contact.index
	var bolt := panel.bolts[index]
	if _begin:
		_begin = false
		if (index==0 and panel.bend>0) or bolt.condition!=ServiceFastener.Condition.SEIZED:
			pilot.notify(panel.take_bolt(index))
			reset()
			return
		_turning = bolt
		FacilitySound.play(tool,&"wrench_engage",1.,contact.point)
	if bolt!=_turning or bolt.condition!=ServiceFastener.Condition.SEIZED or (index==0 and panel.bend>0):
		reset()
		return
	var duty := clampf(grip.power_w/pilot.arm.power_w,0.,1.)
	var result := panel.wrench_step(bolt,tool,contact.point,delta*duty,Input.get_axis("ui_left","ui_right"))
	if not result.is_empty():
		if bolt.condition==ServiceFastener.Condition.BROKEN:
			pilot.optics.world.activity.emit("break",contact.point)
		pilot.notify(result)
		reset()
