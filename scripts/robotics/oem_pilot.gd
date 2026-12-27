class_name OemPilot
extends RefCounted
## One Development operator owns a VC, independently of the optical feed.
## All key and grip state disappears with the live session.
const Ability := preload("res://scripts/robotics/arm_capability.gd")
const PAIRS := [[KEY_J,KEY_L],[KEY_I,KEY_K],[KEY_U,KEY_O]]
var forks := preload("res://scripts/robotics/fork_controls.gd").new()
var optics: Node
var control: VehicleModule
var arm: VehicleModule
var move := Vector2.ZERO
var yaw := 0.0
var boost := false
var crouch := false
var jump := false
const Grip := preload("res://scripts/robotics/manipulator_grip.gd")
var grips := {}
var owners := preload("res://scripts/character/limb_requests.gd").new()
const Gun := preload("res://scripts/robotics/equipped_gun.gd")
const EXTRA := [[KEY_7,KEY_8],[KEY_9,KEY_0],[KEY_MINUS,KEY_EQUAL]]
var guns := {}
var gun: Gun:
	get: return guns.get(arm) if is_instance_valid(arm) else null
var equipped: FasteningTool:
	get: return gun.item if gun and is_instance_valid(gun.item) else null
var _draw_w := 0.0
var _supply := 1.0
var _selected: Grip
var status: String:
	get: return _selected.status if _selected else "FL-3 Loadmaster" if forks.available() else "No powered arm"
var held: PhysicsBody3D:
	get: return equipped if equipped else _selected.held if _selected and is_instance_valid(_selected.held) else null
var aim_assist: bool:
	get: return _selected != null and _selected.aim_assist
var _aim_point: Vector3:
	get: return _selected._aim_point if _selected else Vector3.ZERO
var _anchor: Vector3:
	get: return _selected._anchor if _selected else Vector3.ZERO
var _offset: Vector3:
	get: return _selected._offset if _selected else Vector3.ZERO
var _keys := {}
const Actions := preload("res://scripts/actions/body_actions.gd")
var engineering := false
var _leg: VehicleModule
var _pose := {}
var _leg_list: Array[VehicleModule] = []
var tool := preload("res://scripts/robotics/manipulator_tool.gd").new()
var loadout := preload("res://scripts/inventory/mounted_loadout.gd").new(self)
var _pending_g := -1
var _precision := false
var _rotating := false
var _notice := ""
var _notice_s := 0.
var _climbing := false
var _pull := 0.
var _stroke := 0.
var _arms: Array[VehicleModule] = []
var _has_legs := false
var _has_wheels := false
var _linked := false

func _init(host: Node) -> void:
	optics = host

func start(part: VehicleModule) -> String:
	if not (OS.is_debug_build() or String(ProjectSettings.get_setting("application/config/version","")).ends_with("-dev")):
		return "Development controls unavailable"
	if optics.active() or not is_instance_valid(part): return "Finish the current operation"
	var machine: Dictionary = optics.world.machines.describe(part)
	if not machine.controlled or not machine.oem_powered: return "Fit one healthy controller and a charged pack"
	if machine.owner != "Idle": return "Stop the current operator or route first"
	var primary: VehicleModule = optics.primary(machine)
	if not primary: return "Install an optical package"
	var issue: String = optics.start(primary)
	if not issue.is_empty(): return issue
	control = machine.cluster
	optics.steering.begin(machine)
	_refresh(machine)
	return ""

func _refresh(machine: Dictionary) -> void:
	var fork_active := forks.active
	forks.refresh(machine)
	if fork_active and not forks.active: pause_input()
	_arms.clear()
	_has_legs = machine.roles.has(&"leg")
	_has_wheels = not machine.wheels.is_empty()
	_leg_list.clear()
	for part: VehicleModule in machine.roles.get(&"leg",[]):
		if part.functional(): _leg_list.append(part)
	if _leg not in _leg_list: _leg = null
	for leg in _pose.keys():
		if not is_instance_valid(leg) or leg not in _leg_list: _pose.erase(leg)
	for part: VehicleModule in machine.roles.get(&"arm",[]):
		if part.functional(): _arms.append(part)
	_arms.sort_custom(func(a,b): return WorldEntities.id_for(a).naturalnocasecmp_to(WorldEntities.id_for(b)) < 0)
	for part in grips.keys():
		if not is_instance_valid(part) or part not in _arms:
			guns[part].release()
			guns.erase(part)
			grips[part].disconnect_arm()
			grips.erase(part)
	for part in _arms:
		if not guns.has(part): guns[part] = Gun.new(part)
		if not grips.has(part): grips[part] = Grip.new(part,optics)
	if arm not in _arms: _select(0)

