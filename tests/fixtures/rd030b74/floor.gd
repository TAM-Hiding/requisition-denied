extends "res://tests/fixtures/rd030b73/audit.gd"
## Run externally against either checkout with the same fixed physics rate.
## Optional FLOOR_TRACE=/tmp/floor.jsonl records raw measurements per tick.
const TOLERANCE := .003
const WINDOW := 6
const Bay := preload("res://scripts/scrap/walking_bay.gd")
var terrain := "level"
var surfaces: Array[CollisionShape3D] = []
var probes: Array[Dictionary] = []
var output: FileAccess
var counts := {}
var phase_name := ""
var frames := 0
var render_delta := 0.
var measure := false
var sampler: Sample

class Sample extends Node:
	signal sampled
	func _physics_process(_delta: float) -> void:
		sampled.emit()

func run() -> void:
	if OS.has_environment("FLOOR_TRACE"):
		output = FileAccess.open(OS.get_environment("FLOOR_TRACE"),FileAccess.WRITE)
	var cases := OS.get_cmdline_user_args()
	if cases.is_empty(): cases = PackedStringArray(["bay-level"])
	process_frame.connect(on_frame)
	for label in cases:
		var tags := label.split("-")
		mode = tags[0]
		terrain = tags[1]
		world = preload("res://scenes/facility.tscn").instantiate()
		world.chassis_seed = 0
		root.add_child(world)
		current_scene = world
		while not world.world_ready: await physics_frame
		sampler = Sample.new()
		sampler.process_physics_priority = 1000
		world.add_child(sampler)
		await trial()
		measure = false
		world.queue_free()
		await process_frame
		feet.clear()
		probes.clear()
		plates.clear()
		surfaces.clear()
	if output: output.close()
	print("Floor · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func on_frame() -> void:
	if not measure: return
	frames += 1
	for p in probes:
		var render: Transform3D = p.foot.get_global_transform_interpolated()
		render_delta = maxf(render_delta,render.origin.distance_to(p.latest.origin))
		if output:
			var meshes: Array[Transform3D] = []
			for node: MeshInstance3D in p.tread: meshes.append(node.get_global_transform_interpolated())
			output.store_line(JSON.stringify({"phase":phase_name,"frame":frames,"foot":p.id,"render":render,"mesh_poses":meshes}))

func deck(label: String,at: float,span: float,height: float,pitch := 0.) -> void:
	var piece := StaticBody3D.new()
	piece.name = label
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4,.04,span)
	collider.shape = box
	piece.add_child(collider)
	world.add_child(piece)
	piece.global_basis = Basis.looking_at(heading)*Basis(Vector3.RIGHT,pitch)
	piece.global_position = origin+heading*at+Vector3.UP*height-piece.global_basis.y*.02
	surfaces.append(collider)

func setup_surface() -> void:
	origin = (feet[0].global_position+feet[1].global_position)*.5
	origin.y = floor_y
	match terrain:
		"seam":
			deck("Near",.505,.37,.012)
			deck("Far",1.69,1.99,.012)
		"grate":
			for i in 22: deck("Bar"+str(i),.35+.10*i,.066,.018)
		"step":
			deck("Step",1.48,2.,.045)
		"slope":
			deck("Ramp",1.46,2.2,.085,deg_to_rad(4.5))

