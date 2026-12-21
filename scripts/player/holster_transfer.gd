extends RefCounted
## The clock runs in physics seconds. Ownership changes once, at the dock.
## The rig samples the current mount again after applying the torso twist.
const CONTACT := .30
const CLEAR := .47
const PASS := .70
const FINISH := .94
var item: InteractableObject
var mount: WorkshopWearable
var cell: Vector2i
var drawing := false
var crossed := false
var moved := false
var clock := 0.
var next_key := 0
var source_key := 0
var _left_socket: Marker3D
var _grip: EquipmentGrip
var _clearance := SphereShape3D.new()

func active() -> bool:
	return is_instance_valid(item)

func cancel() -> void:
	item = null
	mount = null
	next_key = 0
	clock = 0.
	moved = false

func request(eq: EquipmentController, key: int) -> String:
	var shop := eq.workshop
	var issue := shop.key_issue(key)
	if not issue.is_empty(): return issue
	var actor := eq.actor
	if actor.physical_grip.active or actor.locomotion.climbing or actor.vehicle_seated:
		return "Release support before changing tools."
	if active():
		# Retrace to the last committed endpoint, then service the latest request.
		next_key = 0 if not moved and drawing and key==source_key else key
		if not moved:
			drawing = not drawing
			moved = true
		return ""
	var held := eq.held_item()
	var slot := shop.find_attachment(shop.bindings.get(key,&"")) if key!=1 else null
	var requested := slot.quick_draw_item() if slot else null
	if key==1 and held==null: return ""
	if held==null and requested==null: return shop.choose(key)
	if slot and not requested and shop.hand_origin!=slot.storage and not slot.storage.items().is_empty():
		return "The assigned attachment contains no accessible equipment."
	# The existing precision grab reserves both arms. Keep its atomic tool
	# shortcut and the inventory transaction for loose satchel contents.
	if actor.placement.is_active(): return shop.choose(key)
	var change := held!=null and requested!=null and shop.hand_origin!=slot.storage
	if held:
		if key==1 or change:
			# Retain the original satchel fallback if another object now
			# occupies the return pocket. Explicit destination keys never spill.
			if not shop.accessible_origin(shop.hand_origin) or shop.hand_origin==eq.container or not shop.hand_origin.admission(held).is_empty():
				if not change: return shop.choose(key)
				issue = shop.stow_hand()
				if not issue.is_empty(): return issue
				return request(eq,key)
			slot = shop.hand_origin.get_parent() as WorkshopWearable
		issue = shop.storage_issue(held,slot.storage)
		if not issue.is_empty(): return issue
	drawing = held==null
	source_key = key
	moved = false
	next_key = key if change else 0
	item = requested if drawing else held
	mount = slot
	cell = Vector2i.ZERO if slot.integrated else shop.belt.mounts[slot]
	crossed = not slot.integrated and cell.x*2+slot.footprint<shop.belt.mounting_cells
	clock = 0. if drawing else FINISH
	_grip = item.definition.grip
	if not _grip:
		_grip = EquipmentGrip.new()
		_grip.pose = EquipmentGrip.Pose.CARRY
	actor.set_tool_aiming(false)
	eq.presentation.cancel_strike()
	if item is FasteningTool: item.update_removal(0.,false)
	return ""

func valid(eq: EquipmentController) -> bool:
	if not active() or not is_instance_valid(mount) or item.is_queued_for_deletion() or mount.is_queued_for_deletion(): return false
	var actor := eq.actor
	if not actor.controls_enabled or actor.vehicle_seated or actor.probe_piloting or actor.locomotion.climbing or actor.physical_grip.active: return false
	var shop := eq.workshop
	if not shop.ready_to_transfer() or not shop.accessible_origin(mount.storage): return false
	if not mount.integrated and shop.belt.mounts[mount]!=cell: return false
	if drawing and not moved and shop.bindings.get(source_key,&"")!=mount.definition.object_id: return false
	if drawing==moved: return eq.held_item()==item and item.equipment_owner==eq
	return not eq.held_item() and item.storage_owner==mount.storage and (moved or mount.quick_draw_item()==item)

func dock_target(rig: WayfarerRig) -> Transform3D:
	var model := rig.worn_anchor(mount).global_transform * WorkshopEquipmentVisual.dock(mount,item,cell.y!=0)
	return model * Transform3D(WorkshopEquipmentVisual.grip_basis(item).inverse(),WorkshopEquipmentVisual.grip_center(item))

