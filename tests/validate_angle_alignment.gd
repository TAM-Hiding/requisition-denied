extends "res://tests/validate_placement_alignment.gd"
## Compare the real preview on unchanged RD-022B and on the candidate.
var measure_only := "--baseline" in OS.get_cmdline_user_args()
var frame := Basis(Vector3.UP,deg_to_rad(31)) * Basis(Vector3.RIGHT,deg_to_rad(9))

func trial(recipe: String, flange: int, crosswise: bool, exercise: String) -> void:
	var center := Vector3(2.1,1.65,17.1)
	var custom := {}
	var rail: InteractableObject
	var reference := frame
	if exercise == "vehicle":
		var hall := world.get_node("EngineeringTestHall") as Node3D
		var origin := hall.to_global(Vector3(2.0,0.02,7.0))
		custom = await preload("res://tests/fixtures/rd022b/custom_vehicle.gd").new().build(world,origin)
		check(custom.ok,"Build the complete individually bolted Stage II chassis: "+str(custom.error))
		if not custom.ok: return
		rail = custom.frame[3]
		var root_body := world.fastening.physics_root(rail) as RigidBody3D
		var yaw := Basis(Vector3.UP,deg_to_rad(31))
		root_body.global_transform = Transform3D(yaw,origin-yaw*origin) * root_body.global_transform
		world.fastening.sync_body_transform(root_body)
		world.fastening.sync_probes()
		reference = rail.global_basis.orthonormalized()
		center = rail.global_position
	else:
		rail = stock(recipe,Transform3D(frame,center))
	var backing: InteractableObject
	var bolt: InstalledFastener
	if exercise == "assembly":
		backing = stock("flat_plate_500mm",Transform3D(frame,center-frame.y*0.018))
		bolt = world.fastening.create_round(FasteningTool.GRADES[1])
		var issue: String = world.fastening.install(bolt,center+frame.x*0.08+frame.y*0.11,-frame.y,0.24)
		check(issue.is_empty() and rail.assembly_root() == backing.assembly_root(),"Real bolted vehicle-frame member supplies its local reference: "+issue)
	var fixed_root := world.fastening.physics_root(rail) as RigidBody3D
	fixed_root.freeze = true
	var spot := center + reference.z * 0.025
	var approach := reference.y
	if exercise == "side":
		approach = -reference.z
		spot = center + reference.y*0.012
	elif exercise == "vehicle":
		spot = center + reference.x*0.09
	var ray := PhysicsRayQueryParameters3D.create(spot+approach*0.32,spot-approach*0.28,1)
	var hit := rail.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and FasteningSystem.logical_body(hit.collider,hit.shape) == rail,"Visible structural surface on "+recipe)
	if hit.is_empty(): return
	var normal: Vector3 = hit.normal
	var tangent := reference.x.slide(normal).normalized()
	var desired_long := tangent.cross(normal).normalized() if crosswise else tangent
	var desired := Basis(desired_long,normal,desired_long.cross(normal)) if flange == 1 else Basis(desired_long,normal.cross(desired_long),normal)
	var roll := 20.0 if exercise == "axis" else 3.7
	var yaw := 20.0 if exercise == "skew" else 3.7
	var pitch := 2.9 if exercise == "outside" else 0.9 if exercise in ["square","assembly"] else 0.0
	var initial := Basis(normal,deg_to_rad(yaw))*Basis(desired_long.cross(normal),deg_to_rad(pitch))*Basis(desired_long,deg_to_rad(roll))*desired
	if exercise == "end_on": initial = Basis(desired.z,PI/2) * desired
	var sight := normal*0.95 + tangent*1.45 + tangent.cross(normal)*(0.045 if exercise == "vehicle" else 0.48)
	if exercise == "vehicle":
		sight += normal*0.70
		actor.locomotion.request_posture(OtisLocomotion.Posture.PRONE)
		actor.camera.position = actor.locomotion.tuning.prone_eye
	var eye: Vector3 = hit.position + sight
	var part := stock("angle_iron_650mm",Transform3D(initial,hit.position+sight*0.20))
	if recipe == "angle_iron_1250mm" and flange == 1 and exercise == "square":
		var shapes := part.find_children("*","CollisionShape3D",false,false)
		var models := part.find_children("*","MeshInstance3D",false,false)
		check(shapes.size() == 2 and models.size() == 2,"Both real angle flanges have render and collision geometry.")
		for i in mini(shapes.size(),models.size()):
			var shape := shapes[i] as CollisionShape3D
			var mesh := models[i] as MeshInstance3D
			var size: Vector3 = shape.shape.size
			var bounds := AABB(-size/2,size)
			check((shape.transform * bounds).is_equal_approx(mesh.transform * mesh.get_aabb()),"Visible flange %d matches its real collider's local bounds." % (i+1))
	set_eye(eye,part.get_node("CollisionShape3D").global_position)
	check(p.begin_world(part), "Physical angle grip against "+recipe+": "+p.last_grab_feedback)
	if p.is_grabbing():
		set_eye(eye,hit.position)
		key(KEY_B)
		if exercise == "bypass": key(KEY_CTRL)
		var before_long := rad_to_deg(initial.x.angle_to(desired_long))
		var before_face := rad_to_deg(initial[flange].angle_to(normal))
		for tick in 60: p.update_preview(1.0/60)
		var final_long := rad_to_deg(part.global_basis.x.angle_to(desired_long))
		var final_face := rad_to_deg(part.global_basis[flange].angle_to(normal))
		print("%s %s flange%d %s | axis %.3f -> %.3f deg | face %.3f -> %.3f deg | %s" % [recipe,exercise,flange,"cross" if crosswise else "along",before_long,final_long,before_face,final_face,p.alignment.feedback])
		if not measure_only:
			match exercise:
				"axis":
					check(final_long < 0.06 and final_face > 18,"Capture the structural axis while preserving deliberate roll.")
				"skew":
					check(final_face < 0.06 and final_long > 19,"Capture the chosen flange while preserving deliberate skew.")
				"end_on":
					check(part.global_basis.is_equal_approx(initial),"Aimed end-on angle remains free without a nearby transverse or flange direction.")
				"outside":
					check(final_long > 4.6 and final_face > 4.6,"Deliberate out-of-band 4.7° angle stays free.")
				"bypass":
					check(part.global_basis.is_equal_approx(initial),"Ctrl preserves both physical flange and longitudinal directions.")
				_:
					check(final_long < 0.06 and final_face < 0.06,"Align the longitudinal axis and flange of "+recipe)
		if exercise == "axis" and not measure_only:
			var rolled := Basis(desired_long,deg_to_rad(20))*desired
			part.global_basis = Basis(normal,deg_to_rad(5.5))*rolled
			for tick in 60: p.update_preview(1.0/60)
			check(rad_to_deg(part.global_basis.x.angle_to(desired_long)) < 0.06,"The same longitudinal heading stays captured at 5.5°.")
			var released := Basis(normal,deg_to_rad(6.5))*rolled
			part.global_basis = released
			for tick in 60: p.update_preview(1.0/60)
			check(part.global_basis.is_equal_approx(released),"A 6.5° gesture releases the 4° + 2° longitudinal latch.")
		if not out_dir.is_empty() and not measure_only and (exercise == "vehicle" or (exercise == "square" and recipe == "angle_iron_1250mm")):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			ui._physics_process(1.0/60)
			if exercise == "vehicle":
				await photo("angle-frame",part.global_position,normal*1.45+tangent*0.25+Vector3.UP*0.91,true)
			else:
				await photo("flange-%d" % flange,part.global_position.lerp(hit.position,0.35),normal*0.65+tangent*0.72+tangent.cross(normal)*0.79,true)
		p.cancel()
	if bolt != null: world.fastening.remove(bolt)
	if backing != null: backing.queue_free()
	if custom.is_empty():
		rail.queue_free()
	else:
		for index in range(custom.bolts.size()-1,-1,-1): world.fastening.remove(custom.bolts[index])
		for member in custom.parts: member.queue_free()
	part.queue_free()
	await frames(2)

