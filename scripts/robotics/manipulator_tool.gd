extends RefCounted
## Command ownership belongs to one jaw for a single physical session.
## Do physics queries on tick, and cancel queued input on stow or switch.
const SURFACE_TOLERANCE := .010
var aiming := false
var _blend := 0.
var _target := {}
var _lost_seconds := 0.
var wrench := preload("res://scripts/robotics/manipulator_wrench.gd").new()
var _device: PhysicsBody3D
var _arm: VehicleModule
var _queue: Array[FasteningTool.Command] = []
var _hint := ""

func clear() -> void:
	if is_instance_valid(_device) and _device is FasteningTool:
		_device.update_removal(0.,false)
	wrench.reset()
	_device = null
	_arm = null
	_queue.clear()
	aiming = false
	_blend = 0.
	_target = {}
	_lost_seconds = 0.
	_hint = ""

func _select(pilot: OemPilot) -> void:
	if not is_same(_device,pilot.held) or not is_same(_arm,pilot.arm):
		clear()
		_device = pilot.held
		_arm = pilot.arm

func route(event: InputEvent,pilot: OemPilot) -> bool:
	_select(pilot)
	if is_wrench(_device): return wrench.route(event)
	if not _device is FasteningTool or pilot.equipped != _device: return false
	var action := FasteningTool.command(event)
	if action == FasteningTool.Command.NONE: return false
	_queue.append(action)
	return true

func _aim(pressed: bool) -> void:
	aiming = pressed

func _supply(tool: FasteningTool,pilot,machine: Dictionary) -> void:
	var rack: Node = pilot.loadout.rack(pilot,machine)
	if is_instance_valid(rack): rack.withdraw(tool)

func tick(pilot,machine: Dictionary,delta: float) -> void:
	if pilot.engineering: return
	_select(pilot)
	if is_wrench(_device): wrench.tick(pilot,_device,delta)
	if not _device is FasteningTool: return
	var tool := _device as FasteningTool
	if pilot.equipped != tool:
		clear()
		return
	tool.update_removal(delta,true)
	var excluded: Array[RID] = [tool.get_rid()]
	_target = pilot.optics.aim_hit(8.,excluded)
	for action in _queue:
		var result := tool.operate(action,_trigger.bind(tool,pilot,machine),_aim,_supply.bind(pilot,machine))
		if not result.is_empty(): pilot.notify(result)
	_queue.clear()
	_blend = FasteningTool.sight_blend(_blend,aiming,delta)
	# A new fastener can briefly replace the solver body under the
	# crosshair. Hold joint setpoints during the gap, never a stale shot.
	_lost_seconds = _lost_seconds+delta if _target.is_empty() else 0.
	if _lost_seconds == 0. or _lost_seconds > .2: _track(machine,pilot.gun.seat)
	_hint = _check(tool,pilot,machine)
	if _hint.is_empty(): _hint = "Remove bolt" if tool.removing else "Ready to install"

