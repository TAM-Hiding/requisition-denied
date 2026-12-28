extends RefCounted
## Pair physical controls with the remote that received their press.
## InputMap state is global even when the viewport consumes the event.
# An outgoing world can retire after another remote has taken control.
# Keep only a weak claim on the single process-wide input stream.
static var _owner: WeakRef
var keys := {}
var buttons := {}
var _exit_keys := {}
var _exit_buttons := {}

func begin_input() -> void:
	_owner = weakref(self)
	keys.clear()
	buttons.clear()
	_remember_depressed_inputs()
	_release_actions()

func end_input(retiring_world: Node = null) -> void:
	if _owner and _owner.get_ref() == self:
		_owner = null
		if retiring_world == null:
			_release_actions()
		else:
			# A new local operator may already be current without a remote.
			var current := retiring_world.get_tree().current_scene
			if current == null or current == retiring_world or current.is_ancestor_of(retiring_world):
				_release_pilot_actions()
	_exit_keys.merge(keys,true)
	_exit_buttons.merge(buttons,true)
	keys.clear()
	buttons.clear()

# A world teardown must not reset arbitrary actions in the next menu.
# Synthetic motion (Input.action_press) sends no event to capture().
# Other controls must match a physical press routed to this session.
func _release_pilot_actions() -> void:
	for action in InputMap.get_actions():
		if not Input.is_action_pressed(action): continue
		if action in [&"move_forward", &"move_back", &"move_left", &"move_right",
				&"locomotion_sprint", &"locomotion_jump", &"locomotion_posture"]:
			Input.action_release(action)
			continue
		for binding in InputMap.action_get_events(action):
			if (binding is InputEventKey and keys.has(_key(binding))) or \
					(binding is InputEventMouseButton and buttons.has(binding.button_index)):
				Input.action_release(action)
				break

func capture(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		if event.pressed: keys[_key(event)] = true
		else: keys.erase(_key(event))
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
		if event.pressed: buttons[event.button_index] = true
		else: buttons.erase(event.button_index)

# A key can remain physically held while its Otis action is released at
# entry. Consume its eventual release even if Esc ends this session first.
func _remember_depressed_inputs() -> void:
	for action in InputMap.get_actions():
		if not Input.is_action_pressed(action):
			continue
		for binding in InputMap.action_get_events(action):
			if binding is InputEventKey:
				var key := _key(binding)
				if Input.is_physical_key_pressed(key):
					_exit_keys[key] = true
			elif binding is InputEventMouseButton and Input.is_mouse_button_pressed(binding.button_index):
				_exit_buttons[binding.button_index] = true

func _release_actions() -> void:
	for action in InputMap.get_actions():
		if Input.is_action_pressed(action):
			Input.action_release(action)

func _key(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode

# A release or OS key repeat from a finished remote session still belongs to
# that session. A new physical press always belongs to the current operator.
func consume_pilot_release(event: InputEvent) -> bool:
	var held: Dictionary
	var code: int
	if event is InputEventKey:
		held = _exit_keys
		code = _key(event)
	elif event is InputEventMouseButton:
		held = _exit_buttons
		code = event.button_index
	else:
		return false
	if not held.has(code):
		return false
	if event.is_echo():
		for action in InputMap.get_actions():
			if event.is_action(action):
				Input.action_release(action)
		return true
	held.erase(code)
	return not event.is_pressed()
