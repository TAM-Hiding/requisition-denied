extends RefCounted
## Local InputMap actions for installed controllers. The bench writes this
## user preference independently of the serialized mechanical world.
const FILE := "user://oem_controls.cfg"
const DEFAULTS := {
	&"fork_mode":KEY_V, &"fork_raise":KEY_I, &"fork_lower":KEY_K,
	&"fork_tilt_up":KEY_J, &"fork_tilt_down":KEY_L, &"fork_narrow":KEY_U,
	&"fork_widen":KEY_O, &"fork_fine":KEY_SHIFT, &"fork_lock":KEY_E, &"fork_select":KEY_TAB,
	&"grapple_fire":KEY_G, &"grapple_in":KEY_I, &"grapple_out":KEY_K,
	&"grapple_brake":KEY_E, &"grapple_release":KEY_X, &"grapple_cut":KEY_F,
	&"reach_extend":KEY_I, &"reach_retract":KEY_K, &"magnet_switch":KEY_G
}
const RESERVED := [KEY_ESCAPE,KEY_M,KEY_C,KEY_Y,KEY_Z,KEY_CTRL,KEY_META,KEY_ALT,KEY_W,KEY_S,KEY_A,KEY_D,KEY_T,KEY_Q,KEY_R,KEY_SPACE,KEY_LEFT,KEY_RIGHT]
static func install() -> void:
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(FILE): cfg.load(FILE)
	for action in DEFAULTS:
		if InputMap.has_action(action): continue
		InputMap.add_action(action)
		assign(action,int(cfg.get_value("keys",action,DEFAULTS[action])))

static func assign(action: StringName,key: int) -> void:
	var press := InputEventKey.new()
	press.physical_keycode = key
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action,press)

static func matches(event: InputEvent,action: StringName) -> bool:
	if not InputMap.has_action(action): return false
	if event.is_action(action): return true
	if not event is InputEventKey: return false
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	for binding in InputMap.action_get_events(action):
		if binding is InputEventKey and key!=KEY_NONE and binding.physical_keycode==key: return true
	return false

static func key_for(action: StringName) -> int:
	if InputMap.has_action(action):
		for binding in InputMap.action_get_events(action):
			if binding is InputEventKey: return binding.physical_keycode
	return DEFAULTS[action]

static func label(action: StringName) -> String:
	return OS.get_keycode_string(key_for(action))

static func change(action: StringName,key: int) -> String:
	if not DEFAULTS.has(action) or key in RESERVED or key==KEY_NONE: return "Reserved key"
	if key==KEY_TAB and action!=&"fork_select": return "Tab selects the next arm"
	if key==KEY_SHIFT and action!=&"fork_fine": return "Shift controls fine travel or both winches"
	var group := String(action).get_slice("_",0)
	for other in DEFAULTS:
		if other==action or key_for(other)!=key: continue
		if String(other).get_slice("_",0)==group or &"fork_mode" in [action,other]:
			return "Already assigned to "+String(other).capitalize()
	var cfg := ConfigFile.new()
	for other in DEFAULTS: cfg.set_value("keys",other,key if other==action else key_for(other))
	if cfg.save(FILE)!=OK: return "Could not store control bindings"
	assign(action,key)
	return ""
