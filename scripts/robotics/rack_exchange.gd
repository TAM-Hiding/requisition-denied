extends RefCounted
## One operation while the simulation is stopped between ticks. Keep each
## old bolt with its station. Tool, plate and fastener checks still apply.
const Rack := preload("res://scripts/robotics/service_rack.gd")
const FAMILIES := [["WA-1","PA-1","TA-1","RA-1","MA-1","GA-1"],["LW-2","LW-1","LW-3","LD-2","LW-2H"]]
var world: Node
var graph: FasteningSystem
var stand: VehicleModule
var frame: VehicleModule
var parked := {}
var offers := {}
var issue := ""

func _init(facility: Node,host: VehicleModule) -> void:
	world = facility
	graph = world.fastening
	stand = host
	refresh()

func _stable(base: VehicleModule) -> bool:
	var root := graph.physics_root(base) as RigidBody3D
	return root and graph.assembly_available(base) and base.functional() and base.global_basis.y.y>.99 \
		and root.linear_velocity.length()<.10 and root.angular_velocity.length()<.18 \
		and not root.has_meta(CraneRigging.ATTACHED_META) and not root.freeze

func refresh() -> void:
	issue = "Place RS-1 upright and park RF-II within 2 m"
	parked.clear()
	offers.clear()
	frame = null
	if not graph.usable_body(stand) or stand.module_kind!=&"service_stand" or not _stable(stand): return
	var racks: Array[VehicleModule] = []
	for part: VehicleModule in world.get_tree().get_nodes_in_group(&"vehicle_modules"):
		if not graph.usable_body(part) or not world.is_ancestor_of(part): continue
		if part.module_kind==&"service_stand": racks.append(part)
		if part.get_meta(&"stock_recipe","")!="oem_frame_2": continue
		if part.global_position.distance_to(stand.to_global(Vector3.UP*.98))>2.: continue
		if frame:
			issue = "Park only one RF-II beside the stand"
			return
		frame = part
	if not frame or not _stable(frame): return
	if graph.physics_root(frame)==graph.physics_root(stand) or world.machines.describe(frame).owner not in ["None","Idle"]:
		issue = "Exit the pilot and disconnect the carrier"
		return
	issue = "Park upright, release lines and retract Reach. Keep stock flanges clear."
	for edge in graph.incident(frame):
		var part := edge.other(frame) as VehicleModule
		if not part or part.module_kind not in [&"arm",&"leg"]: continue
		var entry := _station(part,frame,edge)
		if entry.is_empty() or parked.has(entry.slot): return
		parked[entry.slot] = entry
	if parked.size()!=4: return
	for rack in racks:
		if not _stable(rack) or world.machines.describe(rack).owner not in ["None","Idle"]: continue
		if rack.global_position.distance_to(frame.global_position-Vector3.UP*.98)>4.7: continue
		var a := frame.global_position+Vector3.UP*.94
		var b := rack.global_position+Vector3.UP*1.92
		if absf(a.y-b.y)>.12 or not graph.cast(a,b,[],true,1|2).is_empty(): continue
		for edge in graph.incident(rack):
			var part := edge.other(rack) as VehicleModule
			if not part or part.module_kind not in [&"arm",&"leg"]: continue
			var entry := _station(part,rack,edge)
			if not entry.is_empty(): offers[entry.slot+entry.family] = entry
	issue = ""

func _station(part: VehicleModule,base: VehicleModule,edge: FastenerConnection) -> Dictionary:
	if not part.functional() or part.stage!=2 or graph.incident(part).size()!=1 or edge.a!=part \
			or not edge.welds.is_empty() or edge.bolts.size()!=1 or part in world.robotics.moving: return {}
	var rig: Dictionary = part.get_meta(&"oem_rig")
	if world.robotics.grapples.lines.has(part) or world.robotics.grapples.working(part): return {}
	for line in world.robotics.grapples.lines.values():
		if is_instance_valid(line.target) and (graph.physics_root(line.target)==graph.physics_root(base) or line.target in rig.joints): return {}
	var kind := 0 if rig.arm else 1
	if rig.get("family","") not in FAMILIES[kind]: return {}
	var side := part.handedness
	var offset := base.global_transform
	if base.module_kind==&"service_stand": offset = offset.translated_local(Vector3.UP*Rack.HIP)
	var target := Transform3D(Basis(Vector3.UP*side,Vector3.RIGHT*side,Vector3.FORWARD),Vector3(.25*side,.4712,0)) if rig.arm \
		else Transform3D(Basis(Vector3.RIGHT,PI),Vector3(.115*side,0,.025))
	var pose := part.global_transform
	if pose.origin.distance_to(offset*target.origin)>.003 or pose.basis.get_rotation_quaternion().angle_to((offset*target).basis.get_rotation_quaternion())>.01: return {}
	var links: Array[Transform3D] = []
	for joint in rig.joints:
		if joint.fastened or joint.has_meta(CraneRigging.ATTACHED_META) or joint.state!=InteractableObject.State.WORLD: return {}
		links.append(joint.global_transform)
	# The manual press seats the unloaded telescopic bearing against its
	# inner stop. Never transfer a 600 mm displacement to an ordinary wrist.
	var closed := links.duplicate()
	if rig.get("extension",0.)>.002:
		var guide := links[1]*OemLimbs.anchor(part.stage,true,2)
		closed[2].origin = guide.origin
	var bolt := edge.bolts[0]
	if absf(bolt.local_a.y-.016)>.002: return {}
	return {"part":part,"base":base,"pose":pose,"links":closed,"before":links,"stroke":rig.get("extension",0.),"round":bolt,"start":bolt.local_a+Vector3.UP*.01,
		"family":rig.family,"slot":("arm" if rig.arm else "leg")+("L" if side<0 else "R")}