func _select(index: int) -> void:
	# Jog keys do not transfer to another arm. Existing joint targets,
	# grips and assisted reach jobs remain owned by their cartridges.
	tool.clear()
	loadout._cancel()
	_stop_slide()
	for pair in PAIRS+EXTRA:
		for key in pair: _keys.erase(key)
	arm = null if _arms.is_empty() else _arms[index%_arms.size()]
	_selected = grips.get(arm)
	_pending_g = -1
	_rotating = false

func steering_constrained() -> bool:
	if forks.active or engineering or _climbing or _pull>0. or _pending_g>=0 or _rotating: return true
	if tool.aiming or not tool._queue.is_empty() or tool.wrench.operating(): return true
	if _axis(KEY_Q,KEY_R)!=0. or _axis(KEY_LEFT,KEY_RIGHT)!=0.: return true
	if optics.world.get_node("InteractionUI").inventory.construct_pilot==self: return true
	for part in grips:
		if not is_instance_valid(part) or grips[part].active() or loadout.working(part) or guns[part].returning(): return true
	return false

func pause_input() -> void:
	_stop_slide()
	forks.clear()
	if is_instance_valid(control): optics.world.robotics.grapples.clear_input()
	optics.steering.cancel()
	_keys.clear()
	move = Vector2.ZERO
	yaw = 0.
	boost = false
	jump = false
	crouch = false
	_pending_g = -1
	_rotating = false
	_linked = false
	_climbing = false
	tool.clear()
	loadout._cancel()
	for grip in grips.values():
		if not is_instance_valid(grip.held): grip.release()

func clear() -> void:
	forks.clear()
	if is_instance_valid(control): optics.world.robotics.grapples.clear_input()
	owners.begin()
	var ui = optics.world.get_node_or_null("InteractionUI") if is_instance_valid(optics.world) else null
	if ui and ui.inventory and ui.inventory.construct_pilot==self: ui.inventory.hide_inventory()
	for hand in guns.values(): hand.release()
	if is_instance_valid(control):
		optics.world.vehicle_drive.clear_command(control)
		optics.world.vehicle_drive.set_parking_brake(control,true)
	control = null
	for grip in grips.values(): grip.disconnect_arm()
	guns.clear()
	grips.clear()
	_linked = false
	_arms.clear()
	_select(0)
	_keys.clear()
	move = Vector2.ZERO
	yaw = 0
	_leg = null
	_pose.clear()
	_leg_list.clear()
	engineering = false
	_pending_g = -1
	_rotating = false
	_notice_s = 0.
	_pull = 0.
	_stroke = 0.
	_climbing = false
	tool.clear()
	loadout.clear()
	boost = false
	crouch = false
	jump = false

func _axis(negative: int,positive: int) -> float:
	return float(_keys.has(positive))-float(_keys.has(negative))

func notify(message: String) -> void:
	_notice = message
	_notice_s = 2.

func look(relative: Vector2) -> bool:
	if engineering or not _selected: return false
	if tool.wrench.correct(relative): return true
	if _rotating and held and _selected.precision:
		_selected.rotate(relative)
		return true
	_selected.look(relative)
	return false

func scroll(steps: float) -> void:
	if not engineering and _selected: _selected.scroll(steps)

func _grab() -> void:
	_pending_g = -1
	if not _selected:
		notify("No working arm")
		return
	if equipped:
		notify("1 Stow · X Drop")
		return
	_selected.request(KEY_G,_precision)

func _release_all() -> void:
	loadout._cancel()
	tool.clear()
	for grip in grips.values(): grip.release()
	_pending_g = -1
	_pull = 0.
	_stroke = 0.
	_climbing = false

func _stop_slide() -> void:
	if Ability.moving(arm): OemLimbs.set_extension(arm,arm.get_meta(&"oem_rig").extension)

