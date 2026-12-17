extends RefCounted
## A gripped world tool remains a live body. Its collider is one box, so
## accept the side or heel over the handle, never the barrel or magazine.
static func can_grip(tool: FasteningTool, anchor: Vector3) -> bool:
	return tool != null and anchor.distance_to(FasteningTool.HANDLE_CENTER) <= .10

static func use(tool: FasteningTool, palm: Marker3D, jaw: RigidBody3D, anchor: Vector3, offset: Vector3, machine: Dictionary) -> String:
	if not machine.controlled or not machine.oem_powered or machine.owner != "Remote pilot" or jaw not in machine.roots:
		return "Tool requires powered pilot"
	if tool.freeze or tool.fastened or tool.state != InteractableObject.State.WORLD or tool in machine.members:
		return "Tool unavailable"
	if not can_grip(tool,anchor):
		return "Grip handle near trigger"
	if tool.to_global(anchor).distance_to(palm.to_global(offset)) > .03:
		return "Trigger slipping"
	if tool.removing:
		return "Select installation mode before pickup"
	var system := tool.system
	var origin := tool.to_global(FasteningTool.MUZZLE)
	var forward := -tool.global_basis.z.normalized()
	# Muzzle is 20 mm inside the bounding envelope. Check the real path
	# from trigger to muzzle, then the bore, without ignoring the carrier.
	var trigger := tool.to_global(FasteningTool.HANDLE_CENTER)
	if not system.cast(trigger,origin,[tool.get_rid()],true,3).is_empty():
		return "Tool obstructed"
	var target := system.probe(origin,forward,FasteningTool.RANGE,tool)
	if not target.issue.is_empty():
		return target.issue
	if target.a in machine.members or target.b in machine.members:
		return "Own frame blocks tool"
	if not system.cast(origin,target.point,[tool.get_rid()],true,2).is_empty():
		return "Operator blocks tool"
	return tool.fire_ray(origin,forward,tool)
