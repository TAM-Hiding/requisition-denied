extends "res://tests/fixtures/rd030b7/trace.gd"
## Same stock hip, pack, jaws, actuation and impact sequence in both revisions.
## Extra variants are opt-in so daily CI remains within its time budget.
const CASES := ["bare","loose","flush","wide","double","asym","ballast","rebolt","overlap"]
var mode: String
var plates: Array[InteractableObject] = []
var starts: Array[Vector3] = []

func run() -> void:
	var chosen := OS.get_cmdline_user_args()
	for label in CASES:
		if chosen.is_empty() and label not in ["rebolt","overlap"]: continue
		if not chosen.is_empty() and label not in chosen: continue
		mode = label
		world = preload("res://scenes/facility.tscn").instantiate()
		world.chassis_seed = int(OS.get_environment("TRIAL"))
		root.add_child(world)
		current_scene = world
		while not world.world_ready: await physics_frame
		await trial()
		world.queue_free()
		await process_frame
		print("SHOES END ",mode)
	print("Shoe audit · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func prepare() -> VehicleReference:
	var source: ScrapSupply = world.scrap_supply
	var site := source.search(true).find_site(AABB(Vector3(-.69,0,-.75),Vector3(1.38,2.88,1.38)),.009,[0.0])
	var jig := VehicleReference.new()
	jig.supply = source
	jig.system = world.fastening
	var thickness := .036 if mode=="double" else .018
	jig.datum = site.pose.translated_local(Vector3.UP*thickness)
	for entry in source.catalog + source.vehicle_catalog + source.oem_catalog:
		jig.recipes[entry.recipe] = entry
	source.reference_building = true
	var issue := Loaded._build(jig)
	check(issue.is_empty(),"Build "+mode+" "+issue)
	if not issue.is_empty(): return jig
	plates.clear()
	starts.clear()
	for i in 2:
		var plate := jig.parts[8+i]
		var leg := jig.parts[1+i]
		var foot: InteractableObject = leg.get_meta(&"oem_rig").joints.back()
		var side := float(2*i-1)
		if mode in ["bare","loose","wide","overlap","asym","ballast"]:
			check(jig.system.remove(jig.installed[7+i]),"Release plate")
		match mode:
			"bare":
				plate.get_parent().remove_child(plate)
				plate.queue_free()
				continue
			"ballast":
				var pack := jig.parts[3]
				plate.global_transform = pack.global_transform.translated_local(Vector3(0,.323+.009+i*.018,0))
				jig.system.sync_body_transform(plate)
				issue = Loaded._join(jig,plate,pack if i==0 else jig.parts[8],plate.to_global(Vector3(.07*side,.023,0)))
			"wide","overlap":
				var offset := side*.105 if mode=="wide" else 0.
				var local := jig.datum.affine_inverse()*plate.global_transform
				plate.get_parent().remove_child(plate)
				plate.queue_free()
				plate = jig.make_part("flat_plate_500mm",local.origin+Vector3(offset,0,0),local.basis)
				issue = Loaded._join(jig,plate,foot,plate.to_global(Vector3(-offset,.023,.07)))
			"double":
				var local := jig.datum.affine_inverse()*plate.global_transform.translated_local(Vector3.UP*.018)
				var extra := jig.make_part("flat_plate_280mm",local.origin,local.basis)
				issue = Loaded._join(jig,extra,plate,extra.to_global(Vector3(0,.023,-.07)))
				plate = extra
			"asym":
				if i==0:
					plate.global_transform = plate.global_transform.translated_local(Vector3(-.067,0,.082))
					jig.system.sync_body_transform(plate)
				issue = Loaded._join(jig,plate,foot,plate.to_global(Vector3(0,.023,.07)))
		check(issue.is_empty(),mode+" bolt "+issue)
		plates.append(plate)
		starts.append(plate.global_position)
	source.reference_building = false
	return jig

func trial() -> void:
	var jig := prepare()
	if failures: return
	machine = world.machines.describe(jig.parts[0])
	body = machine.root
	vc = machine.cluster
	rig = machine.roles[&"leg"][0].get_meta(&"oem_rig")
	shoe = world.fastening.physics_root(rig.joints.back())
	origin = jig.parts[0].global_position
	heading = machine.forward.slide(Vector3.UP).normalized()
	floor_y = world.get_node("EngineeringTestHall").global_position.y
	for i in 120: await physics_frame
	if mode=="rebolt":
		check(jig.system.remove(jig.installed[7]),"Detach settled plate")
		for i in 12: await physics_frame
		var bolt := jig.system.create_round(FasteningTool.GRADES[1])
		var issue := jig.system.install(bolt,rig.datum.to_global(Vector3(.085,-.11,-.07)),rig.datum.global_basis.y,.17)
		check(bolt.a==rig.joints.back() and bolt.b==plates[0],"Real replacement fastener")
		check(issue.is_empty(),"Refit "+issue)
		if not issue.is_empty(): return
		machine = world.machines.describe(vc)
		body = machine.root
		shoe = world.fastening.physics_root(rig.joints.back())
		for i in 60: await physics_frame
	var state := PhysicsServer3D.body_get_direct_state(shoe.get_rid())
	var center := state.center_of_mass_local
	if mode in ["wide","overlap","flush","asym","double","rebolt"]:
		var expected: Vector3 = rig.datum.position - Vector3.UP*.040
		expected *= jig.system.uncombined_mass(shoe)
		for part in jig.system.connected_members(shoe):
			if part != shoe: expected += shoe.to_local(part.global_position)*jig.system.uncombined_mass(part)
		expected /= shoe.mass
		print("CENTROID ",mode," error mm ",1000.*center.distance_to(expected))
		if not OS.has_environment("MEASURE_PARENT"):
			check(center.distance_to(expected)<.0001,"Mass centroid on compounded sole")
		check(world.fastening.active_shapes(shoe).size()==(3 if mode=="double" else 2),"One active collision per material")
	print("RIG ",mode," ",machine.mass_kg," ",world.fastening.connections.size()," ",shoe.mass," ",shoe.inertia," ",center," shapes ",world.fastening.active_shapes(shoe).size()," ",shoe.global_transform.affine_inverse()*plates[0].global_transform if plates else "")
	check(world.optics.pilot.start(vc).is_empty(),"Pilot")
	if "engineering" in world.optics.pilot:
		key(KEY_M,true)
		key(KEY_M,false)
	await sample("idle",60)
	key(KEY_L,true)
	await sample("arm",30)
	key(KEY_L,false)
	for kick in [Vector3(.04,0,0),Vector3(0,0,-.08),Vector3(-.10,0,.04),Vector3(0,0,.11)]:
		body.apply_central_impulse(kick * machine.mass_kg)
		for i in 24: await physics_frame
	body.apply_central_impulse(Vector3.FORWARD*machine.mass_kg*.18)
	body.apply_torque_impulse(Vector3.RIGHT*machine.mass_kg*.035)
	await watch("bump")
	key(KEY_W,true)
	var forward := await sample("walk",180)
	key(KEY_W,false)
	if mode=="overlap":
		check(forward.self_hits>0,"Real shoe collision")
		if not OS.has_environment("MEASURE_PARENT"):
			check(absf(forward.distance)<.05 and world.robotics.gait.status.contains("Feet touching"),"Refuse interlocked step with reason")
	elif mode!="loose":
		check(forward.distance>.35,"Drive "+mode)
		check(forward.self_hits==0,"No interfering shoe contact "+mode)
	await watch("brake")
	world.optics.finish()
	machine.batteries[0].charge_wh = 0.
	body.apply_central_impulse(Vector3.RIGHT*machine.mass_kg*.07)
	var initial := await sample("off0",300)
	for i in [5,10]:
		var dark := await sample("off"+str(i),300)
		if not OS.has_environment("MEASURE_PARENT"):
			check(dark.rms<minf(.03,maxf(.001,initial.rms)),"Passive decay "+mode+str(i))
	check(not world.robotics.balancing(vc),"No active balance without power")

func watch(label: String) -> void:
	var early := await sample(label+"0",300)
	for i in [5,10]:
		var tail := await sample(label+str(i),300)
		if mode!="loose" and not (mode=="overlap" and OS.has_environment("MEASURE_PARENT")):
			check(tail.rms < .03 and tail.tilt < 1. and tail.rms < maxf(.003,early.rms),"Settle "+mode+label+str(i))

func sample(label: String,count: int) -> Dictionary:
	var start := vc.global_position
	var angle := Vector2.ZERO
	var energy := 0.
	var ground := 0
	var self_hits := 0
	var normal := Vector3.ZERO
	var contact := Vector3.ZERO
	var clearance := 0.
	var saturation := 0
	var cap := 0.
	var response := 0.
	var error := 0.
	var high := -INF
	var low := INF
	for i in count:
		await physics_frame
		var up := vc.global_basis.y
		angle = angle.max(Vector2(atan2(up.z,up.y),atan2(up.x,up.y)).abs()*180./PI)
		energy += body.angular_velocity.slide(Vector3.UP).length_squared()
		var state := PhysicsServer3D.body_get_direct_state(shoe.get_rid())
		var touched := false
		for j in state.get_contact_count():
			if state.get_contact_collider_object(j) in machine.roots:
				self_hits += 1
				continue
			if state.get_contact_local_normal(j).y<.75: continue
			if not touched:
				ground += 1
				normal = state.get_contact_local_normal(j)
				contact = state.get_contact_local_position(j)-origin
				touched = true
		var gait: Gait = world.robotics.gait
		cap = maxf(cap,gait.requested_torque.length())
		response = maxf(response,gait.last_torque.length())
		error = maxf(error,rig.error_deg)
		if rig.error_deg>=rad_to_deg(.5): saturation += 1
		var at: Vector3 = rig.datum.global_position
		var basis: Basis = rig.datum.global_basis
		var half := Vector2(.139,.205) if mode in ["bare","ballast","loose"] else Vector2(.25 if mode in ["wide","overlap"] else .14,.215)
		var sole := at
		if mode not in ["bare","ballast","loose"]: sole = plates[0].to_global(Vector3.UP*.009)
		clearance = maxf(clearance,sole.y-floor_y-absf(basis.x.y)*half.x-absf(basis.z.y)*half.y)
		low = minf(low,vc.global_position.y)
		high = maxf(high,vc.global_position.y)
	var drift := vc.global_position-start
	var rms := sqrt(energy/count)
	var travel := Vector2.ZERO
	if plates:
		for i in 2: travel[i] = plates[i].global_position.distance_to(starts[i])
	print("SOLE ",mode," ",label," ",angle," %.7f %.10f %.5f %.5f " % [rms,energy/count,clearance,high-low],
		drift," ",com()-origin," ",travel," ",ground,"/",count," ",self_hits," ",normal," ",contact,
		" %.2f %.2f %.2f %d " % [cap,response,error,saturation],rig.targets," ",rig.angles)
	return {"self_hits":self_hits,"distance":drift.dot(heading),"rms":rms,"tilt":maxf(angle.x,angle.y)}