func _toggle() -> void:
	_stop_slide()
	forks.clear()
	optics.world.robotics.grapples.clear_input()
	optics.steering.cancel()
	loadout._cancel()
	tool.clear()
	_leg = null
	_pose.clear()
	engineering = not engineering
	optics.camera_relative = not engineering
	_pending_g = -1
	_rotating = false
	_linked = false
	_climbing = false
	_pull = 0.
	_stroke = 0.
	_keys.clear()
	move = Vector2.ZERO
	boost = false
	jump = false
	crouch = false
	for grip in grips.values():
		if not is_instance_valid(grip.held): grip.release()
		grip.aim_assist = false
	notify("Engineering · manual joints" if engineering else "Player · aim and hold G")

func authorized(machine: Dictionary) -> bool:
	return is_instance_valid(control) and machine.cluster==control and machine.controlled and machine.oem_powered \
		and machine.owner=="Remote pilot" and is_instance_valid(optics.selected) \
		and optics.selected.functional() and optics.selected in machine.members

# Idle arms draw no motor power. Check the next loaded tick before
# removing a gun from storage or disturbing a physical cargo grip.
func with_motor(machine: Dictionary,part: VehicleModule) -> Dictionary:
	var loaded := machine.duplicate()
	MachinePower.sample(loaded,1. / Engine.physics_ticks_per_second,part)
	return loaded

func _equip(item: FasteningTool) -> void:
	if not Ability.tool(arm):
		notify("Select a hand or technician collet first")
		return
	var machine: Dictionary = optics.world.machines.describe(control)
	if not authorized(machine):
		notify("Pilot link unavailable")
		return
	for grip in grips.values():
		if grip.held==item and grip!=_selected:
			notify("Select the carrying arm first")
			return
	var issue := "No free powered arm · release a grip first"
	var choices := _arms.duplicate()
	if Ability.family(arm)=="TA-1": choices.clear()
	if arm:
		choices.erase(arm)
		choices.push_front(arm)
	for part in choices:
		var grip: Grip = grips[part]
		if guns[part].item or (grip.active() and grip.held!=item): continue
		if _selected and _selected.held==item and grip!=_selected: continue
		issue = guns[part].equip(item,with_motor(machine,part))
		if not issue.is_empty(): continue
		grip.release("Equipped")
		_select(_arms.find(part))
		notify("Uni-Bolt equipped · RMB Sight · 1 Stow · X Drop")
		return
	notify(issue)

func _use() -> void:
	if _selected and _selected.held is FasteningTool:
		_equip(_selected.held)
		return
	var hit: Dictionary = optics.aim_hit(8.)
	if not hit.is_empty() and hit.collider is PhysicsBody3D:
		var member := FasteningSystem.logical_body(hit.collider,hit.shape)
		if member is FasteningTool:
			_equip(member)
			return
		if InteractionService.is_control(member):
			if _selected and not held: _selected.request(KEY_E)
			else: notify("Use an empty arm")
			return
		if member is InteractableObject and member.definition:
			var result := InteractionService.inspect_visible(member,optics.actor.knowledge)
			var label: String = result.information.name
			if hit.collider is RigidBody3D: label += " · %.2f kg" % hit.collider.mass
			notify(label+"\n"+String(result.information.description).left(160))
			_notice_s = 4.
			if not (member is VehicleModule and optics.world.robotics.latch(member)): return
		else:
			notify(member.name)
			return
	if not hit.is_empty() and _selected and not held: _selected.request(KEY_E)
	else: notify("Aim at a visible article")

