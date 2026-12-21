extends RefCounted
## Read-only diagnostics. Positive depth is below the local surface.
## Ray results are never reused by the stance/locomotion controller.
const DEPTH_MM := 3.
const RAY_BUDGET := 48
var _space: PhysicsDirectSpaceState3D
var _ignore: Array[RID] = []
var _surfaces := {}
var _rays := 0
var _bursts := {}
var patch := PackedVector3Array()

func begin(actor: Node3D,roots: Array) -> void:
	_space = actor.get_world_3d().direct_space_state
	_ignore.clear()
	_surfaces.clear()
	patch.clear()
	_rays = 0
	for body: PhysicsBody3D in roots:
		_ignore.append(body.get_rid())
		_surfaces[body] = true

func foot(graph: FasteningSystem, leg: VehicleModule) -> Dictionary:
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	var tip: Node3D = rig.joints.back()
	var body := graph.physics_root(tip) as RigidBody3D
	var data := {"leg":WorldEntities.id_for(leg),"family":rig.family,"owner":"passive",
		"pose":tip.global_transform,"sole":rig.datum.global_position,"limbs":rig.angles.duplicate(),
		"target_deg":rig.targets.duplicate(),"axes_deg":rig.get("leg_angles",Vector3.ZERO),
		"limits_deg":[],"supported":false,"contacts":[],"boxes":[],"depth_mm":null,"limited":false}
	for link in rig.joints: data.limits_deg.append(link.range_deg)
	data.lateral_stops_deg = OemLimbs.leg_stops(rig.family)
	data.compression_mm = 0.
	if rig.has("rubber"):
		data.compression_mm = rig.rubber.pressed*1000.
		if is_instance_valid(rig.rubber.strip):
			data.tread_pose = rig.rubber.strip.global_transform
	data.over_budget_ticks = 0
	if not body: return data
	var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
	if state:
		for i in state.get_contact_count():
			var other := state.get_contact_collider_object(i) as PhysicsBody3D
			if not other: continue
			var point := state.get_contact_local_position(i)
			var normal := state.get_contact_local_normal(i)
			var supporting := normal.y>=.75 and not _surfaces.has(other)
			data.contacts.append({"point":point,"normal":normal,"body":String(other.name),
				"support":supporting,"self":_surfaces.has(other)})
			if supporting:
				patch.append(point)
				data.supported = true
	# Include actual compounds, including fitted plates. Each bottom face is
	# determined in world space so an inverted local mount works too.
	for shape in graph.active_shapes(body):
		if not shape.shape is BoxShape3D: continue
		if _rays+4>RAY_BUDGET:
			data.limited = true
			break
		var pose := shape.global_transform
		var ext: Vector3 = shape.shape.size*.5
		var box := {"pose":pose,"size":ext*2.,"corners":[]}
		var axis := pose.basis.inverse()*Vector3.DOWN
		var i := axis.abs().max_axis_index()
		for a in [-1.,1.]:
			for b in [-1.,1.]:
				var local := ext
				local[i] *= signf(axis[i])
				local[(i+1)%3] *= a
				local[(i+2)%3] *= b
				var corner := pose*local
				var query := PhysicsRayQueryParameters3D.create(corner+Vector3.UP*.08,corner-Vector3.UP*.30,1,_ignore)
				var hit := _space.intersect_ray(query)
				_rays += 1
				var result := {"point":corner,"depth_mm":null}
				if not hit.is_empty() and hit.normal.y>=.75:
					var depth: float = (hit.position-corner).dot(hit.normal)*1000.
					result.depth_mm = depth
					result.normal = hit.normal
					result.body = String(hit.collider.name)
					if data.depth_mm==null or depth>data.depth_mm: data.depth_mm = depth
				box.corners.append(result)
		data.boxes.append(box)
	var id := leg.get_instance_id()
	var tick := Engine.get_physics_frames()
	if data.depth_mm!=null and data.depth_mm>DEPTH_MM:
		var last: Vector2i = _bursts.get(id,Vector2i.ZERO)
		data.over_budget_ticks = last.y+1 if last.x==tick-1 else 1
		_bursts[id] = Vector2i(tick,data.over_budget_ticks)
	else:
		_bursts.erase(id)
	return data

func hull() -> PackedVector3Array:
	# Live convex hull in XZ, laid on the average contact height. This is
	# deliberately smaller than a predictive controller's landing envelope.
	if patch.size()<=2: return patch.duplicate()
	var mean := 0.
	var projected := PackedVector2Array()
	for point in patch:
		projected.append(Vector2(point.x,point.z))
		mean += point.y
	var output := PackedVector3Array()
	for point in Geometry2D.convex_hull(projected):
		output.append(Vector3(point.x,mean/patch.size(),point.y))
	return output
