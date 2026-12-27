extends RefCounted
const Ability := preload("res://scripts/robotics/arm_capability.gd")

## Inventory is a projection of this frame's live graph. Only the owners
## contain items. The session keeps an optional ordering of hotkeys and a
## cancellable reach request, never a duplicate manifest.
var visible := false
var mounted_slots: Array[InteractableObject] = []
var _pilot: WeakRef
var _order: Array[int] = []
var _swap := 0
var _origins := {}
var _arm: VehicleModule
var _mount: InteractableObject
var _item: InteractableObject
var _drawing := false
var _remaining := 0.
const Dock := preload("res://scripts/inventory/machine_module.gd")
const Gun := preload("res://scripts/robotics/equipped_gun.gd")
var _socket := false
var _phase := 0
var _seat := Transform3D.IDENTITY
# Stage the palm at the handle center. The loaded seat locates the heel
# 34 mm lower. Retain the calibration for forearm roll and muzzle sight.
const HANDLE_RISE := FasteningTool.HANDLE_CENTER.y - Gun.HEEL.y
const EXTRACTION := .065

func _init(host: RefCounted) -> void:
	_pilot = weakref(host)

func clear() -> void:
	visible = false
	_order.clear()
	_origins.clear()
	mounted_slots.clear()
	_swap = 0
	_cancel()

func _cancel(message := "") -> void:
	_socket = false
	_arm = null
	_mount = null
	_item = null
	_remaining = 0.
	if not message.is_empty(): _pilot.get_ref().notify(message)

func working(arm: VehicleModule) -> bool:
	return _remaining>0 and arm==_arm

func _kind(body: InteractableObject) -> String:
	return body.get_meta(&"machine_module","")

func _attached(part: PhysicsBody3D) -> bool:
	if not part is InteractableObject or not part.fastened: return false
	var root: PhysicsBody3D = part.assembly_root()
	return is_instance_valid(root) and not root.has_meta(CraneRigging.ATTACHED_META)

func _slots(machine: Dictionary) -> Array[InteractableObject]:
	var all: Array[InteractableObject] = []
	for part in machine.members:
		if not _attached(part): continue
		match _kind(part):
			"equip_dock","equip_bin": all.append(part)
			"equip_rail":
				for clip in part.mounts:
					if clip.equipment_owner == part: all.append(clip)
	all.sort_custom(func(a,b): return String(a.definition.object_id).naturalnocasecmp_to(String(b.definition.object_id))<0)
	var live: Array[int] = []
	for owner in all: live.append(owner.get_instance_id())
	for serial in _order.duplicate():
		if serial not in live: _order.erase(serial)
	if _swap not in live: _swap = 0
	for serial in live:
		if serial not in _order: _order.append(serial)
	all.sort_custom(func(a,b): return _order.find(a.get_instance_id())<_order.find(b.get_instance_id()))
	return all

func shift(index: int) -> void:
	index -= 1
	var pilot = _pilot.get_ref()
	var rows := _slots(pilot.optics.world.machines.describe(pilot.control))
	if index<1 or index>rows.size():
		pilot.notify("Choose a mounted slot")
		return
	if not _swap:
		_swap = _order[index-1]
		pilot.notify("Shift + another number to swap")
	else:
		var previous := _order.find(_swap)
		_order[previous] = _order[index-1]
		_order[index-1] = _swap
		_swap = 0
		pilot.notify("Hotkeys swapped")

func stow(mount: InteractableObject = null) -> void:
	_cancel()
	var pilot = _pilot.get_ref()
	var item: FasteningTool = pilot.equipped
	if not item:
		pilot.notify("Hands selected")
		return
	var machine: Dictionary = pilot.optics.world.machines.describe(pilot.control)
	if not pilot.authorized(machine) or not pilot.gun._powered(machine,machine.oem_scale,item):
		pilot.notify("Insufficient power · transfer cancelled")
		return
	var rows := _slots(machine)
	var origin: int = _origins.get(item.get_instance_id(),0)
	for row in rows:
		if row.get_instance_id()==origin:
			rows.erase(row)
			rows.push_front(row)
			break
	for row in rows:
		if _kind(row)!="equip_dock" or (mount and row!=mount): continue
		var storage := PhysicalContainer.contents_of(row)
		if not storage.items().is_empty() or not storage.admission(item).is_empty(): continue
		if item.fastened or item.freeze or item.equipment_owner or item.has_meta(CraneRigging.ATTACHED_META): break
		if _start_socket(row,item,false): return
		_secure(row,item,storage)
		return
	pilot.notify("No free compatible socket · Uni-Bolt still equipped")