func route(event: InputEvent) -> void:
	if event.is_echo(): return
	if not engineering and is_instance_valid(control):
		var was_active := forks.active
		# A drawn gun owns V for grade. Shift+V still enters the carriage.
		var grade: bool = equipped!=null and not forks.active and event is InputEventKey and not event.shift_pressed and KEY_V in [event.keycode,event.physical_keycode]
		if not grade and forks.route(event):
			if was_active and not forks.active: pause_input()
			elif not was_active and forks.active: _stop_slide()
			return
		if optics.world.robotics.grapples.route(self,event): return
		if Ability.route(self,event): return
	# Releasing R may arrive after a tool took ownership of mode input.
	if not event.is_pressed() and event.is_action("tool_mode_toggle"): _keys.erase(KEY_R)
	if not engineering and tool.route(event,self):
		if event.is_action("tool_mode_toggle"): _keys.erase(KEY_R)
		return
	if event.is_action("precision_rotate"):
		_rotating = event.is_pressed()
		return
	if not (event is InputEventKey or event is InputEventAction): return
	var key := Actions.binding(event)
	var shift: bool = (event is InputEventKey and event.shift_pressed) or _keys.has(KEY_SHIFT)
	if event.is_pressed():
		if key in [KEY_LEFT,KEY_RIGHT] and tool.wrench.operating(): return
		if event is InputEventKey and (event.ctrl_pressed or event.meta_pressed):
			if key==KEY_G and event.ctrl_pressed: _release_all()
			return
		if key==KEY_M:
			_toggle()
			return
		if key==KEY_P and engineering and not _leg_list.is_empty():
			for pair in PAIRS+EXTRA:
				for k in pair: _keys.erase(k)
			var index := _leg_list.find(_leg)+1
			_leg = _leg_list[index] if index<_leg_list.size() else null
			notify("Leg %d selected" % [index+1] if _leg else "Arm jog selected")
			return
		if key==KEY_T:
			_pending_g = -1
			var ui = optics.world.get_node("InteractionUI")
			ui.inventory.show_construct(self,ui.hud)
			return
		if key in [KEY_E,KEY_G,KEY_X] and loadout.working(arm):
			loadout._cancel("Socket reach cancelled")
		if key==KEY_X and equipped:
			tool.clear()
			var issue := gun.drop()
			notify(issue if issue else "Uni-Bolt released")
			return
		if key>=KEY_1 and key<=KEY_6:
			_pending_g = -1
			if key==KEY_1: loadout.stow()
			elif shift: loadout.shift(key-KEY_0)
			else: loadout.slot(Actions.digit(event))
			return
		_keys[key] = true
		match key:
			KEY_TAB:
				_pending_g = -1
				_rotating = false
				if _arms.size(): _select(_arms.find(arm)+1)
			KEY_SPACE:
				if not engineering and _has_support_grip(): _climbing = true
				elif _has_legs: jump = true
				elif _has_wheels:
					for drive_key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_Q,KEY_R,KEY_LEFT,KEY_RIGHT]:
						_keys.erase(drive_key)
					if optics.world.vehicle_drive.set_parking_brake(control,true):
						notify("Braking · move to release")
				else: notify("Jump needs legs or a supporting grip")
			KEY_ALT:
				if not _has_legs: notify("No crouching joints")
				elif not engineering: crouch = not crouch
			KEY_SHIFT:
				if engineering:
					for pair in PAIRS:
						if _keys.has(pair[0]) or _keys.has(pair[1]): _linked = true
			KEY_F,KEY_G,KEY_E:
				if engineering:
					if key==KEY_G and shift:
						_release_all()
						_linked = true
					elif _selected and not equipped: _selected.request(key)
				elif key==KEY_G:
					_precision = shift
					if held: _grab()
					else: _pending_g = Time.get_ticks_usec()
				elif key==KEY_E: _use()
			KEY_J,KEY_L,KEY_I,KEY_K,KEY_U,KEY_O,KEY_B:
				if engineering: _linked = shift
				elif key in [KEY_B,KEY_J] and held and _selected.precision: _selected.align(key)
	else:
		_keys.erase(key)
		if key==KEY_SHIFT: _linked = false
		if key==KEY_SPACE: _climbing = false
		if key==KEY_G and _pending_g>=0:
			if Actions.hold_ready(_pending_g): _grab()
			else:
				_pending_g = -1
				notify("Hold G to grab")
	move = Vector2(_axis(KEY_A,KEY_D),_axis(KEY_S,KEY_W)).limit_length()
	if engineering: crouch = _keys.has(KEY_ALT)
	boost = _keys.has(KEY_SHIFT) and not _linked and not _keys.has(KEY_G)

func _support(grip: Grip) -> bool:
	return is_instance_valid(grip.held) and Ability.general(grip.arm) and not grip.movable()

func _has_support_grip() -> bool:
	return grips.values().any(_support)

func _transfer(machine: Dictionary,delta: float) -> void:
	if engineering: return
	var available := 0.
	for grip: Grip in grips.values():
		if _support(grip): available += grip.limit_n
	if available<=0.:
		_climbing = false
		_pull = 0.
		_stroke = 0.
		return
	if not _climbing and _pull>0.: notify("Lowering · check contact before release")
	if _climbing:
		if available < machine.mass_kg*9.81: notify("Bracing · grips below full weight")
		else: notify("Pulling · release Space to lower")
	var previous := _pull
	_pull = move_toward(_pull,.6 if _climbing else 0.,delta)
	_stroke = (_pull-previous)/maxf(.0001,delta)

