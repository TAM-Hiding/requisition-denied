class_name RoboticsService
extends Node
## A latch is a removable physical graph edge. Neither dock owns its contents.
const SEAT := Vector3(0,.024,0)
const DIRECT_PACKS := ["veh_battery_1","veh_battery_2","veh_battery_3",VehicleCatalog.SPRINT]
const FlatPower := preload("res://scripts/robotics/flat_power.gd")
const Gait := preload("res://scripts/robotics/oem_gait.gd")
const OemActions := preload("res://scripts/robotics/oem_actions.gd")
var grapples := preload("res://scripts/robotics/grapple.gd").new()
var gait := Gait.new()
var _stances := {}
var _support := {}
var _previous: VehicleModule
const ACTIONS := [&"exchange_limbs",&"pilot_machine",&"rotate_forward",&"insert_module",&"release_latch",&"cycle_pose",&"view_onboard",&"assign_camera"]
var world: Node
var graph: FasteningSystem
var moving: Array[VehicleModule] = []
var projected: VehicleModule
var editing: ConfirmationDialog

func configure(facility: Node) -> void:
	world = facility
	OemActions.install()
	grapples.configure(facility)
	graph = world.fastening
	process_physics_priority = 2

func latch(part: PhysicsBody3D) -> FastenerConnection:
	for link in graph.incident(part):
		if link.latched:
			return link
	return null

static func seat_for(socket_recipe: String) -> Vector3:
	return FlatPower.SEAT if FlatPower.is_socket(socket_recipe) else SEAT

static func fits(socket_recipe: String, pack_recipe: String) -> bool:
	if FlatPower.is_socket(socket_recipe):
		return FlatPower.fits(socket_recipe,pack_recipe)
	if socket_recipe == "oem_socket_bp_2" and pack_recipe == VehicleCatalog.SPRINT:
		return true
	return {"oem_socket_vc":"veh_cluster", "oem_socket_bp_1":"veh_battery_1",
		"oem_socket_bp_2":"veh_battery_2", "oem_socket_bp_3":"veh_battery_3"}.get(socket_recipe) == pack_recipe

static func accepts(socket: VehicleModule, part: VehicleModule) -> bool:
	if not is_instance_valid(socket) or not is_instance_valid(part): return false
	if not ((socket.module_kind == &"cluster_socket" and part.module_kind == &"cluster") or
			(socket.module_kind == &"battery_socket" and part.module_kind == &"battery")):
		return false
	return fits(socket.get_meta(&"stock_recipe",""),part.get_meta(&"stock_recipe",""))

static func seated(recipe: String, dock: Transform3D, pack: Transform3D) -> bool:
	if not dock.is_finite() or not pack.is_finite(): return false
	if absf(dock.basis.determinant()-1.)>.0001 or absf(pack.basis.determinant()-1.)>.0001: return false
	var gap := (dock * seat_for(recipe)).distance_to(pack.origin)
	return gap <= .001 and dock.basis.orthonormalized().get_rotation_quaternion().angle_to(
		pack.basis.orthonormalized().get_rotation_quaternion()) <= .002

## Direct mount BP-I..III (including Sprint) retain their existing wiring.
## Flat packs conduct through the keyed latch and a physical tray mounting.
## Merely welding the battery casing to a chassis cannot power that chassis.
static func valid_supply(cell: MachineComponent) -> bool:
	if not is_instance_valid(cell) or cell.is_queued_for_deletion(): return false
	var graph := cell.fastening_system
	if not is_instance_valid(graph) or not cell.fastened or not graph.usable_body(cell): return false
	var recipe := String(cell.get_meta(&"stock_recipe",""))
	var flat := FlatPower.is_pack(recipe)
	if not flat and not cell.has_meta(&"no_fasteners"): return recipe in DIRECT_PACKS
	var links := graph.incident(cell)
	if links.size()!=1 or not links[0].latched or links[0].b!=cell: return false
	if not graph.usable_body(links[0].a): return false
	var socket := links[0].a as VehicleModule
	if not socket or not socket.definition or not socket.functional() or not accepts(socket,cell): return false
	if graph.physics_root(socket) != graph.physics_root(cell) or not seated(
			socket.get_meta(&"stock_recipe",""),socket.global_transform,cell.global_transform):
		return false
	if not flat: return true
	for edge in graph.incident(socket):
		if not edge.latched and not edge.empty() and graph.usable_body(edge.other(socket)): return true
	return false