## Aim from the wrist pivot, not the camera or the tip. A wrist rotation
## also moves the muzzle. Separate the transverse offset from the length
## down the barrel and iterate the small parallax correction.
func _track(machine: Dictionary,grip: Transform3D) -> void:
	var neutral := OemLimbs.neutral(_arm)
	var rest := neutral.basis*grip.basis
	var palm: Marker3D = _arm.get_meta(&"oem_rig").datum
	var lift := FasteningTool.sight_pose(_blend)-FasteningTool.sight_pose(0.)
	var pivot := neutral.origin-neutral.basis*palm.position+rest*(lift*.12+Vector3(0,.065,.036))
	# On a side-mounted shoulder retract below close work, then extend
	# naturally as the target moves away. Choose the wrist pivot from
	# valid bend angles, leaving the wrist free for bore alignment.
	var shoulder := _arm.global_transform*OemLimbs.anchor(_arm.stage,true,0)
	var rig: Dictionary = _arm.get_meta(&"oem_rig")
	var lateral: bool = absf(shoulder.basis.x.y)>.7
	if lateral:
		var distance := .6
		if not _target.is_empty() and _target.collider not in machine.roots:
			distance = shoulder.origin.distance_to(_target.position)
		var extension := smoothstep(.82,1.50,distance)*(.65+.35*_blend)
		# Fold the shoulder outwards beside the torso at close range,
		# creating enough room to swing the barrel up past the work.
		var splay := lerpf(-21.,0.,extension)
		var bend := lerpf(-79.8,-42.,extension)
		var elbow := lerpf(3.,53.,extension)
		var upper := shoulder.basis*Basis(Vector3.FORWARD,deg_to_rad(bend*rig.hand))
		upper *= Basis(Vector3.RIGHT,deg_to_rad(splay))
		var lower := upper*Basis(Vector3.FORWARD,deg_to_rad(elbow*rig.hand))
		pivot = shoulder.origin+upper.y*rig.chain.lengths[0]+lower.y*rig.chain.lengths[1]
	var basis := rest
	if lateral:
		# If the requested point lies inside the tool's envelope, carry
		# it across the torso. A downturned barrel can wedge against
		# the work bench when the operator changes hands and walks in.
		basis = Basis.looking_at(shoulder.basis.y+shoulder.basis.z*1.58,Vector3.UP)
	if not _target.is_empty() and _target.collider not in machine.roots:
		var to_target: Vector3 = _target.position-pivot
		var muzzle := grip.basis.inverse()*(palm.position+grip*FasteningTool.MUZZLE)
		muzzle.z = 0.
		var reference := shoulder.basis.y if lateral else -rest.z
		if to_target.dot(reference) > .14 and to_target.length()>palm.position.length()+grip.origin.length()+.22:
			for i in 4:
				var forward := (to_target-basis*muzzle).normalized()
				var up := Vector3.UP if lateral else rest.y
				if absf(forward.dot(up))>.999: break
				basis = Basis.looking_at(forward,up)
	var goal := basis*grip.basis.inverse()
	OemLimbs.direct(_arm,Transform3D(goal,pivot+goal*palm.position))

func _check(tool: FasteningTool,pilot,machine: Dictionary) -> String:
	if pilot.equipped != tool or pilot.gun.jaw not in machine.roots or not machine.oem_powered:
		return "Tool requires powered pilot"
	var expected: Transform3D = pilot.gun.grip_pose()
	if expected.origin.distance_to(tool.global_position)>.025 or expected.basis.z.dot(tool.global_basis.z)<.998:
		return "Tool grip obstructed"
	if _target.is_empty(): return "No visible target · check optic"
	var intended := FasteningSystem.logical_body(_target.collider,_target.shape)
	if intended in machine.members or _target.collider in machine.roots: return "Own frame blocks sight"
	if _target.collider is CharacterBody3D: return "Operator blocks sight"
	var origin := tool.to_global(FasteningTool.MUZZLE)
	var direction := -tool.global_basis.z
	var offset: Vector3 = _target.position-origin
	if offset.length()>FasteningTool.RANGE or offset.dot(direction)<=0.: return "Target out of reach"
	# Reject nearer bodies even if the first surface would itself
	# accept a fastener. Never exclude the carrier or its operator.
	var length := offset.dot(direction)-.012
	if length>0. and not tool.system.cast(origin,origin+direction*length,[tool.get_rid()],true,3).is_empty():
		return "Muzzle blocked"
	if offset.cross(direction).length()>SURFACE_TOLERANCE:
		var rig: Dictionary = _arm.get_meta(&"oem_rig")
		if rig.contacts>0: return "Arm blocked · clear wrist"
		return "Aligning · check arm reach"
	var feedback := tool.feedback_ray(origin,direction,tool)
	# A sidewall or adjacent body can pass within 10 mm of the reticle.
	# Report that occlusion before interpreting its missing backing as a
	# failure on the visible workpiece. Never fire through it.
	if not tool.removing and feedback.has("a"):
		if feedback.a != intended or feedback.point.distance_to(_target.position)>SURFACE_TOLERANCE:
			return "Muzzle blocked or off target"
		if feedback.normal.dot(_target.normal)<.98:
			return "Muzzle on another face · adjust wrist"
	var issue := muzzle_issue(tool,machine,feedback)
	if not issue.is_empty(): return issue
	if feedback.a != intended or feedback.point.distance_to(_target.position) > (.036 if tool.removing else SURFACE_TOLERANCE):
		return "Muzzle blocked or off target"
	return ""