func probe(leg: VehicleModule) -> void:
	var r: Dictionary = leg.get_meta(&"oem_rig")
	var foot: RigidBody3D = world.fastening.physics_root(r.joints.back())
	var corners := PackedVector3Array()
	var boxes := []
	for shape in world.fastening.active_shapes(foot):
		var half: Vector3 = shape.shape.size*.5
		var bounds := AABB(-half,half*2.)
		for j in 8: corners.append(foot.to_local(shape.to_global(bounds.get_endpoint(j))))
		boxes.append([shape.global_transform,half*2.])
	# Cache actual tread vertices, including stock on the compound island.
	var points := {}
	var seen := {}
	var low := INF
	for member in world.fastening.connected_members(foot):
		for node: MeshInstance3D in member.find_children("*","MeshInstance3D",true,false):
			if not node.mesh or not node.is_visible_in_tree(): continue
			if seen.has(node): continue
			seen[node] = true
			var bolt := "/Bolt_" in str(node.get_path())
			var local := foot.global_transform.affine_inverse()*node.global_transform
			for v in node.mesh.get_faces():
				var point: Vector3 = local*v
				if not bolt: low = minf(low,(foot.global_basis*point).y)
				points[point] = [node,v,bolt]
	var tread := {}
	var bolts := PackedVector3Array()
	for point in points:
		if (foot.global_basis*point).y>low+.023: continue
		if points[point][2]:
			bolts.append(point)
			continue
		var node: MeshInstance3D = points[point][0]
		if not tread.has(node): tread[node] = PackedVector3Array()
		tread[node].append(points[point][1])
	print("SENSOR ",r.family," mesh sections ",tread.size()," boxes ",boxes)
	check(not tread.is_empty() and not corners.is_empty(),"Sole sample geometry")
	probes.append({"id":feet.size(),"foot":foot,"leg":leg,"rig":r,"corners":corners,"tread":tread,"bolts":bolts,
		"latest":foot.global_transform,"contact":null,"burst":0,"visible":0,"hover":0})
	feet.append(foot)

# Signed normal distance to the local top face. A void between bars
# exposes the slab underneath, never the plane of an adjacent bar.
func depths(at: Transform3D,points: PackedVector3Array,details: Array) -> float:
	var peak := -INF
	for point in points:
		var v := at*point
		var d := floor_y-v.y
		for surface in surfaces:
			var q := surface.to_local(v)
			var half: Vector3 = surface.shape.size*.5
			if absf(q.x)<=half.x and absf(q.z)<=half.z: d = maxf(d,half.y-q.y)
		peak = maxf(peak,d)
		if output: details.append([v,d])
	return peak

func target_frame(p: Dictionary) -> Variant:
	var r: Dictionary = p.rig
	if r.targets.size()!=r.joints.size(): return null
	var target: Transform3D = p.leg.global_transform
	var extra: Vector3 = r.get("leg_angles",Vector3.ZERO)
	for i in r.joints.size():
		target *= OemLimbs.anchor(p.leg.stage,false,i)
		var axes := Vector3(r.targets[i],0,0)
		if i==0: axes = Vector3(axes.x,extra.y,extra.x)
		if i==r.joints.size()-1: axes.z = extra.z
		target.basis *= Basis.from_euler(axes*PI/180.,EULER_ORDER_YZX)
	return target