# Both velocities are at the same world point. Translation alone is
# insufficient for servicing a tray mounted near the end of a turning rig.
static func _point_velocity(body: PhysicsBody3D, point: Vector3) -> Vector3:
	if not body is RigidBody3D or body.freeze: return Vector3.ZERO
	return body.linear_velocity + body.angular_velocity.cross(point-body.to_global(body.center_of_mass))

func _check_key(socket: VehicleModule, part: VehicleModule, offset: Vector3) -> String:
	if not socket.functional() or not part.functional(): return "Damaged receiver or pack"
	if offset.y < .011 or offset.y > .136 or Vector2(offset.x,offset.z).length() > .025:
		return "Centre the pack within 25 mm, up to 120 mm above the contact plate"
	if socket.global_basis.y.dot(part.global_basis.y) < .966 or socket.global_basis.z.dot(part.global_basis.z) < .966:
		return "Match the arrows and place the terminals down"
	var carrier := graph.physics_root(socket)
	var relative := _point_velocity(part,part.global_position)-_point_velocity(carrier,part.global_position)
	var spin: Vector3 = carrier.angular_velocity if carrier is RigidBody3D else Vector3.ZERO
	if relative.length() > .65 or (part.angular_velocity-spin).length() > 1.5:
		return "Let the pack settle on the rails before latching"
	return ""

func _clear_insertion(socket: VehicleModule, part: VehicleModule, pose: Transform3D, flat: bool) -> bool:
	# A ray down the centre misses a thin obstruction under a corner.
	# Sweep every pack collider from its loose orientation to its seat.
	# Keep each step below half the 10 mm flange thickness, including
	# corner travel during rotation. Ignore only this tray, never its rig.
	var steps := 1
	var origin := part.global_transform
	if flat:
		var angle := origin.basis.orthonormalized().get_rotation_quaternion().angle_to(
			pose.basis.orthonormalized().get_rotation_quaternion())
		steps = maxi(1,ceili((origin.origin.distance_to(pose.origin)+.30*angle)/.004))
	var query := PhysicsShapeQueryParameters3D.new()
	query.exclude = [part.get_rid()]
	query.collision_mask = 1
	var space := part.get_world_3d().direct_space_state
	var shapes := graph.active_shapes(part)
	if shapes.is_empty(): return false
	for shape in shapes:
		query.shape = shape.shape
		for step in range(1,steps+1):
			var current := pose if step==steps else origin.interpolate_with(pose,float(step)/steps)
			query.transform = current * shape.transform
			for hit in space.intersect_shape(query):
				if FasteningSystem.logical_body(hit.collider,hit.shape) != socket: return false
	return true

func insert(socket: VehicleModule, part: VehicleModule) -> String:
	if not graph.compatible(socket) or not graph.compatible(part) or not accepts(socket,part):
		return "Use the matching removable pack or VC-1"
	if latch(socket) != null or part.fastened:
		return "Release the existing attachment first"
	var recipe := String(socket.get_meta(&"stock_recipe",""))
	var flat := FlatPower.is_socket(recipe)
	var pose := socket.global_transform.translated_local(seat_for(recipe))
	var offset := socket.to_local(part.global_position)
	if offset.length() > .46 or offset.y < -.005:
		return "Bring the module to the open face of the socket"
	var root := graph.physics_root(socket)
	if part.has_meta(CraneRigging.ATTACHED_META) or root.has_meta(CraneRigging.ATTACHED_META):
		return "Lower and unrig the frame before servicing"
	if flat:
		var issue := _check_key(socket,part,offset)
		if not issue.is_empty(): return issue
	elif root is RigidBody3D and root.linear_velocity.length() > .25:
		return "Stop before servicing"
	# Check the transfer path and final envelope. Only the carrier itself
	# may touch the pack at its mounting face, not other compound members.
	var ignore: Array[RID] = [part.get_rid()]
	var hit := graph.cast(part.global_position,pose.origin,ignore,false,1)
	if not hit.is_empty() and FasteningSystem.logical_body(hit.collider,hit.shape) != socket:
		return "Clear the insertion path"
	if not _clear_insertion(socket,part,pose,flat):
		return "Clear the socket bay"
	part.global_transform = pose
	part.linear_velocity = Vector3.ZERO
	part.angular_velocity = Vector3.ZERO
	graph.sync_body_transform(part)
	var link := FastenerConnection.new()
	link.a = socket
	link.b = part
	link.id = graph._next_group
	graph._next_group += 1
	link.created_revision = graph.topology_revision+1
	lock_link(link)
	graph.connections.append(link)
	graph.connection_revision += 1
	# A pack can outweigh the old solver root. Keep the carrier's motion
	# authoritative rather than turning a stationary pack into the driver.
	graph.rebuild({root:true} if flat else {})
	return ""

