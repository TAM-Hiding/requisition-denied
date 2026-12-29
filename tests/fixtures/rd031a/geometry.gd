extends "res://tests/validate_storage_cells.gd"
## Isolated design and Jolt checks. Runtime and UI cases also exercise
## the generated Facility and private test checkpoint.
const Plan = preload("res://scripts/builder/plan.gd")
const Shell = preload("res://scripts/builder/shell.gd")
const OTIS = preload("res://scenes/otis.tscn")

func design() -> Dictionary:
	var doc := Plan.blank()
	var store := Plan.room("b",9.2,0)
	store.yaw = PI/2
	doc.rooms = [Plan.room("a",0,0,12,9),store]
	var vent := Plan.link("intake","a","b","E",0,1.2,1.2,"vent")
	vent.sill = 3.6
	var glass := Plan.link("glass","a","b","E",2.43,.85,.7,"window")
	glass.sill = 3.5
	doc.links = [Plan.link("freight","a","b","E"),vent,glass]
	var duct := Plan.item("duct","duct","a",4.9,3.6,0,1.2,1.2,2.2)
	duct.yaw = PI/2
	doc.items = [duct,Plan.item("bend","bend","b",0,3.6,-2.4,1.2,1.2,1.2),
		Plan.item("inspection","landing","a",-4.35,2.8,3,3,.2,3),
		Plan.item("stairs","stair","a",-4.35,0,-.75,1.5,3,4.5),
		Plan.item("lamp","light","a",0,5.5,0,1.5,.12,.4),
		Plan.item("guard","rail","a",-4.35,3,4.3,2.4,1.1,.08)]
	return doc

func document_cases(doc:Dictionary) -> void:
	check(Plan.validate(doc)=="","Rotated store · "+Plan.validate(doc))
	check(Plan.overlap(doc)=="","Shared boundary")
	check(Plan.neighbor(doc,"a","E")=="b","Resolve facing after quarter turn")
	check(Plan.neighbor(doc,"b","N")=="a","Inverse face")
	check(Plan.portal(doc,doc.links[0]).origin.distance_to(Vector3(6.1,0,0))<.0001,"One wall datum")
	var moving := doc.duplicate(true)
	var old_bend := Plan.pose(moving,moving.items[1]).origin
	var old_stairs := Plan.pose(moving,moving.items[3]).origin
	check(Plan.resize(moving,"a","E",.25)=="","Editable shared plane")
	check(is_equal_approx(moving.rooms[0].w,12.25) and is_equal_approx(moving.rooms[1].d,5.75),"Both clear depths updated")
	check(Plan.pose(moving,moving.items[3]).origin.distance_to(old_stairs)<.001,"Unaffected stairs remain surveyed")
	check(Plan.pose(moving,moving.items[1]).origin.distance_to(old_bend+Vector3.RIGHT*.25)<.001,"Attached bend moves")
	check(is_equal_approx(moving.items[0].d,2.45),"Duct grows to meet wall")
	var prior := JSON.stringify(moving)
	check(Plan.resize(moving,"a","N",-3)!="" and JSON.stringify(moving)==prior,"Dependent opening veto is atomic")
	var points := Plan.snaps(moving)
	for label in ["Opening centre","Upper stair datum","Lower stair datum","Duct end","Floor centre","S edge midpoint"]:
		check(points.any(func(s):return s.label==label),"Dynamic target "+label)
	var ports := Plan.snaps(doc,true)
	check(ports.filter(func(t):return t.label=="Vent mouth" and t.occupied).size()==2,"Duct and bend register both wall mouths")
	check(ports.any(func(t):return t.label=="Upper stair datum" and t.occupied),"Upper landing is joined")
	var advisory := Plan.access_issues(doc)
	check(advisory.any(func(a):return a.message.contains("without a guard")),"Open platform edge warning")
	check(not advisory.any(func(a):return a.message.contains("lacks full landing")),"Supported stair entry")
	var low := doc.duplicate(true)
	low.items.append(Plan.item("girder","beam","a",-4.35,3.8,1.25,2,.18,1.2))
	check(Plan.access_issues(low).any(func(a):return a.message.contains("headroom")),"Low girder reported")
	var invalid := doc.duplicate(true)
	invalid.rooms[1].x -= .6
	check(Plan.validate(invalid)!="" and Plan.overlap(invalid)!="","Cannot pair overlapping rooms")
	invalid = doc.duplicate(true)
	invalid.links.append(Plan.link("too_close","b","a","N",0,1,2.0,"opening"))
	check(Plan.validate(invalid).contains("overlap"),"A second owner cannot occupy a used port")
	invalid = doc.duplicate(true)
	invalid.links[0].travel = .95
	check(Plan.validate(invalid).contains("short by"),"Travel diagnosis")
	invalid = doc.duplicate(true)
	invalid.links[0].b = ""
	check(Plan.validate(invalid)=="","Unpaired draft accepted")
	invalid.links[0].b = "lost"
	check(Plan.validate(invalid)!="","Dangling link rejected")
	for pair in [["w",NAN],["h",INF],["d",0],["floor","unknown"],["id","b"],["id","../unsafe"],["yaw",[]]]:
		invalid = doc.duplicate(true)
		invalid.rooms[0][pair[0]] = pair[1]
		check(Plan.validate(invalid)!="","Malformed room "+pair[0])
	var stacked := Plan.blank()
	stacked.floors.append({"id":"high","name":"Level 3","y":3.0})
	stacked.rooms = [Plan.room("low",0,0,6,6,2.5),Plan.room("top",0,0,6,6,2.5,"high")]
	check(Plan.validate(stacked)=="" and Plan.overlap(stacked)=="","Independent stacked footprints")
	check(Plan.frame(stacked,"top").origin.y==3,"Survey resolves once")
	stacked.rooms[0].h = 6
	check(Plan.overlap(stacked)!="","Upper room intercepts lower envelope")
	stacked.rooms[1].x = 6.2
	stacked.links = [Plan.link("upper","low","top","E",0,1.8,2.25,"opening")]
	check(Plan.validate(stacked).contains("sill"),"Wrong elevation rejected")
	stacked.links[0].sill = 3
	check(Plan.validate(stacked)=="","Paired high-level opening")

