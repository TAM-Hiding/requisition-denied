extends RefCounted
## GA-1. Each cartridge owns its line. The pilot only owns live commands.
const Line := preload("res://scripts/robotics/grapple_line.gd")
const Keys := preload("res://scripts/robotics/oem_actions.gd")
const ACTIONS := [&"grapple_fire",&"grapple_in",&"grapple_out",&"grapple_brake",&"grapple_release",&"grapple_cut"]
const STATE := &"grapple_state"
var world: Node
var graph: FasteningSystem
var lines := {}
var _shots := {}
var _pending := {}

func configure(facility: Node) -> void:
	world = facility
	graph = world.fastening

func clear_input() -> void:
	_shots.clear()
	for line: Line in lines.values(): line.brake()

func working(part: VehicleModule) -> bool:
	return _shots.has(part) or (lines.has(part) and lines[part].motor != 0)

func _present(part: VehicleModule) -> bool:
	return graph.usable_body(part) and part.functional() and part.fastened and part.state==InteractableObject.State.WORLD \
		and is_instance_valid(part.get_meta(&"oem_rig",{}).get("fairlead"))

func route(pilot: OemPilot,event: InputEvent) -> bool:
	var part := pilot.arm
	if event is InputEventKey and (event.ctrl_pressed or event.meta_pressed): return false
	if not is_instance_valid(part) or not _present(part) or pilot.engineering: return false
	for action: StringName in ACTIONS:
		if not Keys.matches(event,action): continue
		if not event.is_pressed() or event.is_echo(): return true
		if action==&"grapple_cut":
			_detach(part,"GA-1 · emergency disconnect")
		elif not lines.has(part):
			if action==&"grapple_fire":
				# Reserve the launcher's draw in the next shared power tick.
				_shots[part] = pilot.optics.aim_hit(Line.LIMIT_M+1.)
			else: pilot.notify("GA-1 · aim and press "+Keys.label(&"grapple_fire"))
		elif action==&"grapple_fire":
			pilot.notify("GA-1 · release this anchor first")
		else:
			var group := [part]
			if event is InputEventKey and event.shift_pressed:
				for peer in world.machines.members_of(part):
					if peer!=part and lines.has(peer): group.append(peer)
			for selected in group:
				var line: Line = lines[selected]
				match action:
					&"grapple_brake": line.brake()
					&"grapple_release":
						line.unloading = true
						line.motor = 1
					_:
						var direction := -1 if action==&"grapple_in" else 1
						line.unloading = false
						line.motor = 0 if group.size()==1 and line.motor==direction else direction
		return true
	return false

func readout(part: VehicleModule) -> String:
	if not lines.has(part):
		return "GA-1 · %s Fire · 8 m · 2.2 kN" % Keys.label(&"grapple_fire")
	var line: Line = lines[part]
	var mode := "Brake"
	if line.motor != 0: mode = "In" if line.motor<0 else "Out"
	elif line.slipping: mode = "OVERLOAD"
	elif line.tension < .1: mode = "Slack"
	if line.unloading: mode = "Unloading"
	return "GA-1 · %s %.2f m %.0f N · %s/%s In/out · %s Brake · %s Release · %s Cut · Shift pair" % [
		mode,line.paid,line.tension,Keys.label(&"grapple_in"),Keys.label(&"grapple_out"),
		Keys.label(&"grapple_brake"),Keys.label(&"grapple_release"),Keys.label(&"grapple_cut")]

static func capture(part: VehicleModule) -> Dictionary:
	return part.get_meta(STATE,{}).duplicate()

static func valid(state: Dictionary) -> bool:
	return state.size()==4 and state.get("upper") is bool and state.get("target") is String and not state.target.is_empty() and state.target.length()<=300 \
		and WorldEntitySchema.valid_vec(state.get("point")) and WorldPersistence.number(state.get("paid"),Line.STOP_M,Line.LIMIT_M)

func restore(part: VehicleModule,state: Dictionary) -> void:
	if valid(state): _pending[part] = state

func _attach(part: VehicleModule,target: PhysicsBody3D,point: Vector3,paid: float,upper: bool) -> void:
	var line := Line.new()
	line.paid = paid
	line.target = target
	line.local = point
	line.upper = upper
	lines[part] = line
	part.set_meta(STATE,{"target":WorldEntities.id_for(target),"point":[point.x,point.y,point.z],"paid":paid,"upper":upper})

func _detach(part: VehicleModule,reason: String) -> void:
	_shots.erase(part)
	if lines.has(part):
		lines[part].detach()
		lines.erase(part)
	if is_instance_valid(part):
		part.remove_meta(STATE)
		if world.optics.pilot.arm==part: world.optics.pilot.notify(reason)