static func lock_link(link: FastenerConnection) -> void:
	link.latched = true
	link.b.set_meta(&"no_fasteners",true)
	OemFrames.latch(link.a,true)

func withdraw(part: VehicleModule) -> String:
	var link := latch(part)
	if link == null or not graph.usable_body(link.a) or not graph.usable_body(link.b) or not graph.assembly_available(part):
		return "No accessible latch"
	var root := graph.physics_root(part)
	if not graph.usable_body(root) or not link.b is VehicleModule: return "Missing latch hardware"
	var flat := FlatPower.is_socket(link.a.get_meta(&"stock_recipe",""))
	if root.has_meta(CraneRigging.ATTACHED_META) or (not flat and root is RigidBody3D and root.linear_velocity.length()>.25):
		return "Stop and unrig the machine first"
	var pack := link.b as VehicleModule
	var release_velocity := _point_velocity(root,pack.to_global(pack.definition.properties.get(&"center_of_mass_local",Vector3.ZERO)))
	var spin: Vector3 = root.angular_velocity if root is RigidBody3D else Vector3.ZERO
	link.b.remove_meta(&"no_fasteners")
	OemFrames.latch(link.a,false)
	graph.connections.erase(link)
	graph.connection_revision += 1
	graph.rebuild({root:true} if flat and root!=pack else {})
	if flat:
		# The unlocked pack stays at the seat. It inherits velocity at
		# its own COM and remains loose until physically lifted with G.
		pack.linear_velocity = release_velocity
		pack.angular_velocity = spin
	pack.sleeping = false
	return ""

func nearest(socket: VehicleModule) -> VehicleModule:
	var candidate: VehicleModule
	var best := .46
	for module: VehicleModule in get_tree().get_nodes_in_group(&"vehicle_modules"):
		if not world.is_ancestor_of(module) or not accepts(socket,module) or module.fastened or not graph.compatible(module):
			continue
		var local := socket.to_local(module.global_position)
		if local.y >= -.005 and local.length() <= best:
			best = local.length()
			candidate = module
	return candidate

func open_tray(part: VehicleModule) -> VehicleModule:
	var tray: VehicleModule
	var best := .46
	for socket: VehicleModule in get_tree().get_nodes_in_group(&"vehicle_modules"):
		if not world.is_ancestor_of(socket) or not accepts(socket,part) or latch(socket) or not graph.compatible(socket):
			continue
		var offset := socket.to_local(part.global_position)
		if offset.y >= -.005 and offset.length() <= best:
			tray = socket
			best = offset.length()
	return tray

func actions(part: VehicleModule) -> Array[StringName]:
	var result: Array[StringName] = []
	if part.module_kind==&"service_stand": result.append(&"exchange_limbs")
	if latch(part):
		result.append(&"release_latch")
	elif part.module_kind in OemCatalog.SOCKETS or (not part.fastened and part.module_kind in [&"cluster",&"battery"] and open_tray(part)):
		result.append(&"insert_module")
	if part.module_kind in OemCatalog.ARTICULATED:
		result.append(&"cycle_pose")
	if part.module_kind in OemCatalog.OPTICAL:
		result.append_array([&"view_onboard",&"assign_camera"])
	if part.module_kind in OemCatalog.OPTICAL or part.module_kind == &"cluster":
		result.append(&"pilot_machine")
	if part.module_kind == &"cluster":
		result.append(&"rotate_forward")
	return result

