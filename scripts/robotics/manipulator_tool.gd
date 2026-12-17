extends RefCounted
## Command ownership belongs to one jaw for a single physical session.
## Do physics queries on tick, and cancel queued input on stow or switch.
var aiming := false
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
	_hint = ""

func _select(pilot: OemPilot) -> void:
	if not is_same(_device,pilot.held) or not is_same(_arm,pilot.arm):
		clear()
		_device = pilot.held
		_arm = pilot.arm

func route(event: InputEvent,pilot: OemPilot) -> bool:
	_select(pilot)
	if is_wrench(_device): return wrench.route(event)
	if not _device is FasteningTool: return false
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
	var grip = pilot.grips[_arm]
	var palm: Marker3D = _arm.get_meta(&"oem_rig").datum
	var jaw: RigidBody3D = grip._jaw
	_hint = grip_issue(tool,palm,jaw,grip._anchor,grip._offset,machine)
	tool.update_removal(delta,_hint.is_empty())
	if not _hint.is_empty():
		aiming = false
		_queue.clear()
		return
	for action in _queue:
		var trigger := use.bind(tool,palm,jaw,grip._anchor,grip._offset,machine)
		var result := tool.operate(action,trigger,_aim,_supply.bind(pilot,machine))
		if not result.is_empty(): pilot.notify(result)
	_queue.clear()
	if aiming:
		_hint = muzzle_issue(tool,machine)
		if _hint.is_empty(): _hint = "Remove bolt" if tool.removing else "Ready to install"

func readout(pilot: OemPilot) -> String:
	if is_wrench(pilot.held): return wrench.readout()
	if not pilot.held is FasteningTool: return ""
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

static func muzzle_issue(tool: FasteningTool,machine: Dictionary) -> String:
	var system := tool.system
	var origin := tool.to_global(FasteningTool.MUZZLE)
	var forward := -tool.global_basis.z.normalized()
	# Muzzle is 20 mm inside the bounding envelope. Check the real path
	# from trigger to muzzle, then the bore, without ignoring the carrier.
	var trigger := tool.to_global(FasteningTool.HANDLE_CENTER)
	if not system.cast(trigger,origin,[tool.get_rid()],true,3).is_empty():
		return "Tool obstructed"
	var target := tool.feedback_ray(origin,forward,tool)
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