func cross_wall(z:float, y:float) -> Dictionary:
	return ray(Vector3(5.8,y,z),Vector3(6.4,y,z))

func doorway(doors:Dictionary) -> void:
	var door:Node3D = doors.freight
	check(not door.opened and not cross_wall(.13,1).is_empty(),"Closed leaf")
	check(door.toggle(),"Open request")
	await frames(90)
	check(door.opened and not door.moving,"Open leaf state")
	for z in [-1.19,0,1.19]:
		for y in [.03,2.985]:
			check(cross_wall(z,y).is_empty(),"Clear freight aperture %s × %s" % [z,y])
	check(not cross_wall(1.23,1).is_empty(),"Steel pocket")
	check(not cross_wall(0,3.25).is_empty(),"Head framing")
	check(not cross_wall(2.43,3.85).is_empty(),"Glazed aperture remains solid")
	check(cross_wall(0,4.2).is_empty(),"Vent clear")
	for x:float in [5.9,6.01,6.10,6.19,6.3]:
		var floor_hit := ray(Vector3(x,.32,.2),Vector3(x,-.05,.2))
		check(not floor_hit.is_empty() and absf(floor_hit.position.y)<.002,"Flush floor at %.2f"%x)
	var gauge := BoxShape3D.new()
	gauge.size = Vector3(.25,1,2.55)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = gauge
	query.transform.origin = Vector3(5.6,.65,0)
	query.motion = Vector3.RIGHT
	var sweep := otis.get_world_3d().direct_space_state.cast_motion(query)
	check(sweep[0]<.6,"2.55 m load must strike jamb")
	gauge.size.z = 2.3
	sweep = otis.get_world_3d().direct_space_state.cast_motion(query)
	check(sweep[0]>.99,"2.30 m load clears")
	otis.position = Vector3(5,.02,0)
	otis.rotation.y = -PI*.5
	await frames(8)
	check(await walk_to(facility.get_node("Feature_freight"),&"move_forward",1.1,true),"Otis crosses")
	check(await walk_to(facility.get_node("Feature_freight"),&"move_back",-1.05,false),"Otis returns")
	await frames(20)
	check(door.toggle(),"Close request")
	await frames(90)
	check(not door.opened and not cross_wall(.45,1.25).is_empty(),"Door closed")
	check(door.toggle(),"Reopen")
	await frames(90)
	var crate := RigidBody3D.new()
	crate.position = Vector3(5.25,.24,0)
	crate.mass = 110
	crate.lock_rotation = true
	var shape := BoxShape3D.new()
	shape.size = Vector3(.45,.45,1.25)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	crate.add_child(collider)
	facility.add_child(crate)
	await frames(8)
	crate.apply_central_impulse(Vector3.RIGHT*crate.mass*6.0)
	crate.constant_force = Vector3.RIGHT*crate.mass*9.8
	var min_y := 1.0
	var blocked_close := false
	for n in 42:
		await physics_frame
		if crate.position.x>6.55:
			crate.constant_force = Vector3.ZERO
		if absf(crate.position.x-6.1)<.08 and not blocked_close:
			blocked_close = not door.toggle()
		min_y = minf(min_y,crate.position.y)
	print("110 kg load · ",crate.position," · lowest base ",min_y-.225," · refused close ",blocked_close)
	check(blocked_close and door.opened,"Door obstruction")
	check(crate.position.x>6.5 and min_y>.20,"Loaded seam continuous")
	crate.queue_free()
	await frames(3)

func check_interrupted_door(door:Node3D) -> void:
	check(door.toggle(),"Start closing clear doorway")
	await frames(7)
	otis.position = Vector3(6.1,.01,0)
	otis.velocity = Vector3.ZERO
	await frames(90)
	check(door.opened and not door.moving,"Otis arriving during closure reverses leaves")
	check(cross_wall(.8,1).is_empty(),"Interrupted opening remains clear")