# M then P selects a physical leg. Deliberate bench posing overrides the
# automatic targets only while stationary. Drive or exit M to resume gait.
func leg_jog(scale: float,delta: float) -> void:
	if not engineering or not move.is_zero_approx() or yaw!=0. or jump or crouch:
		_pose.clear()
		_leg = null
		return
	if _leg:
		var rig: Dictionary = _leg.get_meta(&"oem_rig")
		var step := 38.*scale*delta
		var state: Dictionary = _pose.get(_leg,{"pitch":rig.angles.duplicate(),"extra":rig.get("leg_angles",Vector3.ZERO)})
		for i in 3:
			var index: int = rig.angles.size()-1 if i==2 else i
			var span := OemLimbs.limits(_leg.stage,false,index)
			state.pitch[index] = clampf(state.pitch[index]+step*_axis(PAIRS[i][0],PAIRS[i][1]),span.x,span.y)
			state.extra[i] += step*_axis(EXTRA[i][0],EXTRA[i][1])
		var stops := OemLimbs.leg_stops(rig.family)
		state.extra = state.extra.clamp(-stops,stops)
		_pose[_leg] = state
	for part in _pose:
		part.get_meta(&"oem_rig").targets = _pose[part].pitch.duplicate()
		OemLimbs.leg_angles(part,_pose[part].extra)

func _jog(part: VehicleModule) -> Vector3:
	if _leg: return Vector3.ZERO
	if not engineering:
		if grips.has(part) and _support(grips[part]):
			return Vector3(-.42,1.,-.65)*_stroke
		return Vector3.ZERO
	if part != arm and not (_linked and grips.has(part) and is_instance_valid(grips[part].held)):
		return Vector3.ZERO
	var drive := Vector3.ZERO
	for i in PAIRS.size():
		drive[i] = _axis(PAIRS[i][0],PAIRS[i][1])
	# A linked elbow stroke backs off the shoulder and wrist so the
	# jaws follow the rail while the elbows fold. Explicit jogs win.
	if _linked and drive.y != 0. and is_instance_valid(grips[part].held):
		if drive.x == 0.: drive.x = -.42*drive.y
		if drive.z == 0.: drive.z = -.65*drive.y
	return drive

func _extra(part: VehicleModule) -> Vector3:
	var axes := Vector3.ZERO
	if engineering and not _leg and part==arm:
		for i in EXTRA.size(): axes[i] = _axis(EXTRA[i][0],EXTRA[i][1])
	return axes

func working(part: VehicleModule = null) -> bool:
	if part == null: part = arm
	if not is_instance_valid(part): return false
	if part.module_kind==&"fork": return forks.working(part)
	if not grips.has(part): return false
	if optics.world.robotics.grapples.working(part) or Ability.moving(part): return true
	var hand: Gun = guns[part]
	return hand.returning() or is_instance_valid(hand.item) or grips[part].active() or loadout.working(part) \
		or not _extra(part).is_zero_approx() or not _jog(part).is_zero_approx()

func help_text() -> String:
	var travel := "WASD Move · Shift Boost · ←/→ Turn · C View · Shift+C Shoulder · Y Heading · Ctrl+1–0/Tab Optics · M Joints · Esc Exit"
	if engineering:
		var manual := "Engineering · Tab Arm · J/L I/K U/O Joints · Shift Link · Shift+G Clear"
		if Ability.jaw(arm): manual += " · F Aim · E Use · G Grip"
		elif Ability.family(arm)=="MA-1": manual += " · G Contact"
		return travel+"\n"+manual
	if forks.active:
		return "WASD Travel · Q/R Turn · C View · Y Heading · M Joints · Esc Exit\n"+forks.readout()
	var controls := "Tab Arm · T Inventory"
	match Ability.family(arm):
		"GA-1": controls += " · Aim at a visible anchor · Shift for paired commands"
		"TA-1": controls += " · E Couple · 1 Stow · 2–6 Draw · X Drop"
		"MA-1": controls += " · "+Ability.Keys.label(&"magnet_switch")+" Magnet on/off · Switch off before leaving"
		"PA-1","RA-1": controls += " · E Use · G Grab/release · Shift+G Precision"
		"": controls = "T Inventory"
		_: controls = "E Equip/use · G Grab/release · Shift+G Precision · Tab Arm · T Inventory · 1 Stow · 2–6 Draw · X Drop"
	if _has_legs: controls += " · Alt Crouch · Space Jump"
	if _has_support_grip(): controls += " · Space Pull"
	elif _has_wheels and not _has_legs: controls += " · Space Park"
	return travel+"\n"+controls

