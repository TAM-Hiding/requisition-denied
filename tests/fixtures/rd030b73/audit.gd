extends "res://tests/fixtures/rd030b71/shoes.gd"
## Long-form comparison. Supply this script by absolute path to run against
## the unmodified B.7.2 parent. Each case gets a fresh world and input trace.
var feet: Array[RigidBody3D] = []
var pair_names := {}
const THRESHOLD := .03

func run() -> void:
	for label in ["bare","flush","overlap","stock","stairs"]:
		var chosen := OS.get_cmdline_user_args()
		if not chosen.is_empty() and label not in chosen: continue
		mode = label
		feet.clear()
		pair_names.clear()
		plates.clear()
		world = preload("res://scenes/facility.tscn").instantiate()
		world.chassis_seed = 0
		root.add_child(world)
		current_scene = world
		while not world.world_ready: await physics_frame
		await trial()
		world.queue_free()
		await process_frame
		print("PAIRS ",mode," ",pair_names)
	print("LD3 long audit · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func input(code: Key,down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event,true)

func steps() -> void:
	var center := (feet[0].global_position+feet[1].global_position)*.5
	for i in 3:
		var step := StaticBody3D.new()
		step.name = "Riser"+str(i+1)
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.7,.045*(i+1),.64)
		collider.shape = shape
		step.add_child(collider)
		world.add_child(step)
		step.global_position = Vector3(center.x,floor_y+shape.size.y*.5,center.z)+heading*(.90+.64*i)
		step.global_basis = Basis.looking_at(heading)

# Project the active collision boxes on the toe-to-toe lateral axis.
# Negative clearance means overlapping envelopes. Manifolds decide contact.
func sole_extent(foot: RigidBody3D,axis: Vector3) -> Vector2:
	var bounds := Vector2(INF,-INF)
	for shape in world.fastening.active_shapes(foot):
		var box := shape.shape as BoxShape3D
		if not box: continue
		var transform: Transform3D = shape.global_transform
		var radius := (transform.basis.inverse()*axis).abs().dot(box.size*.5)
		var at := transform.origin.dot(axis)
		bounds = Vector2(minf(bounds.x,at-radius),maxf(bounds.y,at+radius))
	return bounds

func trial() -> void:
	if mode in ["stock","stairs"]:
		var kit := OemPlatform.assemble(world.scrap_supply,11)
		check(kit.ok,kit.error)
		if not kit.ok: return
		machine = world.machines.describe(kit.parts[0])
	else:
		var jig := prepare()
		if failures: return
		# A real plate on the aft face of the pack. Same datum in all runs.
		var pack := jig.parts[3]
		var pose := jig.datum.affine_inverse()*pack.global_transform.translated_local(Vector3(.068,.332,0))
		var ballast := jig.make_part("flat_plate_280mm",pose.origin,pose.basis)
		var issue := Loaded._join(jig,ballast,pack,ballast.to_global(Vector3(-.07,.023,0)))
		check(issue.is_empty(),"Rear plate "+issue)
		if issue: return
		machine = world.machines.describe(jig.parts[0])
	body = machine.root
	vc = machine.cluster
	heading = machine.forward.slide(Vector3.UP).normalized()
	for leg in machine.roles.leg:
		feet.append(world.fastening.physics_root(leg.get_meta(&"oem_rig").joints.back()))
	for i in 120: await physics_frame
	check(world.optics.pilot.start(vc).is_empty(),"Pilot")
	floor_y = world.get_node("EngineeringTestHall").global_position.y
	if mode=="stairs": steps()
	await trace("idle",60)
	var axis := (feet[1].global_position-feet[0].global_position).slide(Vector3.UP).normalized()
	var left := sole_extent(feet[0],axis)
	var right := sole_extent(feet[1],axis)
	var width := (right.x+right.y-left.x-left.y)*.5
	print("SET ",mode," mass ",machine.mass_kg," centers ",width," gap ",right.x-left.y," vc ",vc.global_position," com ",com()," floor ",floor_y," heading ",heading)
	if mode not in ["stock","stairs"]: await bump("rest")
	input(KEY_W,true)
	var moving := await trace("walk",240 if mode=="stairs" else 180)
	input(KEY_W,false)
	await trace("stop",120)
	if mode=="stairs":
		check(moving.forward>1.8 and pair_names.keys().any(func(k): return k.ends_with("/Riser3")),"Reach third tread")
		return
	if mode=="overlap":
		check(moving.hits>0 and absf(moving.forward)<.05 and moving.status.contains("Feet touching"),"Interlocked feet block travel")
	else:
		check(moving.hits==0 and moving.forward>.35,"Clear feet can advance")
	if mode!="stock": await bump("brake")
	if mode in ["stock","flush"]:
		for pair in [[KEY_D,"strafe"],[KEY_RIGHT,"turn"]]:
			input(pair[0],true)
			var travel := await trace(pair[1],120)
			if pair[0]==KEY_D: check(travel.lateral>.2,"Rightward step")
			else: check(travel.yaw < -25. and travel.hits==0,"Right pivot without shoe interference")
			input(pair[0],false)
			await trace(pair[1]+"Stop",90)
		for pair in [[KEY_ALT,"crouch"],[KEY_ALT,"rise"],[KEY_SPACE,"jump"]]:
			input(pair[0],true)
			input(pair[0],false)
			var change := await trace(pair[1],90)
			if pair[0]==KEY_ALT: check(change.bounce>.05,pair[1]+" supported height change")
			else: check(change.air>0 and change.air<70,"Takeoff and recovery")
	for battery in machine.batteries: battery.charge_wh = 0.
	await physics_frame
	check(not world.robotics.balancing(vc),"No active balance")
	await bump("off")

