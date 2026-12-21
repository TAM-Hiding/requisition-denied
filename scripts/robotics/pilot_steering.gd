extends RefCounted
## Only a turn request. The existing drive and stance controllers are
## responsible for supplying torque, checking contacts and paying for it.
enum { INDEPENDENT, FOLLOW, LOCKED }
const ENTER := deg_to_rad(30.)
const EXIT := deg_to_rad(8.)
const ACTION := &"pilot_steering"
const MODES := ["Independent","Follow","Locked"]
var mode := INDEPENDENT
var residual := 0. # right-positive, radians
var command := 0.
var reason := ""
var _pending := 0.
var _mouse_rate := 0.
var _turning := false
var _coast := 0.
var _forward := Vector3.ZERO
var _sight := Vector3.ZERO
var _stalled := 0.
var _quarters := 0
var _resume := false

static func bind_key(key: Key) -> void:
	var binding := InputEventKey.new()
	binding.physical_keycode = key
	InputMap.action_erase_events(ACTION)
	InputMap.action_add_event(ACTION,binding)

func is_locked() -> bool:
	return mode==LOCKED

func label() -> String:
	return MODES[mode]

func begin(machine: Dictionary) -> void:
	cancel()
	_quarters = machine.cluster.forward_quarters
	mode = machine.cluster.pilot_steering
	if mode<0:
		mode = LOCKED if machine.wheels.is_empty() and _walker(machine) else INDEPENDENT

func reset(pilot: OemPilot) -> void:
	pilot.control.pilot_steering = -1
	begin(pilot.optics.world.machines.describe(pilot.control))
	pilot.notify("Default steering · "+label())

func cycle(pilot: OemPilot) -> void:
	cancel()
	mode = (mode+1)%MODES.size()
	pilot.control.pilot_steering = mode
	pilot.notify("Head steering · "+label())

func cancel() -> void:
	command = 0.
	residual = 0.
	_pending = 0.
	_mouse_rate = 0.
	_turning = false
	_coast = 0.
	_forward = Vector3.ZERO
	_sight = Vector3.ZERO
	_stalled = 0.
	reason = ""
	_resume = false

func _walker(machine: Dictionary) -> bool:
	var count := 0
	var capacity := 0.
	for leg: VehicleModule in machine.roles.get(&"leg",[]):
		if leg.functional() and leg.global_basis.y.y < -.65:
			count += 1
			capacity += leg.rated_capacity_kg
	return count>=2 and capacity>=machine.mass_kg and not machine.root.freeze

func look(view: OemOptics,motion: Vector2) -> void:
	if mode==INDEPENDENT or view.pilot.steering_constrained(): return
	# At selection the current optical direction (including flange and
	# previous pan) is neutral. A rear optic must not demand a 180° turn.
	# Track only horizontal mouse input, never local pitch or chase orbit.
	var yaw := motion.x
	var direction := signf(view.selected.global_basis.y.y)
	if _resume and mode==FOLLOW:
		# Returning from one side of the bench to the other passes the
		# optical centre. Count that as a glance if both ends are inside
		# the free arc. A wide pre-existing pose remains neutral.
		var prior := wrapf(-view._yaw_target-yaw,-PI,PI)
		if absf(prior)<ENTER: residual = prior*direction
		_resume = false
	_pending += yaw*direction
	# Reproject the previous world target *before* adding the next input
	# delta. Rebuilding it from last tick's local pan would add the frame's
	# spin to the mouse motion during a continuous drag.
	if not _sight.is_zero_approx():
		var mount := view.selected.global_basis.orthonormalized()
		var local := mount.inverse()*_sight
		var pan := atan2(-local.x,-local.z)-yaw
		var tilt := clampf(asin(clampf(local.y,-1.,1.))-motion.y,-view.PITCH,view.PITCH)
		_sight = mount*Basis(Vector3.UP,pan)*Basis(Vector3.RIGHT,tilt)*Vector3.FORWARD