func collect(p: Dictionary,tick: int) -> void:
	var foot: RigidBody3D = p.foot
	var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
	p.latest = state.transform
	for j in p.rig.angles.size():
		var current: float = p.rig.angles[j]
		var stops: Vector2 = p.rig.joints[j].range_deg
		counts.excess = maxf(counts.excess,absf(current-clampf(current,stops.x,stops.y)))
	var details := []
	var d := depths(state.transform,p.corners,details)
	var visual := -INF
	for node: MeshInstance3D in p.tread:
		visual = maxf(visual,depths(node.global_transform,p.tread[node],[]))
	if not p.bolts.is_empty(): counts.hardware = maxf(counts.hardware,1000.*depths(state.transform,p.bolts,[]))
	if p.rig.has("rubber"): counts.compression = maxf(counts.compression,p.rig.rubber.pressed*1000.)
	var normal := Vector3.ZERO
	var contact: PhysicsBody3D
	for j in state.get_contact_count():
		var other := state.get_contact_collider_object(j) as PhysicsBody3D
		if other is RigidBody3D and other in feet: counts.hits += 1
		if not other or (other is RigidBody3D and other in machine.roots): continue
		if state.get_contact_local_normal(j).y<.75: continue
		normal = state.get_contact_local_normal(j)
		contact = other
		if p.contact==contact:
			var displacement := foot.to_global(p.tip)-contact.to_global(p.base)
			counts.slip += displacement.slide(normal).length()*60.
			counts.n += 1
		var point := state.get_contact_local_position(j)
		p.tip = foot.to_local(point)
		p.base = contact.to_local(point)
		if contact.name!=&"SlabCollider": counts.surface += 1
		break
	p.contact = contact
	p.burst = p.burst+1 if d>TOLERANCE else 0
	p.visible = p.visible+1 if visual>TOLERANCE else 0
	p.hover = p.hover+1 if visual < -TOLERANCE and contact else 0
	counts.depth = maxf(counts.depth,d*1000.)
	counts.visual = maxf(counts.visual,visual*1000.)
	counts.burst = maxi(counts.burst,p.burst)
	counts.sunk = maxi(counts.sunk,p.visible)
	counts.hover = maxi(counts.hover,p.hover)
	if output:
		output.store_line(JSON.stringify({"tick":tick,"foot":p.id,"mode":mode,"terrain":terrain,
			"phase":phase_name,"box":details,"normal":normal,"support":contact!=null,
			"goal":target_frame(p),"solver":state.transform,"node":foot.global_transform,"visible_depth":visual,
			"angles":p.rig.angles,"targets":p.rig.targets,"spatial":p.rig.get("leg_angles"),
			"assist":world.robotics.gait.last_torque,"status":world.robotics.gait.status}))

func observe_floor(label: String,n: int) -> void:
	counts = {"excess":0.,"hardware":0.,"compression":0.,"depth":-INF,"visual":-INF,"burst":0,"sunk":0,"hover":0,"slip":0.,"n":0,"settle":0.,"surface":0,"hits":0,"min_up":1.}
	phase_name = label
	var start := vc.global_position
	for i in n:
		await sampler.sampled
		for p in probes: collect(p,i)
		if body.angular_velocity.slide(Vector3.UP).length()>.03: counts.settle = (i+1)/60.
		counts.min_up = minf(counts.min_up,vc.global_basis.y.y)
	counts.frames = frames
	counts.slip = counts.slip*1000./maxi(1,counts.n)
	counts.forward = (vc.global_position-start).dot(heading)
	print("GROUND ",mode," ",terrain," ",label," ",JSON.stringify(counts))
	check(is_finite(counts.depth) and is_finite(counts.visual),"Finite measurements "+label)
	if terrain=="level" and mode in ["bay","bare"] and probes[0].rig.has("rubber"):
		check(counts.sunk<WINDOW,"No sustained tread sinking in "+label)