func run() -> void:
	out_dir = OS.get_environment("RD022C_ANGLE_FRAMES")
	if not out_dir.is_empty(): DirAccess.make_dir_recursive_absolute(out_dir)
	world = preload("res://scenes/facility.tscn").instantiate()
	world.load_approved_layout = false
	root.add_child(world)
	current_scene = world
	actor = world.get_node("Otis")
	p = actor.placement
	ui = world.get_node("InteractionUI")
	await frames(3)
	actor.set_physics_process(false)
	p.set_physics_process(false)
	for recipe: String in ["angle_iron_1250mm","flat_plate_750mm","square_tube_750mm","industrial_w12x50_30ft","channel_800mm"]:
		for flange in [1,2]:
			await trial(recipe,flange,flange==2,"square")
	await trial("flat_plate_750mm",2,true,"assembly")
	await trial("angle_iron_1250mm",2,false,"side")
	await trial("industrial_w12x50_30ft",1,true,"side")
	await trial("angle_iron_1250mm",1,false,"axis")
	await trial("channel_800mm",2,true,"axis")
	await trial("square_tube_750mm",1,false,"end_on")
	await trial("square_tube_750mm",2,false,"outside")
	await trial("square_tube_750mm",2,false,"skew")
	await trial("flat_plate_750mm",1,true,"bypass")
	await trial("custom transverse rail",1,false,"vehicle")
	print("Angle-stock physical alignment: %d checks, %d failures" % [checks,failed])
	world.queue_free()
	await frames(2)
	quit(int(failed>0))