func act(part: VehicleModule, action: StringName) -> String:
	match action:
		&"pilot_machine":
			project(null)
			return world.optics.pilot.start(part)
		&"rotate_forward":
			if world.machines.describe(part).owner not in ["None","Idle"]: return "Stop the operator first"
			part.forward_quarters = (part.forward_quarters+1)%4
			return "Machine forward · %d° clockwise from VC-1" % (90*part.forward_quarters)
		&"release_latch":
			var issue := withdraw(part)
			return "Released · Lift module clear with G" if issue.is_empty() else issue
		&"insert_module":
			var socket := part if part.module_kind in OemCatalog.SOCKETS else open_tray(part)
			if not socket: return "No open matching socket"
			var module := nearest(socket) if part == socket else part
			if not module:
				if FlatPower.is_socket(socket.get_meta(&"stock_recipe","")):
					return "Centre the matching BP pack above the tray and match its arrows"
				return "Place loose matching hardware on the socket, within 46 cm"
			var issue := insert(socket,module)
			return "Latched · "+WorldEntities.id_for(module) if issue.is_empty() else issue
		&"view_onboard":
			project(null)
			return world.optics.start(part)
		&"cycle_pose":
			return request_pose(part,1 if part.oem_pose == 0 else (-1 if part.oem_pose > 0 else 0))
	return ""

func request_pose(part: VehicleModule, goal: float) -> String:
	if not part.functional() or not part.module_kind in OemCatalog.ARTICULATED or not is_finite(goal):
		return "Actuator offline"
	part.pose_goal = clampf(goal,-1,1)
	var machine: Dictionary = world.machines.describe(part)
	if not machine.controlled or not machine.oem_powered or machine.oem_scale < .9999:
		part.pose_goal = part.oem_pose
		return "Pose requires one controller and sufficient pack output"
	if part.has_meta(&"oem_rig"):
		part.get_meta(&"oem_rig").targets.clear()
		part.settling_s = .75
	if not moving.has(part):
		moving.append(part)
	return ""

func balancing(cluster: VehicleModule) -> bool:
	return is_instance_valid(cluster) and cluster.balance_duty > 0 and _stances.has(cluster)

## Run before any bank is billed. Release old targets first, even when
## the same links have just moved into another controller's domain.
func begin_balance(islands: Dictionary) -> void:
	_support.clear()
	var pilot = world.optics.pilot
	if _previous != pilot.control or (not is_instance_valid(pilot.control) and gait.has_stance()):
		if is_instance_valid(_previous) and gait.has_stance():
			# Preserve recent stance contacts across a mid-step release.
			var stance := Gait.new()
			stance.inherit_contacts(gait)
			_stances[_previous] = stance
		gait.reset()
		_previous = pilot.control
	for vc in _stances.keys():
		var stance: Gait = _stances[vc]
		if is_instance_valid(vc):
			vc.balance_duty = 0.
			var data: Dictionary = islands.get(graph.physics_root(vc),{})
			if vc != pilot.control and data.get("cluster") == vc and stance.matches(data.roles.get(&"leg",[])):
				continue
		if vc == pilot.control and is_instance_valid(vc) and stance._height > .015:
			gait.inherit_contacts(stance)
		stance.reset()
		_stances.erase(vc)

func _available(machine: Dictionary) -> bool:
	if not machine.controlled or machine.cluster == world.optics.pilot.control: return false
	var legs: Array = machine.roles.get(&"leg",[])
	if legs.size() < 2: return false
	for island in machine.roots:
		if not island is RigidBody3D or island.freeze or island.has_meta(CraneRigging.ATTACHED_META):
			return false
		if island is InteractableObject and island.state != InteractableObject.State.WORLD:
			return false
	for leg in legs:
		if leg in moving or leg.oem_pose != 0 or not leg.functional() or leg.global_basis.y.y > -.84:
			return false
	return true