func readout() -> String:
	var text := status
	if _selected:
		text = "Arm %d/%d · %s" % [_arms.find(arm)+1,_arms.size(),"Uni-Bolt · 1 Stow · X Drop" if equipped else Ability.hint(self,_selected)]
		for i in _arms.size():
			var other: Grip = grips[_arms[i]]
			if other != _selected and guns[_arms[i]].item: text += " · #%d Uni-Bolt" % [i+1]
			elif other != _selected and other.active():
				text += " · #%d %s" % [i+1, "%.0f N" % other.load_n if other.held else "reach"]
	if forks.available() and not forks.active:
		var modifier := "Shift+" if equipped and not forks.active and Ability.Keys.key_for(&"fork_mode")==KEY_V else ""
		text += "\n"+modifier+forks.readout()
	text += " · %.0f W" % _draw_w
	if _supply < .999: text += " · Limited %.0f%%" % (100. * _supply)
	if _has_legs:
		text += "\n"+optics.world.robotics.gait.status
		if optics.precision_walk: text += " · Precision walk (Shift+Y)"
	var detail := "7/8 Shoulder swing · 9/0 Wrist swing · -/= Roll" if engineering else tool.readout(self)
	if engineering and _has_legs:
		detail = "P Cycle legs · "+detail if not _leg else "Leg %d · P Next · J/L Hip · I/K Knee · U/O Ankle · 7/8 Roll · 9/0 Yaw · -/= Ankle roll" % [_leg_list.find(_leg)+1]
	if not detail.is_empty(): text += "\n"+detail
	var steer = optics.steering
	if not steer.reason.is_empty() or absf(steer.command)>.001:
		text += "\n%s · heading %+.1f° %s" % [steer.label(),rad_to_deg(steer.residual),steer.reason]
	if _notice_s>0.: text += "\n"+_notice
	return text

func tick(machine: Dictionary,scale: float,delta: float) -> void:
	if not authorized(machine):
		optics.finish()
		return
	_draw_w = machine.oem_w
	_supply = scale
	_notice_s -= delta
	if tool.wrench.operating():
		_keys.erase(KEY_LEFT)
		_keys.erase(KEY_RIGHT)
	yaw = clampf(_axis(KEY_Q,KEY_R)+_axis(KEY_LEFT,KEY_RIGHT),-1.,1.)
	_refresh(machine)
	if _pending_g>=0 and Actions.hold_ready(_pending_g): _grab()
	owners.begin()
	if loadout.working(arm) and (engineering or _climbing):
		loadout._cancel("Mount reach interrupted")
	loadout.tick(machine,delta)
	_transfer(machine,delta)
	for part in _arms:
		var grip: Grip = grips[part]
		var issue: String = guns[part].tick(machine,scale,delta)
		if issue:
			if part==arm: tool.clear()
			notify(issue)
		var axes := _extra(part)
		var jog := _jog(part)
		var palm: Node3D = part.get_meta(&"oem_rig").datum
		owners.request(part,&"idle",palm.global_position)
		if grip.active() and is_instance_valid(grip._aim_body):
			owners.request(part,&"reach",grip._aim_body.to_global(grip._aim_point))
		if is_instance_valid(grip.held) and not loadout.working(part):
			owners.request(part,&"climb" if _support(grip) else &"grip",grip.held.to_global(grip._anchor))
		if guns[part].item:
			owners.request(part,&"equipment",guns[part].grip_pose().origin)
		if engineering and (not axes.is_zero_approx() or not jog.is_zero_approx()):
			owners.request(part,&"manual",palm.global_position)
		var action := owners.owner(part)
		if action==&"manual" and not axes.is_zero_approx():
			OemLimbs.extra(part,axes,delta*scale)
		# During insertion retain the spring constraint without writing a
		# second reach target over the mounted storage controller.
		if action==&"draw":
			if is_instance_valid(grip.held): grip.tick(machine,scale,delta,Vector3.ZERO,false)
		elif action!=&"equipment":
			grip.tick(machine,scale,delta,jog,part==arm)
	# Never carry a queued trigger across a socket handoff.
	if loadout._socket or owners.owner(arm)==&"draw": tool.clear()
	else: tool.tick(self,machine,delta)
