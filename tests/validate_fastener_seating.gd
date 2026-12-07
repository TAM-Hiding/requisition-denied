extends SceneTree

var lab := Node3D.new()
var system := FasteningSystem.new()
var failures := 0
var checks := 0
var serial := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)

func piece(pos: Vector3, size: Vector3, kg: float, fixed := false) -> InteractableObject:
	var body := InteractableObject.new()
	body.definition = ObjectDefinition.new()
	serial += 1
	body.definition.object_id = StringName("SEAT-%d" % serial)
	body.definition.mass_kg = kg
	body.definition.mobility = ObjectDefinition.Mobility.FIXED if fixed else ObjectDefinition.Mobility.MOVABLE
	body.position = pos
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	hit.name = "CollisionShape3D"
	body.add_child(hit)
	lab.add_child(body)
	body.gravity_scale = 0
	body.lock_rotation = false
	return body

func frame_pair(at: Vector3, gap: float, angle: float, fixed := false) -> Array[InteractableObject]:
	var a := piece(at + Vector3.UP*(0.020+gap),Vector3(0.18,0.04,0.16),2)
	var b := piece(at - Vector3.UP*0.020,Vector3(0.44,0.04,0.42),8,fixed)
	a.rotation.z = deg_to_rad(angle)
	system.sync_body_transform(a)
	system.sync_body_transform(b)
	return [a,b]

func separation(a: InteractableObject,b: InteractableObject) -> float:
	return b.global_basis.y.dot(a.to_global(Vector3.DOWN*0.02)-b.to_global(Vector3.UP*0.02))