func balance(machine: Dictionary,delta: float) -> void:
	var vc: VehicleModule = machine.cluster
	if _available(machine):
		if not _stances.has(vc): _stances[vc] = Gait.new()
		var stance: Gait = _stances[vc]
		stance.tick(world,machine,Vector2.ZERO,0.,false,false,false,1.,delta,true)
		if vc.balance_duty > 0:
			for leg in machine.roles[&"leg"]: _support[leg] = machine.oem_scale
			return
	if _stances.has(vc):
		_stances[vc].reset()
		_stances.erase(vc)

func _physics_process(delta: float) -> void:
	if not world or not world.world_ready: return
	var pilot = world.optics.pilot
	grapples.tick(delta)
	var powered := _support.duplicate()
	if is_instance_valid(pilot.control):
		var active: Dictionary = world.machines.describe(pilot.control)
		pilot.tick(active,active.oem_scale,delta)
		if is_instance_valid(pilot.control):
			var intent = world.optics.motion_intent(active)
			gait.tick(world,active,intent.move,intent.turn,intent.boost,intent.crouch,intent.jump,active.oem_scale,delta)
			pilot.leg_jog(active.oem_scale,delta)
			pilot.jump = false
			for leg in active.roles.get(&"leg",[]):
				if leg.functional(): powered[leg] = active.oem_scale
			for manipulator in active.roles.get(&"arm",[])+active.roles.get(&"fork",[]):
				if pilot.working(manipulator): powered[manipulator] = active.oem_scale
			# End bench programs before the operator takes the same actuator.
			for part in moving.duplicate():
				if part in active.members and part.has_meta(&"oem_rig"):
					part.pose_goal = part.oem_pose
					part.settling_s = 0.0
					moving.erase(part)
			if not active.wheels.is_empty():
				var move: Vector2 = intent.move.rotated(-pilot.control.forward_quarters*PI*.5)
				if pilot.forks.active: pilot.forks.travel(world.vehicle_drive,pilot.control,move,intent.turn)
				else: world.vehicle_drive.command(pilot.control,move,intent.turn)
	for part in moving.duplicate():
		if not graph.usable_body(part):
			moving.erase(part)
			continue
		var machine: Dictionary = world.machines.describe(part)
		if not machine.controlled or not machine.oem_powered or not part.functional():
			part.pose_goal = part.oem_pose
			part.settling_s = 0.0
		else:
			powered[part] = machine.oem_scale
		OemCatalog.pose(part,move_toward(part.oem_pose,part.pose_goal,delta*.8))
		if part.oem_pose == part.pose_goal:
			if part.settling_s > 0 and part.get_meta(&"oem_rig").error_deg > .5:
				part.settling_s = maxf(0,part.settling_s-delta)
				if part.settling_s > 0: continue
			part.settling_s = 0.0
			moving.erase(part)

	var recovery := {}
	for part in get_tree().get_nodes_in_group(&"vehicle_modules"):
		if part.module_kind==&"service_stand" and world.is_ancestor_of(part): OemCatalog.Rack.transfer(part,delta)
		if part.has_meta(&"oem_rig") and world.is_ancestor_of(part):
			OemLimbs.drive(part,delta,powered.get(part,0.0))

			if part.module_kind == &"leg" and powered.get(part,0.0) <= 0.:
				var frame := graph.physics_root(part) as RigidBody3D
				if frame and not frame.freeze and not frame.sleeping:
					var foot: RigidBody3D = part.get_meta(&"oem_rig").joints.back()
					_collect_support(frame,foot,recovery)
	for frame: RigidBody3D in recovery:
		var contacts: Array = recovery[frame]
		for contact in contacts:
			_relieve_contact(frame,contact,delta/contacts.size())

# With the motors braked, a light sole can settle into the slab under
# several serial hinges. Precondition the frame against that same static
# contact before solving the hinges. Never supply missing ground contact.
func _collect_support(frame: RigidBody3D,foot: RigidBody3D,recovery: Dictionary) -> void:
	var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
	if not state: return
	var deepest := .003
	var contact := {}
	for i in state.get_contact_count():
		if not state.get_contact_collider_object(i) is StaticBody3D: continue
		var axis := state.get_contact_local_normal(i)
		if axis.y < .7: continue
		var point := state.get_contact_local_position(i)
		var depth := axis.dot(state.get_contact_collider_position(i)-point)
		if depth > deepest:
			deepest = depth
			contact = {"normal":axis,"point":point,"depth":depth}
	if contact.is_empty(): return
	if not recovery.has(frame): recovery[frame] = []
	recovery[frame].append(contact)