func _allowed(target: PhysicsBody3D) -> bool:
	if not graph.usable_body(target) or WorldEntities.id_for(target).is_empty(): return false
	if target is StaticBody3D:
		return target.has_meta(&"grapple_beam") or WorldFixedAnchors.known(WorldEntities.id_for(target))
	if not target is InteractableObject or target.state!=InteractableObject.State.WORLD: return false
	var root := graph.physics_root(target)
	return root is StaticBody3D or (root is RigidBody3D and not root.freeze)

func _eye(part: VehicleModule,upper: bool) -> Vector3:
	var rig: Dictionary = part.get_meta(&"oem_rig")
	if upper: return rig.hoist.global_position
	return rig.fairlead.global_position

func _fire(part: VehicleModule,hit: Dictionary) -> String:
	if hit.is_empty() or not graph.usable_body(hit.collider): return "No visible anchor"
	var target := FasteningSystem.logical_body(hit.collider,hit.shape)
	if not _allowed(target) or target in graph.articulated_members(part): return "Aim at independent solid stock or structure"
	var rig: Dictionary = part.get_meta(&"oem_rig")
	var rise: Vector3 = rig.hoist.global_basis.x*rig.hand
	var upper := rise.dot(_eye(part,true).direction_to(hit.position))>.5
	var distance := _eye(part,upper).distance_to(hit.position)
	if distance > Line.LIMIT_M or distance < Line.STOP_M: return "Outside 0.23–8 m cable travel"
	_attach(part,target,target.to_local(hit.position),distance,upper)
	return ""

func _watts(part: VehicleModule) -> float:
	var pilot: OemPilot = world.optics.pilot
	if not graph.usable_body(pilot.control): return 0.
	var bank: Dictionary = world.machines.describe(pilot.control)
	if part not in bank.members or not pilot.authorized(bank): return 0.
	return part.power_w*bank.oem_scale

func tick(delta: float) -> void:
	if lines.is_empty() and _shots.is_empty() and _pending.is_empty(): return
	# Resolve only once graph roots, collision shapes and authored stock
	# are live. A save cannot replay a winch command or inject a load.
	for part in _pending:
		if not is_instance_valid(part) or not _present(part): continue
		var state: Dictionary = _pending[part]
		var target := WorldEntities.resolve(world,state.target) as PhysicsBody3D
		if not _allowed(target): continue
		var point := WorldEntities.vector(state.point)
		if _eye(part,state.upper).distance_to(target.to_global(point))<=state.paid+Line.SLIP_M:
			_attach(part,target,point,state.paid,state.upper)
	_pending.clear()
	for part in _shots:
		if not is_instance_valid(part) or not _present(part): continue
		var issue := "GA-1 · launcher needs 500 W"
		if _watts(part)>=500.: issue = _fire(part,_shots[part])
		if issue: world.optics.pilot.notify(issue)
	_shots.clear()
	for part in lines.keys():
		var line: Line = lines[part]
		if not is_instance_valid(part):
			line.detach()
			lines.erase(part)
			continue
		var issue := _step(part,line,delta)
		if issue: _detach(part,issue)

func _step(part: VehicleModule,line: Line,dt: float) -> String:
	if not _present(part) or not is_instance_valid(line.target) or not _allowed(line.target): return "GA-1 · connection lost"
	var a := graph.physics_root(part)
	var b := graph.physics_root(line.target)
	if a==b or line.target in graph.articulated_members(part): return "GA-1 · common support"
	var from := _eye(part,line.upper)
	var to := line.target.to_global(line.local)
	# Test to the *original* point, not a closer hit on the same shape.
	# Recheck every physics step, before any drum motion or impulse.
	var hit := graph.cast(from,to+from.direction_to(to)*.012,[],false,1|2|16)
	if hit.is_empty() or FasteningSystem.logical_body(hit.collider,hit.shape)!=line.target or hit.position.distance_to(to)>.005:
		return "GA-1 · snag / obscured anchor · disconnected"
	var watts := _watts(part) if line.motor!=0 else 0.
	if watts<=0.: line.brake()
	var releasing := line.unloading
	if not line.solve(a,b,from,to,watts,dt): return "GA-1 · end of travel · disconnected"
	if releasing and line.tension < 1. and line.paid - from.distance_to(to) > .06: return "GA-1 · released"
	part.get_meta(STATE).paid = line.paid
	if DisplayServer.get_name()!="headless":
		var slack := maxf(0.,line.paid-from.distance_to(to))
		var drop := minf(.5,sqrt(slack*from.distance_to(to)*.25))
		if drop>.001:
			var sag := from.lerp(to,.5)+Vector3.DOWN*drop
			if graph.cast(from,sag).size() or graph.cast(sag,to).size(): drop = 0.
		line.display(part,from,to,drop)
	return ""
