extends RefCounted
## Input ownership stays with the pilot. Only the physical lock survives it.
const Actions := preload("res://scripts/robotics/oem_actions.gd")
const Fork := preload("res://scripts/robotics/fork.gd")
const MOTORS := [&"fork_raise",&"fork_lower",&"fork_tilt_up",&"fork_tilt_down",&"fork_narrow",&"fork_widen"]
var active := false
var _tines: Array[VehicleModule] = []
var _keys := {}
var _index := 0
var paired := false
var _hint := ""

func available() -> bool:
	return not _tines.is_empty()

func _stop() -> void:
	_keys.clear()
	for part in _tines:
		if is_instance_valid(part): part.get_meta(&"oem_rig").input = Vector3.ZERO

func clear() -> void:
	_stop()
	_tines.clear()
	active = false
	paired = false
	_index = 0
	_hint = ""

func refresh(machine: Dictionary) -> void:
	var parts: Array[VehicleModule] = []
	for part: VehicleModule in machine.roles.get(&"fork",[]):
		if part.fastened and part.functional() and not part.is_queued_for_deletion(): parts.append(part)
	parts.sort_custom(func(a,b): return a.handedness<b.handedness if a.handedness!=b.handedness else a.name<b.name)
	if parts!=_tines:
		clear()
		_tines = parts
		paired = compatible(parts)
	if not active: return
	if paired and not compatible(parts):
		_stop()
		paired = false
		_hint = "Pair stopped · align"
	_command()

static func compatible(parts: Array) -> bool:
	if parts.size()!=2: return false
	var a: VehicleModule = parts[0]
	var b: VehicleModule = parts[1]
	if a.handedness!=-1 or b.handedness!=1 or a.assembly_root()!=b.assembly_root(): return false
	var from_left := a.to_local(b.global_position)
	if from_left.x<.32 or from_left.x>.66 or absf(from_left.y)>.005 or absf(from_left.z)>.008: return false
	if a.global_basis.x.dot(b.global_basis.x)<.9999 or a.global_basis.z.dot(b.global_basis.z)<.9999: return false
	if a.get_meta(&"oem_rig").locked != b.get_meta(&"oem_rig").locked: return false
	var left := Fork.position(a)
	var right := Fork.position(b)
	for p in [left,right]:
		if absf(p.x)>Fork.RANGE+.002 or p.y<-.002 or p.y>Fork.STROKE+.002 or absf(p.z)>Fork.TILT+.01: return false
	return absf(left.x+right.x)<.009 and absf(left.y-right.y)<.009 and absf(left.z-right.z)<.012

func route(event: InputEvent) -> bool:
	if not available() or event.is_echo(): return false
	if event is InputEventKey and (event.ctrl_pressed or event.alt_pressed or event.meta_pressed) and event.pressed: return false
	var down := event.is_pressed()
	if Actions.matches(event,&"fork_mode"):
		if down:
			_stop()
			active = not active
			paired = compatible(_tines)
			_hint = ""
		return true
	if not active: return false
	if Actions.matches(event,&"fork_select"):
		if down:
			_stop()
			if paired:
				paired = false
				_index = 0
			else:
				_index = (_index+1)%_tines.size()
				paired = _index==0 and compatible(_tines)
			_hint = "Align both tines" if _index==0 and _tines.size()==2 and not paired else ""
		return true
	if Actions.matches(event,&"fork_lock"):
		if down:
			_stop()
			for part in _tines if paired else [_tines[_index]]:
				var rig: Dictionary = part.get_meta(&"oem_rig")
				rig.locked = not rig.locked
		return true
	for action in MOTORS+[&"fork_fine"]:
		if Actions.matches(event,action):
			if down: _keys[action] = true
			else: _keys.erase(action)
			_command()
			return true
	return false

func _axis(plus: StringName,minus: StringName) -> float:
	return float(_keys.has(plus))-float(_keys.has(minus))

func _command() -> void:
	var input := Vector3(_axis(&"fork_widen",&"fork_narrow"),_axis(&"fork_raise",&"fork_lower"),_axis(&"fork_tilt_up",&"fork_tilt_down"))
	if _keys.has(&"fork_fine"): input *= .2
	# Run matched velocity commands. Stop both when their measured
	# travel diverges. A blocked actuator never accumulates a target.
	for part in _tines if paired else [_tines[_index]]:
		var rig: Dictionary = part.get_meta(&"oem_rig")
		rig.input = Vector3.ZERO if rig.locked else input*Vector3(part.handedness,1,1)

func working(body: VehicleModule) -> bool:
	if not active or body not in _tines or not body.functional(): return false
	var rig: Dictionary = body.get_meta(&"oem_rig")
	return not rig.locked and not rig.input.is_zero_approx()

func travel(drive: VehicleDrive,cluster: VehicleModule,move: Vector2,turn: float) -> void:
	var creep := .25 if _keys.has(&"fork_fine") else 1.
	drive.command(cluster,move*(.6*creep/VehicleDrive.MAX_SPEED),turn*.4*creep,move.is_zero_approx() and is_zero_approx(turn))

func readout() -> String:
	if not available(): return ""
	if not active: return "%s Fork controls · FL-3 × %d" % [Actions.label(&"fork_mode"),_tines.size()]
	var label := "Pair" if paired else ("Left" if _tines[_index].handedness<0 else "Right")
	var text := label+" · "+Fork.inspect_tine(_tines[_index])
	if _hint: text += " · "+_hint
	return text+"\n%s/%s Lift · %s/%s Tilt · %s/%s Width · %s Fine · %s Lock · %s Select · %s Exit" % [
		Actions.label(&"fork_raise"),Actions.label(&"fork_lower"),Actions.label(&"fork_tilt_up"),Actions.label(&"fork_tilt_down"),
		Actions.label(&"fork_narrow"),Actions.label(&"fork_widen"),Actions.label(&"fork_fine"),Actions.label(&"fork_lock"),
		Actions.label(&"fork_select"),Actions.label(&"fork_mode")]