func _relieve_contact(frame: RigidBody3D,contact: Dictionary,share: float) -> void:
	var state := PhysicsServer3D.body_get_direct_state(frame.get_rid())
	if not state: return
	var normal: Vector3 = contact.normal
	var offset: Vector3 = contact.point-frame.global_position
	var arm := offset-state.center_of_mass
	var speed := normal.dot(state.linear_velocity + state.angular_velocity.cross(arm))
	var torque := arm.cross(normal)
	var inverse := state.inverse_mass + torque.dot(state.inverse_inertia_tensor*torque)
	# Bound the combined correction below the frame's weight. No balance
	# torques or extra traction, and no support during lift-off.
	var budget := maxf(0.,-normal.dot(state.total_gravity))*share*.95
	var correction := maxf(0.,(contact.depth-.003)*36. - maxf(speed,0.))
	if correction > 0. and inverse > 0.:
		frame.apply_impulse(normal*minf(correction/inverse,frame.mass*budget),offset)

func describe(machine: Dictionary) -> void:
	if not machine.controlled: return
	for kind in [&"arm",&"leg",&"camera",&"head",&"fork"]:
		for part: VehicleModule in machine.roles.get(kind,[]):
			if not part.functional(): continue
			var feature := "Onboard optics"
			if kind == &"fork": feature = "Fork lift"
			if kind == &"arm":
				feature = {"GA-1":"Grapple","TA-1":"Tool collet","MA-1":"Magnet",
					"RA-1":"Telescopic jaw","PA-1":"Precision jaw"}.get(part.get_meta(&"oem_rig").get("family",""),"Arm pose")
			if kind == &"leg": feature = "Leg pose"
			if machine.oem_powered and not machine.capabilities.has(feature):
				machine.capabilities.append(feature)
			if not machine.wheels.size():
				machine.status = "OEM READY" if machine.oem_powered else "INSUFFICIENT OEM POWER"

func project(part: Node) -> void:
	if is_instance_valid(projected) and projected != part:
		OemOptics.cone(projected,false)
	projected = part as VehicleModule
	if projected and projected.module_kind in OemCatalog.OPTICAL:
		OemOptics.cone(projected,true)

func assign(part: VehicleModule, caption: String, slot: int, primary: bool) -> void:
	for other in world.machines.members_of(part):
		if other is VehicleModule and other.module_kind in OemCatalog.OPTICAL:
			if primary: other.oem_primary = false
			if slot != 0 and other.oem_slot == slot: other.oem_slot = 0
	part.oem_label = caption.strip_edges().left(32)
	part.oem_slot = clampi(slot,0,10)
	part.oem_primary = primary

func edit_camera(part: VehicleModule, ui: CanvasLayer) -> void:
	editing = ConfirmationDialog.new()
	editing.title = "Onboard camera · "+WorldEntities.id_for(part)
	var box := VBoxContainer.new()
	editing.add_child(box)
	var caption := LineEdit.new()
	caption.placeholder_text = "Camera label"
	caption.max_length = 32
	caption.text = part.oem_label
	box.add_child(caption)
	var slot := OptionButton.new()
	slot.add_item("Automatic slot")
	for i in range(1,11): slot.add_item("Ctrl + %d" % (i%10))
	slot.select(part.oem_slot)
	box.add_child(slot)
	var primary := CheckBox.new()
	primary.text = "Primary view"
	primary.button_pressed = part.oem_primary
	box.add_child(primary)
	ui.add_child(editing)
	editing.confirmed.connect(func():
		if graph.usable_body(part): assign(part,caption.text,slot.selected,primary.button_pressed))
	editing.visibility_changed.connect(func():
		if not editing.visible:
			editing.queue_free()
			ui.close_menu())
	editing.popup_centered(Vector2i(380,210))
	caption.grab_focus()