func bump(label: String) -> void:
	body.apply_central_impulse(heading*machine.mass_kg*.055)
	body.apply_torque_impulse(heading.cross(Vector3.UP)*machine.mass_kg*.008)
	var result := await trace(label,900)
	check(result.tail<.03 and result.tail<=maxf(.003,result.early),"Rocking tail "+label)

func trace(label: String,n: int) -> Dictionary:
	var start := vc.global_position
	var basis := vc.global_basis
	var charge: float = machine.batteries[0].charge_wh
	var low := start.y
	var high := low
	var peak := 0.
	var late := 0
	var early := 0.
	var tail := 0.
	var peaks: Array[float] = []
	var hits := 0
	var planted := 0
	var slip := 0.
	var contact_pairs := {}
	var contact_speed := 0.
	var contact_ticks := 0
	var airborne := 0
	var tilt := 0.
	var span := 0.
	for i in n:
		await physics_frame
		var spin := body.angular_velocity.slide(Vector3.UP).length()
		if spin>THRESHOLD: late = i+1
		peak = maxf(peak,spin)
		if i<300: early += spin*spin
		if i>=n-300: tail += spin*spin
		if i%60==59:
			peaks.append(snappedf(peak,.00001))
			peak = 0.
		var pos := vc.global_position
		span = maxf(span,(pos-start).slide(Vector3.UP).length())
		high = maxf(high,pos.y)
		low = minf(low,pos.y)
		tilt = maxf(tilt,rad_to_deg(vc.global_basis.y.angle_to(Vector3.UP)))
		var grounded := false
		for foot in feet:
			var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
			var counted := false
			var previous: Dictionary = contact_pairs.get(foot,{})
			contact_pairs.erase(foot)
			for j in state.get_contact_count():
				var other := state.get_contact_collider_object(j) as PhysicsBody3D
				if not other: continue
				var a := FasteningSystem.logical_body(foot,state.get_contact_local_shape(j))
				var b := FasteningSystem.logical_body(other,state.get_contact_collider_shape(j))
				var id := str(feet.find(foot))+"-"+String(a.name)+"/"+String(b.name)
				pair_names[id] = pair_names.get(id,0)+1
				if other in machine.roots:
					if other in feet: hits += 1
					continue
				if counted or state.get_contact_local_normal(j).y<.75: continue
				grounded = true
				counted = true
				planted += 1
				# Displacement of last tick's touching material point in
				# the support frame. Reject non-consecutive contact.
				if previous.get("surface")==other:
					var displacement := foot.to_global(previous.tip)-other.to_global(previous.base)
					contact_speed += displacement.slide(Vector3.UP).length()*60.
					contact_ticks += 1
				var point := state.get_contact_local_position(j)
				contact_pairs[foot] = {"surface":other,"tip":foot.to_local(point),"base":other.to_local(point)}
				slip += (state.get_contact_local_velocity_at_position(j)-state.get_contact_collider_velocity_at_position(j)).slide(Vector3.UP).length()
		if not grounded: airborne += 1
	var t := n/60.
	var drift := vc.global_position-start
	var angle := rad_to_deg(basis.z.slide(Vector3.UP).signed_angle_to(vc.global_basis.z.slide(Vector3.UP),Vector3.UP))
	var result := {"forward":drift.dot(heading),"lateral":drift.dot(heading.cross(Vector3.UP)),"span":span,"yaw":angle,
		"watts":(charge-machine.batteries[0].charge_wh)*3600./t,"bounce":high-low,"tilt":tilt,
		"settle":late/60.,"slip":slip/maxi(1,planted),"contact_motion":contact_speed/maxi(1,contact_ticks),"air":airborne,"hits":hits,"seconds":t,
		"early":sqrt(early/mini(n,300)),"tail":sqrt(tail/mini(n,300)),"peaks":peaks,"status":world.robotics.gait.status}
	print("AUDIT ",mode," ",label," ",JSON.stringify(result))
	return result