func transfer_clear(eq: EquipmentController) -> bool:
	var rig := eq.rig()
	var start := dock_target(rig)
	var end := start.origin + rig.worn_anchor(mount).global_basis * WorkshopEquipmentVisual.retention(mount,item)
	var path := PhysicsShapeQueryParameters3D.new()
	_clearance.radius = .038
	path.shape = _clearance
	path.transform = start
	path.motion = end-start.origin
	path.collision_mask = eq.actor.collision_mask
	path.exclude = [eq.actor.get_rid(),item.get_rid()]
	var space := eq.actor.get_world_3d().direct_space_state
	if not space.intersect_shape(path,1).is_empty() or space.cast_motion(path)[0]<1.: return false
	var limb := rig.limbs[0 if crossed else 1]
	var alignment: Marker3D = limb.hand.get_node("ToolAlignment")
	var wrist := start*alignment.transform.affine_inverse()
	var shoulder: Node3D = limb.shoulder
	var span: float = shoulder.global_position.distance_to(limb.forearm.global_position)+limb.forearm.global_position.distance_to(limb.hand.global_position)
	return shoulder.global_position.distance_to(wrist.origin)<=span+.002

func tick(eq: EquipmentController, delta: float) -> void:
	if not active():
		if is_instance_valid(mount): cancel()
		return
	if not valid(eq):
		cancel()
		return
	clock = clampf(clock+(delta if drawing else -delta),0.,FINISH)
	if not moved and ((drawing and clock>=CONTACT) or (not drawing and clock<=CONTACT)):
		if not transfer_clear(eq):
			drawing = not drawing
			moved = true
			next_key = 0
			eq.feedback.emit("Holster blocked or out of reach.")
			return
		var issue := eq.workshop.retrieve_to_hand(mount,item) if drawing else eq.workshop.transfer(item,mount.storage)
		if not issue.is_empty():
			cancel()
			eq.feedback.emit(issue)
			return
		moved = true
	if clock<=0. or clock>=FINISH:
		var key := next_key
		cancel()
		if key:
			var issue := request(eq,key)
			if not issue.is_empty(): eq.feedback.emit(issue)

func left_carry() -> bool:
	return active() and crossed and clock<PASS

func socket(rig: WayfarerRig) -> Node3D:
	if left_carry():
		if not is_instance_valid(_left_socket):
			_left_socket = Marker3D.new()
			_left_socket.name = "TransferDatum"
			rig.limbs[0].hand.get_node("ToolAlignment").add_child(_left_socket)
		# Slide the left grasp towards the shank to make room for the right.
		_left_socket.position.z = .087*smoothstep(CLEAR,PASS,clock)
		return _left_socket
	return rig.right_grip()

func pose(rig: WayfarerRig) -> Dictionary:
	if not valid(rig.actor.equipment): return {}
	var dock := dock_target(rig)
	var lift := rig.worn_anchor(mount).global_basis * WorkshopEquipmentVisual.retention(mount,item)
	var reach := smoothstep(0.,CONTACT-.055,clock)
	var clear := smoothstep(CONTACT,CLEAR,clock)
	var pass_weight := smoothstep(CLEAR,PASS,clock)
	var release := 1.-smoothstep(PASS,FINISH,clock)
	var frame := dock.translated(lift*clear)
	var front := rig.core.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,.32,-.355))
	var weight := reach*release
	var request := {"weight":weight,"index":0 if crossed else 1,
		"twist":(.14 if crossed else -.14)*(1.-pass_weight),
		"grip":_grip if clock>=CONTACT-.04 else null}
	if crossed:
		frame = frame.interpolate_with(front,pass_weight)
		# Round the left front corner of the torso before meeting the
		# receiving hand. The temporary tool datum slides up the shank.
		frame.origin += rig.core.global_basis * Vector3(-.065,0,-.055) * sin(PI*pass_weight)
		frame.origin -= frame.basis.z*.087*pass_weight
		request.second = {"weight":pass_weight*release,"index":1,"target":front,
			"grip":_grip if clock>=PASS-.02 else null}
	else:
		frame = frame.interpolate_with(front.translated(rig.core.global_basis.x*.22),pass_weight)
	request.target = frame
	return request