func _blocked(view: OemOptics,machine: Dictionary) -> String:
	if absf(view.selected.global_basis.y.y)<.5: return "Pan axis tilted"
	if machine.root.freeze or machine.oem_scale<=0.: return "Frame unavailable"
	if not machine.wheels.is_empty():
		if machine.cluster.parking_brake or view.world.vehicle_drive.parking_requested(machine.cluster):
			return "Parked · drive first"
		if machine.wheels.size()>=2: return ""
	if not _walker(machine): return "Need wheels or two rated legs"
	return ""

func update(view: OemOptics,machine: Dictionary,delta: float) -> void:
	if mode==INDEPENDENT or view.external or _quarters!=machine.cluster.forward_quarters:
		_quarters = machine.cluster.forward_quarters
		cancel()
		return
	if view.pilot.steering_constrained():
		cancel()
		_resume = true
		return
	var forward: Vector3 = machine.forward.slide(Vector3.UP).normalized()
	if forward.is_zero_approx():
		cancel()
		reason = "No level heading"
		return
	var change := 0. if _forward.is_zero_approx() else -_forward.signed_angle_to(forward,Vector3.UP)
	_forward = forward
	if _turning or _coast>0.:
		residual -= change
	var fresh := not is_zero_approx(_pending)
	var direct: bool = is_locked() and machine.wheels.is_empty() and not view.precision_walk
	# Actual mouse velocity helps track a continuous drag while the frame
	# is still accelerating. Decay it on release, never queue a turn.
	var rate := clampf(_pending / delta,-4.,4.) if delta>0. else 0.
	_mouse_rate = lerpf(_mouse_rate,rate,minf(1.,delta*30.))
	residual = wrapf(residual+_pending,-PI,PI)
	if is_equal_approx(absf(residual),PI) and _pending>0.: residual = PI
	_pending = 0.
	if fresh:
		reason = ""
		_turning = _turning or absf(residual) >= (ENTER if mode==FOLLOW else .002)
	# Reacquire a coasting frame only outside the settling band, so the
	# feedback loop cannot chatter against static friction at rest.
	if direct and _coast>0. and absf(residual)>.012: _turning = true
	if _turning:
		reason = _blocked(view,machine)
		if not reason.is_empty():
			_turning = false
			command = 0.
			_coast = 0.
			_sight = Vector3.ZERO
			return
		var tolerance := EXIT if mode==FOLLOW else .002
		if direct and not fresh: tolerance = .005
		_turning = absf(residual)>tolerance
		_coast = .6
	if not _turning and _coast<=0.:
		_sight = Vector3.ZERO
		return
	# Aim at one world direction during the turn and braking interval.
	# The existing azimuth/elevation servos still enforce their own stops.
	var mount := view.selected.global_basis.orthonormalized()
	if _sight.is_zero_approx():
		_sight = mount*Basis(Vector3.UP,view._yaw_target)*Basis(Vector3.RIGHT,view._pitch_target)*Vector3.FORWARD
	var local := mount.inverse()*_sight
	view._yaw_target = atan2(-local.x,-local.z)
	view._pitch_target = clampf(asin(clampf(local.y,-1.,1.)),-view.PITCH,view.PITCH)
	var goal := clampf(residual*2.5,-.85,.85) if _turning else 0.
	if direct:
		# Feed the measured heading error and spin into the normal feet.
		# Saturation leaves acceleration and traction limits to the gait.
		var spin: float = -machine.root.angular_velocity.y
		command = clampf(4.*residual+(_mouse_rate*1.45-spin)*.25,-1.,1.) if _turning else 0.
	else:
		command = move_toward(command,goal,3.*delta)
	_coast = maxf(0.,_coast-delta)
	if absf(command)>.005 and signf(command)*change < delta*minf(.012,absf(command)*.15):
		_stalled += delta
	else:
		_stalled = 0.
	if _stalled>.45:
		reason = "Turn blocked"
		if _stalled>1.25:
			cancel()
			reason = "Turn cancelled · look again"