func _secure(row: InteractableObject,item: FasteningTool,storage: InventoryContainer) -> void:
	var pilot = _pilot.get_ref()
	pilot.tool.clear()
	pilot.gun.stow()
	storage.commit_insert(item)
	_origins[item.get_instance_id()] = row.get_instance_id()
	storage.changed.emit()
	pilot.notify("Uni-Bolt secured")

func _draw_gun(machine: Dictionary,mount: InteractableObject,storage: InventoryContainer,item: FasteningTool) -> void:
	var pilot = _pilot.get_ref()
	if pilot.held or pilot.grips[pilot.arm].active():
		pilot.notify("Arm occupied · Tab for another arm")
		return
	if not storage.accessible or not storage.contains(item) or item.storage_owner!=storage:
		pilot.notify("Socket unavailable")
		return
	var powered: Dictionary = pilot.with_motor(machine,pilot.arm)
	if not pilot.gun._powered(powered,powered.oem_scale,item):
		pilot.notify("Insufficient grip power")
		return
	if _start_socket(mount,item,true): return
	_withdraw(machine,mount,storage,item)

func _withdraw(machine: Dictionary,mount: InteractableObject,storage: InventoryContainer,item: FasteningTool) -> void:
	var pilot = _pilot.get_ref()
	var prior := storage.records()
	storage.commit_remove(item)
	item.reparent(pilot.optics.world)
	item.state = InteractableObject.State.WORLD
	item.collision_layer = 1
	item.collision_mask = InteractableObject.WORLD_COLLISION_MASK
	item.freeze = false
	item.lock_rotation = false
	item.show()
	var issue: String = pilot.gun.equip(item,pilot.with_motor(machine,pilot.arm),true)
	if issue:
		storage.rollback_remove(item,prior)
		pilot.notify(issue)
		return
	_origins[item.get_instance_id()] = mount.get_instance_id()
	storage.changed.emit()
	pilot.notify("Uni-Bolt equipped")

func slot(index: int,chosen: InteractableObject = null) -> void:
	if index==1:
		stow()
		return
	index -= 1
	var pilot = _pilot.get_ref()
	if _remaining>0.:
		_cancel("Reach cancelled")
		return
	var machine: Dictionary = pilot.optics.world.machines.describe(pilot.control)
	if not pilot.authorized(machine):
		pilot.notify("Pilot link unavailable")
		return
	var rows := _slots(machine)
	if index<1 or index>rows.size():
		pilot.notify("No slot · fit a dock, bin or rail pouch")
		return
	if not pilot.arm:
		pilot.notify("No working arm")
		return
	var mount := rows[index-1]
	if not (Ability.tool(pilot.arm) if _kind(mount)=="equip_dock" else Ability.jaw(pilot.arm)):
		pilot.notify("Select a compatible arm")
		return
	var storage := PhysicalContainer.contents_of(mount)
	if chosen and not storage.contains(chosen):
		pilot.notify("Item moved")
		return
	if _kind(mount)=="equip_dock":
		if storage.items().is_empty(): pilot.notify("Empty socket · 1 to stow")
		elif storage.items()[0] is FasteningTool: _draw_gun(machine,mount,storage,storage.items()[0])
		return
	if pilot.equipped or (chosen and pilot.held):
		pilot.notify("Arm occupied · Tab for another arm")
		return
	var item := pilot.held as InteractableObject
	if pilot.held:
		if not item or item.fastened or item.freeze or item.equipment_owner:
			pilot.notify("Release the load first")
			return
		var issue := storage.admission(item)
		if not issue.is_empty():
			pilot.notify(issue)
			return
		for grip in pilot.grips.values():
			if grip.arm!=pilot.arm and grip.held==item:
				pilot.notify("Release the other jaw first")
				return
	else:
		if storage.items().is_empty():
			pilot.notify("Empty · grip a compatible item to stow")
			return
		item = chosen if chosen else storage.items()[0]
	_arm = pilot.arm
	_mount = mount
	_item = item
	_drawing = not pilot.held
	_remaining = 2.
	pilot.notify("Reaching · press slot again to cancel")

func _pose() -> Transform3D:
	# Present packed items at the external mouth of a bin or pouch.
	var bounds := ContainerPacking.local_bounds(_item)
	var box := _mount.get_node("CollisionShape3D").shape as BoxShape3D
	var top := box.size.y*.5
	var owner := _mount.global_transform
	if _mount is WorkshopWearable:
		owner.basis = _mount.equipment_owner.global_basis
		top = box.size.x*.5
	var rest := Vector3(0,top+.003+bounds.size.y*.5,0)-bounds.get_center()
	return owner.translated_local(rest)