func check_owner() -> void:
	# Offset rooms meet along 1.5 m of wall with a 300 mm gap between
	# inside faces. Two nominal 200 mm shells must not overlap there.
	var pair := Plan.blank()
	pair.rooms = [Plan.room("alpha",0,0),Plan.room("beta",6.3,4.5)]
	pair.links = [Plan.link("outside","alpha","","N",0,1.5,1,"window")]
	pair.links[0].sill = 1
	check(Plan.validate(pair)=="" and Plan.overlap(pair)=="","Offset free bay with exterior glass")
	check(Plan.neighbor(pair,"alpha","E",2.)=="","Physical wall fill cannot pair offset ports")
	var section := Node3D.new()
	facility.add_child(section)
	Shell.build(section,pair)
	await frames(4)
	var gauge := SphereShape3D.new()
	gauge.radius = .015
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = gauge
	query.transform.origin = Vector3(3.15,1,2)
	var hits := otis.get_world_3d().direct_space_state.intersect_shape(query)
	check(hits.size()==1 and hits[0].collider.get_meta("design_id")=="alpha","One shared wall owner for offset skins")
	var glass := ray(Vector3(0,1.5,-2.9),Vector3(0,1.5,-3.3))
	check(not glass.is_empty() and glass.collider.get_meta("design_id")=="outside","Exterior window is solid glass")
	section.free()

func climb() -> void:
	otis.position = Vector3(-4.35,.018,-3.92)
	otis.rotation.y = PI
	otis.velocity = Vector3.ZERO
	await frames(8)
	var reached := await walk_to_long()
	print("Landing · ",otis.position)
	check(reached and absf(otis.position.y-3)<.04,"Otis climbed to +3 m support")

func walk_to_long() -> bool:
	Input.action_press("move_forward")
	for tick in 240:
		await physics_frame
		if otis.position.z>2.25:
			Input.action_release("move_forward")
			return true
	Input.action_release("move_forward")
	return false

func fly() -> void:
	var probe := ObservationProbe.new()
	var definition := ObjectDefinition.new()
	definition.object_id = "OP-geometry"
	definition.mobility = ObjectDefinition.Mobility.CARRYABLE
	definition.mass_kg = ObservationProbe.NOMINAL_MASS
	probe.definition = definition
	probe.position = Vector3(3.5,4.2,0)
	var shape := SphereShape3D.new()
	shape.radius = ObservationProbe.RADIUS
	var collider := CollisionShape3D.new()
	collider.name = "CollisionShape3D"
	collider.shape = shape
	probe.add_child(collider)
	facility.add_child(probe)
	check(probe.launch(),"OP/01 deployed")
	probe.set_command(Vector3.RIGHT,true)
	for i in 260:
		await physics_frame
		if probe.position.x>6.73: break
	print("OP/01 elbow · ",probe.position)
	check(probe.position.x>6.72 and probe.position.x<7.4,"Probe crossed dividing plane")
	probe.set_command(Vector3.FORWARD,true)
	await frames(88)
	print("OP/01 discharge · ",probe.position)
	check(probe.position.z<-.9 and probe.position.x>6.25 and absf(probe.position.y-4.2)<.15,
		"OP/01 passed physical duct elbow")
	probe.queue_free()
	await frames(2)

func run() -> void:
	var doc := design()
	document_cases(doc)
	facility = Node3D.new()
	facility.name = "Shell"
	root.add_child(facility)
	current_scene = facility
	var doors := Shell.build(facility,doc)
	otis = OTIS.instantiate()
	otis.position = Vector3(0,.05,0)
	facility.add_child(otis)
	if DisplayServer.get_name()=="headless":
		otis.locomotion.free()
		otis.locomotion = HeadlessLocomotion.new()
		otis.add_child(otis.locomotion)
	else: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await frames(5)
	await doorway(doors)
	await check_interrupted_door(doors.freight)
	await climb()
	await fly()
	for id in ["freight","intake","glass"]: facility.get_node("Feature_"+id).free()
	facility.get_node("Feature_a").free()
	facility.get_node("Feature_b").free()
	var section := Node3D.new()
	facility.add_child(section)
	doc.items = []
	doc.links = [Plan.link("replacement","b","a","N",1.45,1.4,2.35,"opening")]
	check(Plan.validate(doc)=="","Reversed ownership")
	Shell.build(section,doc)
	await frames(3)
	check(not cross_wall(0,1).is_empty(),"Old opening closed")
	check(cross_wall(-1.45,1).is_empty(),"New opening cuts both sides")
	section.free()
	section = Node3D.new()
	facility.add_child(section)
	doc.links.clear()
	Shell.build(section,doc)
	await frames(3)
	check(not cross_wall(-1.45,1).is_empty(),"Removed opening leaves no gap")
	section.free()
	await check_owner()
	facility.queue_free()
	await frames(8)
	print("RD-031A architecture · %d checks · %d failures"%[checks,failures])
	quit(int(failures>0))