func exchange(request: Dictionary) -> String:
	refresh()
	if issue: return issue
	var moves: Array[Dictionary] = []
	for slot: String in request:
		if not parked.has(slot): return "Unknown station"
		var current: Dictionary = parked[slot]
		if current.family==request[slot]: continue
		var other: Dictionary = offers.get(slot+request[slot],{})
		if other.is_empty(): return "Matching stock unavailable · check rack and overhead clearance"
		moves.append({"source":current,"dest":other})
		moves.append({"source":other,"dest":current})
	if moves.is_empty(): return "Already fitted"
	# Reject blocked destinations before touching any fastener.
	for move in moves:
		if not _clear(move.source,move.dest): return "Obstructed work envelope"
	var detached: Array[Dictionary] = []
	for move in moves:
		if not graph.remove(move.source.round):
			return _rollback(detached,"Retainer busy")
		detached.append(move)
	for move in moves: _place(move.source,move.dest)
	for move in moves:
		var problem := _install(move.source,move.dest)
		if problem: return _rollback(moves,problem)
	refresh()
	return ""

func _clear(src: Dictionary,dest: Dictionary) -> bool:
	var exclude: Array[RID] = []
	for piece in dest.part.get_meta(&"oem_rig").joints: exclude.append(piece.get_rid())
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1|2
	query.exclude = exclude
	var rig: Dictionary = src.part.get_meta(&"oem_rig")
	var space := stand.get_world_3d().direct_space_state
	if rig.get("extension",0.)>.002 and not _retractable(rig,src,space): return false
	for i in range(-1,rig.joints.size()):
		for shape in graph.active_shapes(src.part if i<0 else rig.joints[i]):
			if shape.has_meta(&"fastener_body"): continue
			query.shape = shape.shape
			var local := shape.transform
			if rig.get("guard")==shape:
				query.shape = shape.shape.duplicate()
				query.shape.size.y = .040
				local.origin.y = .244
			query.transform = (dest.pose if i<0 else dest.links[i])*local
			for contact in space.intersect_shape(query,32):
				var body := FasteningSystem.logical_body(contact.collider,contact.shape)
				if body==dest.part or (i<0 and body==dest.base): continue
				# The supported foot seats on an existing slab.
				if not rig.arm and i==rig.joints.size()-1 and contact.collider is StaticBody3D:
					var origin: Vector3 = dest.links[i].origin
					var hit := graph.cast(origin+Vector3.UP*.12,origin-Vector3.UP*.19,exclude,false,1|2)
					if hit.get("collider")==contact.collider and hit.normal.y>.97: continue
				return false
	return true

func _retractable(rig: Dictionary,src: Dictionary,space: PhysicsDirectSpaceState3D) -> bool:
	var path := PhysicsShapeQueryParameters3D.new()
	path.collision_mask = 1|2
	path.exclude = [rig.joints[2].get_rid(),rig.joints[1].get_rid()]
	path.motion = src.links[2].origin-src.before[2].origin
	for shape in graph.active_shapes(rig.joints[2]):
		path.shape = shape.shape
		path.transform = shape.global_transform
		if space.cast_motion(path)[0]<1.: return false
	return true

func _place(src: Dictionary,dest: Dictionary) -> void:
	var part: VehicleModule = src.part
	var rig: Dictionary = part.get_meta(&"oem_rig")
	part.global_transform = dest.pose
	var rollback: bool = src.part==dest.part
	if rig.has("extension"): OemLimbs.restore_extension(part,src.stroke if rollback else 0.)
	graph.sync_body_transform(part)
	for i in rig.joints.size():
		var link: RigidBody3D = rig.joints[i]
		link.global_transform = dest.before[i] if rollback else dest.links[i]
		link.linear_velocity = Vector3.ZERO
		link.angular_velocity = Vector3.ZERO
		graph.sync_body_transform(link)
	OemLimbs.rebind(part,graph)

func _install(src: Dictionary,dest: Dictionary) -> String:
	var origin: Vector3 = dest.pose*dest.start
	var axis: Vector3 = -dest.pose.basis.y
	var pair := graph.probe(origin,axis,.1)
	if pair.issue: return pair.issue
	if pair.a!=src.part or pair.b!=dest.base: return "Incorrect backing"
	return graph.install(dest.round,origin,axis,.1)

func _rollback(moves: Array[Dictionary],reason: String) -> String:
	for move in moves:
		if move.source.round.state==InstalledFastener.State.INSTALLED: graph.remove(move.source.round)
	for move in moves: _place(move.source,move.source)
	for move in moves:
		if _install(move.source,move.source): return "Inspect loose stock · reattachment failed"
	return "Exchange cancelled · "+reason