func _heel(pose: Transform3D) -> Vector3:
	if _item is FasteningTool: return pose * Vector3(0,-.043,.180)
	var bounds := ContainerPacking.local_bounds(_item)
	return pose * (bounds.get_center()+Vector3.BACK*bounds.size.z*.5)

func _blocked(palm: Marker3D, point: Vector3,held_item: InteractableObject) -> bool:
	var rig: Dictionary = _arm.get_meta(&"oem_rig")
	var exclude: Array[RID] = [rig.joints.back().get_rid()]
	if held_item: exclude.append(held_item.get_rid())
	var graph: FasteningSystem = _pilot.get_ref().optics.world.fastening
	return not graph.cast(palm.global_position,point,exclude,true,3).is_empty()

func tick(machine: Dictionary,delta: float) -> void:
	var rows := _slots(machine)
	mounted_slots = rows
	if _remaining<=0.: return
	var pilot = _pilot.get_ref()
	if not is_instance_valid(_mount) or not is_instance_valid(_item) or _mount not in rows:
		_cancel("Mount disconnected")
		return
	if not is_instance_valid(_arm) or pilot.arm!=_arm or not _arm.functional() or not pilot.grips.has(_arm):
		_cancel("Arm changed")
		return
	if _socket:
		_socket_tick(machine,delta)
		return
	var grip = pilot.grips[_arm]
	var storage := PhysicalContainer.contents_of(_mount)
	if not storage.accessible or (_drawing and (grip.active() or not storage.contains(_item))) or (not _drawing and pilot.held!=_item):
		_cancel("Grip or slot changed")
		return
	if not machine.controlled or not machine.oem_powered or machine.owner!="Remote pilot" or _arm.rated_capacity_kg*machine.oem_scale<_item.mass:
		_cancel("Insufficient grip power")
		return
	var pose := _pose()
	var point := _heel(pose)
	var shoulder := _arm.to_global(OemLimbs.anchor(_arm.stage,true,0).origin)
	var rig: Dictionary = _arm.get_meta(&"oem_rig")
	var palm: Marker3D = rig.datum
	# The wrist must approach the handle from behind. Reject remote
	# sockets before trying to wind joints through the body.
	var radius := .084 if _arm.stage==3 else .052
	var reach := palm.position.y+radius*.45+.008
	for length: float in rig.chain.lengths: reach += length
	if not pilot.owners.reachable(shoulder,point,reach) or (point-shoulder).dot(pose.basis.z)>reach-palm.position.y*1.55:
		_cancel("Mount out of reach")
		return
	pilot.owners.request(_arm,&"draw",point)
	if not grip.reach_mount(point,machine.oem_scale,delta):
		_remaining -= delta
		if _remaining<=0.: _cancel("Mount out of reach · check the approach")
		return
	if palm.global_basis.y.dot(-pose.basis.z)<.55 or _blocked(palm,point,null if _drawing else _item):
		_cancel("Mount blocked · approach from handle side")
		return
	if _drawing:
		_draw(machine,pose,point,storage,grip)
	else:
		_stow(pose,storage,grip)

func _draw(machine: Dictionary,pose: Transform3D,point: Vector3,storage: InventoryContainer,grip: RefCounted) -> void:
	var pilot = _pilot.get_ref()
	var world: Node = pilot.optics.world
	var clearance := PlacementClearance.new()
	if not clearance.configure(_item) or not clearance.physically_clear(pose):
		_cancel("Clear the dock opening")
		return
	var prior := storage.records()
	storage.commit_remove(_item)
	_item.reparent(world)
	_item.global_transform = pose
	_item.state = InteractableObject.State.WORLD
	_item.collision_layer = 1
	_item.collision_mask = InteractableObject.WORLD_COLLISION_MASK
	_item.freeze = false
	_item.lock_rotation = false
	_item.show()
	var root := world.fastening.physics_root(_mount if not _mount is WorkshopWearable else _mount.equipment_owner) as RigidBody3D
	if root:
		_item.linear_velocity = ContactPush.point_velocity(root,pose.origin)
		_item.angular_velocity = root.angular_velocity
	world.fastening.sync_body_transform(_item)
	if not grip.at_jaw(machine,_item,point):
		storage.rollback_remove(_item,prior)
		_cancel("Jaw missed · item remains secured")
		return
	storage.changed.emit()
	_cancel("Equipped "+_item.definition.display_name)