func _trigger(tool: FasteningTool,pilot,machine: Dictionary) -> String:
	var issue := _check(tool,pilot,machine)
	if not issue.is_empty():
		tool.refuse()
		return issue
	# Either transaction can rebuild the compound collider synchronously.
	# Never resolve a pre-transaction shape index on the changed assembly.
	_target = {}
	return tool.fire_ray(tool.to_global(FasteningTool.MUZZLE),-tool.global_basis.z.normalized(),tool)

func readout(pilot: OemPilot) -> String:
	if is_wrench(pilot.held): return wrench.readout()
	if not pilot.held is FasteningTool: return ""
	if pilot.held != pilot.equipped: return "Cargo · G Release · E Equip"
	var tool := pilot.held as FasteningTool
	var controls := "LMB Use · RMB Sight · R Mode · V Grade · B Refill"
	if not _hint.is_empty(): controls = _hint+" · "+controls
	return tool.hud_text()+"\n"+controls

## A gripped world tool remains a live body. Its collider is one box, so
## accept the side or heel over the handle, never the barrel or magazine.
static func can_grip(tool: FasteningTool, anchor: Vector3) -> bool:
	return tool != null and anchor.distance_to(FasteningTool.HANDLE_CENTER) <= .10

static func grip_issue(tool: FasteningTool, palm: Marker3D, jaw: RigidBody3D, anchor: Vector3, offset: Vector3, machine: Dictionary) -> String:
	if not machine.controlled or not machine.oem_powered or machine.owner != "Remote pilot" or jaw not in machine.roots:
		return "Tool requires powered pilot"
	if tool.freeze or tool.fastened or tool.state != InteractableObject.State.WORLD or tool in machine.members:
		return "Tool unavailable"
	if not can_grip(tool,anchor):
		return "Grip handle near trigger"
	if tool.to_global(anchor).distance_to(palm.to_global(offset)) > .03:
		return "Trigger slipping"
	return ""

static func muzzle_issue(tool: FasteningTool,machine: Dictionary,target := {}) -> String:
	var system := tool.system
	var origin := tool.to_global(FasteningTool.MUZZLE)
	var forward := -tool.global_basis.z.normalized()
	# The muzzle sits inside the envelope. Check the real path
	# from trigger to muzzle, then the bore, without ignoring the carrier.
	var trigger := tool.to_global(FasteningTool.HANDLE_CENTER)
	if not system.cast(trigger,origin,[tool.get_rid()],true,3).is_empty():
		return "Tool obstructed"
	if target.is_empty(): target = tool.feedback_ray(origin,forward,tool)
	if not target.issue.is_empty():
		return target.issue
	if target.a in machine.members or target.b in machine.members:
		return "Own frame blocks tool"
	if not system.cast(origin,target.point,[tool.get_rid()],true,2).is_empty():
		return "Operator blocks tool"
	return ""

static func use(tool: FasteningTool, palm: Marker3D, jaw: RigidBody3D, anchor: Vector3, offset: Vector3, machine: Dictionary) -> String:
	var issue := grip_issue(tool,palm,jaw,anchor,offset,machine)
	if issue.is_empty(): issue = muzzle_issue(tool,machine)
	if not issue.is_empty(): return issue
	return tool.fire_ray(tool.to_global(FasteningTool.MUZZLE),-tool.global_basis.z.normalized(),tool)

static func handle_point(tool: FasteningTool, from: Vector3) -> Vector3:
	var center := FasteningTool.HANDLE_CENTER
	var shape: CollisionShape3D = tool.get_node("CollisionShape3D")
	var box := shape.shape as BoxShape3D
	# Seek the near face of the coarse grip collider along the jaw's approach.
	var local := tool.to_local(from)
	var ray := local-center
	var half := box.size*.5
	var t := 1.
	for i in 3:
		if absf(ray[i]) < .00001: continue
		var edge := shape.position[i]+signf(ray[i])*half[i]
		t = minf(t,(edge-center[i])/ray[i])
	return tool.to_global(center+ray*t)

static func steady(body: PhysicsBody3D) -> bool:
	return body is FasteningTool or is_wrench(body)

static func is_wrench(body: PhysicsBody3D) -> bool:
	return body is InteractableObject and body.definition and body.definition.properties.get("workshop_kind")==&"wrench"