func run() -> void:
	root.add_child(lab)
	current_scene = lab
	lab.add_child(system)
	var site := Vector3(0,2,0)
	for fixed: bool in [false,true]:
		site.x += 2.0
		var pair := frame_pair(site,0.006,2.0,fixed)
		var a := pair[0]
		var b := pair[1]
		var anchor := b.global_transform
		await physics_frame
		var before := separation(a,b)
		var issue := system.install(system.create_round(FasteningTool.GRADES[1]),site+Vector3.UP*0.45,Vector3.DOWN,1)
		var after := separation(a,b)
		var angle := rad_to_deg(a.global_basis.y.angle_to(b.global_basis.y))
		print("fixed %s, %.4f mm -> %.4f mm, 2 degrees -> %.4f degrees, issue [%s]" % [fixed,before*1000,after*1000,angle,issue])
		check(issue.is_empty() and absf(after)<0.0004 and angle < 0.025,"Real bore seats independent planar faces")
		check(b.global_transform.is_equal_approx(anchor),"Larger backing and fixed anchor retain their pose")
		var fitted := a.global_transform
		var count := system.installed_count()
		for offset: Vector2 in [Vector2(.05,0),Vector2(-.05,0),Vector2(0,.05),Vector2(0,-.05)]:
			var next := system.install(system.create_round(FasteningTool.GRADES[0]),site+Vector3(offset.x,0.45,offset.y),Vector3.DOWN,1)
			check(next.is_empty() and a.global_transform.is_equal_approx(fitted) and system.last_seating_mm == 0.0,
				"Additional fasteners never accumulate displacement")
		check(system.installed_count()==count+4,"Each secondary bolt retains its own grade and identity")
		for i in 10: await physics_frame
		check(a.linear_velocity.length()<0.0001 and b.linear_velocity.length()<0.0001 and a.angular_velocity.length()<0.0001,
			"Seating creates no uncommanded velocity")
	site.x += 2.0
	var obstruction_pair := frame_pair(site,0.006,2.0,true)
	# One unrelated 2 mm wall clips only the far edge's final 6 mm movement.
	var blocker := piece(site+Vector3(0.073,0.0025,0.050),Vector3(0.012,0.002,0.018),10,true)
	var old := obstruction_pair[0].global_transform
	var saved := system.installed_count()
	await physics_frame
	var round := system.create_round(FasteningTool.GRADES[1])
	var rejected := system.install(round,site+Vector3.UP*0.4,Vector3.DOWN,1)
	print("obstructed seating ",rejected)
	check(rejected.contains("SEATING BLOCKED") and system.installed_count()==saved and round.state==InstalledFastener.State.RECOVERED
		and obstruction_pair[0].global_transform.is_equal_approx(old),"A blocker prevents both seating and bolt consumption")
	blocker.queue_free()
	await physics_frame
	site.x += 2.0
	var angled := frame_pair(site,0.015,8.0,true)
	old = angled[0].global_transform
	await physics_frame
	check(system.install(system.create_round(FasteningTool.GRADES[0]),site+Vector3.UP*.45,Vector3.DOWN,1).is_empty()
		and angled[0].global_transform.is_equal_approx(old),"Deliberate 8 degree joint retains its actual angle")
	site.x += 2.0
	var wide := frame_pair(site,0.10,0,true)
	old = wide[0].global_transform
	await physics_frame
	check(not system.install(system.create_round(FasteningTool.GRADES[1]),site+Vector3.UP*.45,Vector3.DOWN,1).is_empty()
		and wide[0].global_transform.is_equal_approx(old),"Large air gaps remain invalid before seating")
	site.x += 2.0
	var unreachable := frame_pair(site,0.004,0.0,true)
	old = unreachable[0].global_transform
	await physics_frame
	check(not system.install(system.create_round(FasteningTool.GRADES[0]),site+Vector3.UP*.45,Vector3.DOWN,0.05).is_empty()
		and unreachable[0].global_transform.is_equal_approx(old),"No draw-in before reach validation")
	unreachable[0].set_meta(&"no_fasteners",true)
	check(not system.install(system.create_round(FasteningTool.GRADES[0]),site+Vector3.UP*.45,Vector3.DOWN,1).is_empty(),
		"Restricted material rejects before seating")
	site.x += 2.0
	var deep := piece(site+Vector3.UP*0.086,Vector3(0.18,0.16,0.16),2)
	piece(site-Vector3.UP*.02,Vector3(.32,.04,.32),10,true)
	await physics_frame
	old = deep.global_transform
	check(system.install(system.create_round(FasteningTool.GRADES[1]),site+Vector3.UP*.4,Vector3.DOWN,1)=="FASTENER TOO SHORT"
		and deep.global_transform.is_equal_approx(old),"Original shank penetration must fit before any pull-in")
	site.x += 2.0
	var top := piece(site+Vector3.UP*.026,Vector3(.18,.04,.16),8,true)
	var lower := piece(site-Vector3.UP*.020,Vector3(.23,.04,.21),2)
	var fixed_pose := top.global_transform
	await physics_frame
	check(system.install(system.create_round(FasteningTool.GRADES[0]),site+Vector3.UP*.45,Vector3.DOWN,1).is_empty()
		and absf(separation(top,lower)-FastenerSeating.FACE_CLEARANCE)<.00005 and top.global_transform.is_equal_approx(fixed_pose),
		"Movable secondary workpiece draws upward to a fixed primary")
	site.x += 2.0
	var island_pair := frame_pair(site,.006,0)
	var cap := piece(site+Vector3(.06,.053,0),Vector3(.04,.014,.10),1)
	var foot := piece(site+Vector3(.13,-.047,0),Vector3(.04,.014,.10),1)
	await physics_frame
	check(system.install(system.create_round(FasteningTool.GRADES[1]),cap.global_position+Vector3.UP*.1,Vector3.DOWN,1).is_empty()
		and system.install(system.create_round(FasteningTool.GRADES[1]),foot.global_position+Vector3.DOWN*.1,Vector3.UP,1).is_empty(),
		"Prepare independent, internally rigid islands with physical bolts")
	var upper_pose := island_pair[0].global_transform
	var lower_pose := island_pair[1].global_transform
	var join := system.install(system.create_round(FasteningTool.GRADES[1]),site+Vector3(-.05,.3,0),Vector3.DOWN,1)
	check(join.is_empty() and island_pair[0].global_transform.is_equal_approx(upper_pose)
		and island_pair[1].global_transform.is_equal_approx(lower_pose) and system.last_seating_mm==0.0,
		"Joining prebuilt islands preserves both rigid geometries without escalating a local correction")
	site.x += 3.0
	piece(site-Vector3.UP*.1,Vector3(2,.2,2),1000,true)
	var slab_panel := piece(site+Vector3(0,.020,-.026),Vector3(.30,.04,.04),2)
	var slab_back := piece(site+Vector3(0,.020,.020),Vector3(.40,.04,.04),8)
	for part: InteractableObject in [slab_panel,slab_back]:
		part.gravity_scale = 1.0
	for i in 45: await physics_frame
	var bench_install := system.install(system.create_round(FasteningTool.GRADES[1]),slab_panel.global_position+Vector3.FORWARD*.23,Vector3.BACK,1)
	print("Resting slab [%s], final face separation %.4f mm; root height %.6f/%.6f" % [bench_install,(slab_back.global_position.z-slab_panel.global_position.z-.04)*1000,slab_panel.global_position.y,slab_back.global_position.y])
	check(bench_install.is_empty() and absf((slab_back.global_position.z-slab_panel.global_position.z)-0.0402)<0.00005,
		"A resting workpiece draws horizontally along its supporting slab without penetrating it")
	lab.queue_free()
	await process_frame
	print("RD-022B fastener seating: %d checks, %d failures" % [checks,failures])
	quit(int(failures > 0))