func _stow(pose: Transform3D,storage: InventoryContainer,grip: RefCounted) -> void:
	for other in _pilot.get_ref().grips.values():
		if other!=grip and other.held==_item:
			_cancel("Release the other jaw first")
			return
	if _item.has_meta(CraneRigging.ATTACHED_META) or _item.freeze:
		_cancel("Item in use")
		return
	if _item.global_position.distance_to(pose.origin)>.085 or (_item is FasteningTool and _item.global_basis.z.dot(pose.basis.z)<.85):
		_cancel("Align the tool with its dock")
		return
	var clearance := PlacementClearance.new()
	if not clearance.configure(_item) or not clearance.physically_clear(pose) or clearance.sweep_fractions(_item.global_transform,pose.origin-_item.global_position,0.).x<.999:
		_cancel("Clear the dock opening")
		return
	var issue := storage.insert(_item)
	if issue.is_empty():
		grip.release("Stowed")
		issue = "Stowed "+_item.definition.display_name
	_cancel(issue)

func rack(pilot: RefCounted,machine: Dictionary) -> Node:
	if not pilot.arm or not machine.controlled or not machine.oem_powered or machine.owner!="Remote pilot": return null
	var rig: Dictionary = pilot.arm.get_meta(&"oem_rig")
	var palm: Marker3D = rig.datum
	for part in machine.members:
		if not _attached(part) or _kind(part)!="equip_rack": continue
		if pilot.equipped:
			for bolt in part.rounds:
				if bolt.grade==FasteningTool.GRADES[pilot.equipped.grade_index]: return part
			continue
		var point: Vector3 = part.to_global(Vector3.UP*.029)
		var offset := palm.global_position-point
		if offset.length()>.27 or offset.dot(part.global_basis.y)<=0: continue
		var excluded: Array[RID] = [rig.joints.back().get_rid()]
		if pilot.held: excluded.append(pilot.held.get_rid())
		if pilot.optics.world.fastening.cast(palm.global_position,point,excluded,true,3).is_empty(): return part
	return null

# An arbitrary installed dock can face the frame or sit behind the elbow.
# Keep the existing powered feed for such mounts. Only commit to a physical
# approach if both the actual grip and the retention exit are attainable.
func _start_socket(mount: InteractableObject,item: FasteningTool,drawing: bool) -> bool:
	var pilot = _pilot.get_ref()
	if pilot.engineering or visible: return false
	var part: VehicleModule = pilot.arm
	var seat: Transform3D = Gun.offset(part) if drawing else pilot.gun.seat
	var grip := mount.global_transform*Dock.DOCK_POSE*seat.affine_inverse()
	for height in [HANDLE_RISE,HANDLE_RISE+EXTRACTION]:
		if OemLimbs.direct(part,grip.translated(mount.global_basis.y*height),1.,true)>.009: return false
	_mount = mount
	_arm = part
	_seat = seat
	_item = item
	_drawing = drawing
	_socket = true
	_phase = 0
	_remaining = 2.5
	pilot.tool.clear()
	pilot.notify("Reaching socket · Tab cancels")
	return true

func _socket_tick(machine: Dictionary,delta: float) -> void:
	var pilot = _pilot.get_ref()
	var store := PhysicalContainer.contents_of(_mount)
	var in_dock := _drawing and _phase<2
	if not store.accessible or not pilot.authorized(machine) or not pilot.gun._powered(machine,machine.oem_scale,_item):
		_cancel("Socket unavailable")
		return
	if (in_dock and (pilot.held or pilot.grips[_arm].active() or not store.contains(_item))) or (not in_dock and (pilot.equipped!=_item or not store.items().is_empty())):
		_cancel("Socket or grip changed")
		return
	_remaining -= delta
	if _remaining<=0.:
		_cancel("Socket reach stalled")
		return
	var palm: Marker3D = _arm.get_meta(&"oem_rig").datum
	var goal: Transform3D = _mount.global_transform*Dock.DOCK_POSE*_seat.affine_inverse()
	goal.origin += _mount.global_basis.y*(HANDLE_RISE if _phase==1 else HANDLE_RISE+EXTRACTION)
	if _blocked(palm,goal.origin,null if in_dock else _item):
		_cancel("Socket path blocked")
		return
	pilot.owners.request(_arm,&"draw",goal.origin)
	OemLimbs.direct(_arm,goal)
	if palm.global_position.distance_to(goal.origin)>.012 or palm.global_basis.get_rotation_quaternion().angle_to(goal.basis.get_rotation_quaternion())>.11: return
	if _phase==1:
		if _drawing:
			_withdraw(machine,_mount,store,_item)
			if pilot.equipped!=_item:
				_cancel()
				return
		else:
			if not store.admission(_item).is_empty():
				_cancel("Dock changed")
				return
			_secure(_mount,_item,store)
			_cancel()
			return
	_phase += 1
	if _phase>2: _cancel()