func trial() -> void:
	var kit: Dictionary
	if mode=="bay":
		kit = Bay.new().order(world.scrap_supply)
		check(kit.ok,"Bay "+kit.error)
		if not kit.ok: return
		machine = world.machines.describe(kit.parts[0])
	else:
		var jig := prepare()
		if failures: return
		machine = world.machines.describe(jig.parts[0])
	body = machine.root
	vc = machine.cluster
	heading = machine.forward.slide(Vector3.UP).normalized()
	floor_y = world.get_node("EngineeringTestHall").global_position.y
	for leg in machine.roles.leg: probe(leg)
	setup_surface()
	measure = true
	frames = 0
	render_delta = 0.
	await observe_floor("idle",90)
	check(world.optics.pilot.start(vc).is_empty(),"Pilot")
	# Match the pre-transit low-speed walk and the same floor features.
	if mode=="bay" and not terrain.begins_with("kick") and "precision_walk" in world.optics:
		var fine := InputEventKey.new()
		fine.physical_keycode = KEY_Y
		fine.shift_pressed = true
		fine.pressed = true
		world.optics.route(fine)
		check(world.optics.precision_walk,"Use precision walk for matched terrain speed")
	await observe_floor("enter",30)
	if terrain.begins_with("kick"):
		await recover(float(terrain.trim_prefix("kick"))/100.)
		return
	if mode=="bay" and terrain=="drop":
		var gun: RigidBody3D = kit.parts[Bay.GUN]
		gun.global_position = vc.global_position + heading*.83 + Vector3.UP*.10
		world.fastening.sync_body_transform(gun)
		await observe_floor("drop",65)
		input(KEY_ALT,true)
		input(KEY_ALT,false)
		await observe_floor("kneel",70)
		for k in 3:
			var local: Vector3 = world.optics.camera.to_local(gun.global_position).normalized()
			var motion := InputEventMouseMotion.new()
			motion.relative = Vector2(atan2(local.x,-local.z),-asin(local.y))/world.optics.actor.mouse_sensitivity
			motion.screen_relative = motion.relative
			root.push_input(motion,true)
			await observe_floor("look_down",12)
		print("GUN SIGHT ",world.optics.aim_hit(6.).get("collider")==gun)
		input(KEY_E,true)
		input(KEY_E,false)
		await observe_floor("reach",70)
		print("Gun ",world.optics.pilot.readout())
		return
	input(KEY_W,true)
	await observe_floor("walk",90 if mode=="bay" else 155)
	input(KEY_W,false)
	await observe_floor("stop",70)
	if mode=="overlap": check(counts.hits>0,"Real interference")
	input(KEY_RIGHT,true)
	await observe_floor("turn",34)
	input(KEY_RIGHT,false)
	await observe_floor("brake",60)
	var crouching := true
	for code in [KEY_ALT,KEY_ALT,KEY_SPACE]:
		input(code,true)
		input(code,false)
		await observe_floor("jump" if code==KEY_SPACE else ("crouch" if crouching else "rise"),90)
		crouching = false
	world.optics.finish()
	await observe_floor("exit",90)
	body.apply_central_impulse(heading*machine.mass_kg*.055)
	body.apply_torque_impulse(heading.cross(Vector3.UP)*machine.mass_kg*.008)
	await observe_floor("bump",120)
	for battery in machine.batteries: battery.charge_wh = 0.
	await observe_floor("off",120)
	print("FRAMES ",frames," transform lag ",render_delta)

func recover(strength: float) -> void:
	var starts_at: Array[Vector3] = []
	for p in probes: starts_at.append(p.rig.datum.global_position)
	var recoil: Vector3 = -heading*machine.mass_kg*strength
	body.apply_central_impulse(recoil)
	var angle := 0.
	var rise := 0.
	var travel := 0.
	var initiated := 0
	var single := 0
	var last := 0
	for i in 180:
		await sampler.sampled
		if world.robotics.gait.supported==1: single += 1
		angle = maxf(angle,rad_to_deg(vc.global_basis.y.angle_to(Vector3.UP)))
		if body.angular_velocity.slide(Vector3.UP).length()>.03: last = i+1
		if "recovering" in world.robotics.gait and world.robotics.gait.recovering: initiated += 1
		for p in probes:
			var at: Vector3 = p.rig.datum.global_position
			rise = maxf(rise,at.y-starts_at[p.id].y)
			travel = maxf(travel,(at-starts_at[p.id]).dot(-heading))
	print("IMPACT ",strength," impulse ",recoil.length()," lean ",angle," rise ",rise," travel ",travel," active ",initiated," single ",single," finish ",vc.global_basis.y.y," settle ",last/60.)
	if "recovering" in world.robotics.gait:
		if terrain=="kick70":
			check(initiated>0 and single>0 and rise>.025 and travel>.07,"Swing foot clears floor and advances")
			check(vc.global_basis.y.y>.99 and last<150,"Supported step settles")
		if terrain=="kick120": check(vc.global_basis.y.y<.6,"Excessive impulse can topple frame")
