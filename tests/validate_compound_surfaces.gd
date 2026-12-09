extends "res://tests/validate_industrial_lifts.gd"

var recipes := {}
var system: FasteningSystem
var matrix := {}
var output := ""
var baseline := false
var custom_jig := "res://tests/fixtures/rd022b/custom_vehicle.gd"
var photo_dir := OS.get_environment("RD_COMPOUND_PHOTOS")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--metrics="):
			output=arg.trim_prefix("--metrics=")
		if arg.begins_with("--custom-jig="):
			custom_jig=arg.trim_prefix("--custom-jig=")
		if arg=="--baseline":
			baseline=true
	facility=preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene=facility
	while not facility.world_ready:
		await physics_frame
	hall=facility.get_node("EngineeringTestHall")
	crane=facility.overhead_crane
	system=facility.fastening
	supply=facility.scrap_supply
	for entry: Dictionary in supply.catalog:
		recipes[entry.recipe]=entry
	if "--photo" in OS.get_cmdline_user_args():
		await frame_case("square_tube_750mm",3,"free")
		quit(int(failures>0))
		return
	await frame_case("flat_bar_650mm",1)
	for profile in ["flat_bar_650mm","square_tube_750mm","angle_iron_650mm","round_tube_800mm"]:
		await frame_case(profile,2)
		await frame_case(profile,3)
	await frame_case("square_tube_750mm",3,"free")
	await frame_case("flat_bar_650mm",3,"side")
	await frame_case("square_tube_750mm",3,"neighbors")
	await frame_case("square_tube_750mm",3,"slide")
	await frame_case("square_tube_750mm",3,"drop")
	await inheritance()
	await fixed_foundation()
	await vehicle_deck()
	await custom_deck()
	if not output.is_empty():
		var file:=FileAccess.open(output,FileAccess.WRITE)
		file.store_string(JSON.stringify(matrix,"  ")+"\n")
	facility.free()
	await process_frame
	print("RD-022B compound contact: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func article(recipe: String, pose: Transform3D) -> InteractableObject:
	var part:=supply.create_article(recipes[recipe],supply.next_id,pose)
	part.lock_rotation=false
	system.sync_body_transform(part)
	return part

func frame_case(profile: String, count: int, kind := "fixed") -> void:
	var orientation:=Basis(Vector3.UP,0.31)
	if kind=="side":
		orientation=orientation*Basis(Vector3.RIGHT,PI/2)
	var datum:=Transform3D(orientation,Vector3(-2.3,0.011,9.5))
	if kind=="side":
		datum.origin.y=0.75
	var base:=article("flat_plate_750mm",datum)
	if kind!="free":
		base.set_mobility(ObjectDefinition.Mobility.FIXED)
	var rails: Array[InteractableObject]=[]
	var bolts: Array[InstalledFastener]=[]
	var points:=PackedVector3Array()
	var profile_size: Vector3=recipes[profile].size
	var h:=profile_size.y
	var flip:=Basis(Vector3.RIGHT,PI) if profile.begins_with("angle") else Basis.IDENTITY
	for i in count:
		var z:=lerpf(-0.13,0.13,float(i)/(count-1) if count>1 else 0.5)
		var rail:=article(profile,datum*Transform3D(flip,Vector3(0,0.009+h/2,z)))
		var drill_z:=0.0
		if profile.begins_with("square"):
			drill_z=profile_size.z/2-ScrapCatalog.WALL/2
		if profile.begins_with("angle"):
			drill_z=profile_size.z/2-ScrapCatalog.WALL/2
		var origin:=datum*Vector3(0.23,0.009+h+0.006,z+drill_z)
		# Round top is faceted. Drill from underneath the thin base into
		# the tube, so the primary's square face defines the drill axis.
		var direction:=-datum.basis.y
		if profile.begins_with("round"):
			origin=datum*Vector3(0.23,-0.017,z)
			direction=datum.basis.y
		var bolt:=system.create_round(FasteningTool.GRADES[1])
		var issue:=system.install(bolt,origin,direction,0.15)
		check(issue.is_empty(),"Install actual frame rail "+profile+" "+issue)
		if not issue.is_empty():
			return
		bolts.append(bolt)
		rails.append(rail)
		for x in [-0.12,0.0,0.12]:
			points.append(Vector3(x,0.009+h,z))
	var all_shapes_match:=true
	var max_owner_error:=0.0
	var top_error:=0.0
	for rail in rails:
		var expected:= -INF
		var visual_top:= -INF
		for source in system.active_shapes(rail):
			var found:=false
			for copy in system._copies:
				if copy.get_meta(&"fastener_body",null)==rail and copy.shape==source.shape:
					found=true
					max_owner_error=maxf(max_owner_error,copy.global_position.distance_to(source.global_position))
					all_shapes_match = all_shapes_match and copy.global_basis.is_equal_approx(source.global_basis)
					break
			all_shapes_match = all_shapes_match and found
			for v: Vector3 in source.shape.get_debug_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				expected=maxf(expected,(datum.affine_inverse()*source.to_global(v)).y)
		for node in rail.get_children():
			if node is MeshInstance3D:
				for surface in node.mesh.get_surface_count():
					for v: Vector3 in node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
						visual_top=maxf(visual_top,(datum.affine_inverse()*node.to_global(v)).y)
		top_error=maxf(top_error,absf(expected-visual_top))
	check(all_shapes_match and max_owner_error<0.00005 and top_error<0.00005,"Original collision owners and rendered top surface agree")
	var key:="%s_%d_%s" % [profile,count,kind]
	var xoffset:= -0.16 if kind=="neighbors" else 0.0
	var face_y:=0.009+h
	var gap:=0.040 if kind=="drop" else 0.002
	var plate:=article("flat_plate_280mm",datum*Transform3D(Basis.IDENTITY,Vector3(xoffset,face_y+0.009+gap,0)))
	var second: InteractableObject
	if kind=="neighbors":
		second=article("flat_plate_280mm",datum*Transform3D(Basis.IDENTITY,Vector3(0.16,face_y+0.011,0)))
		points=points.duplicate()
		for i in points.size():
			points[i].x+=xoffset
	if kind=="side":
		plate.gravity_scale=0
		plate.constant_force=-datum.basis.y*plate.mass*9.8
	if kind=="slide":
		plate.linear_velocity=datum.basis.x*0.18
	await measure(key,plate,base,points,rails[0],kind)
	matrix[key].max_copy_origin_error_mm=max_owner_error*1000
	matrix[key].render_collision_top_error_mm=top_error*1000
	if second:
		var other_points:=points.duplicate()
		for i in other_points.size():
			other_points[i].x+=0.32
		await measure(key+"_right",second,base,other_points,rails[0],kind)
	if not photo_dir.is_empty() and kind=="free":
		await photo(base,face_y,key)
	plate.queue_free()
	if second:
		second.queue_free()
	for bolt in bolts:
		system.remove(bolt)
	for rail in rails:
		rail.queue_free()
	base.queue_free()
	await frames(3)

func measure(key: String, plate: InteractableObject, base: InteractableObject, points: PackedVector3Array, rail: InteractableObject, kind: String) -> void:
	var worst:=0.0
	var gap:=0.0
	var rest_min:=INF
	var rest_max:=-INF
	var settle:=0
	var slept:=-1
	var relative:=base.to_local(plate.global_position)
	var contact_root:=system.physics_root(base)
	var support_origin:=base.global_position
	for tick in 180:
		await physics_frame
		var face:=base.global_transform.affine_inverse()*plate.global_transform
		var normal:=face.basis.y
		var bottom:=face*(Vector3.DOWN*0.009)
		gap=INF
		for point in points:
			var sep:float=normal.dot(bottom-point)/normal.y
			var hit:=face.affine_inverse()*(point+Vector3.UP*sep)
			if absf(hit.x)<=0.14001 and absf(hit.z)<=0.21501:
				gap=minf(gap,sep)
		if not is_finite(gap):
			check(false,key+" plate left the test supports")
			return
		worst=minf(worst,gap)
		if absf(gap)>0.002:
			settle=tick+1
		if tick>=150:
			rest_min=minf(rest_min,gap)
			rest_max=maxf(rest_max,gap)
		if slept<0 and plate.sleeping:
			slept=tick
	var shift:=base.to_local(plate.global_position)-relative
	var row:={"peak_depth_mm":-1000*worst,"settled_gap_mm":gap*1000,"final_swing_mm":1000*(rest_max-rest_min),"outside_2mm_last_s":settle/60.0,"sleep_s":slept/60.0 if slept>=0 else -1.0,
		"in_plane_travel_mm":1000*Vector2(shift.x,shift.z).length(),"support_travel_mm":1000*base.global_position.distance_to(support_origin),"root_reports":contact_root.max_contacts_reported if contact_root is RigidBody3D else 0,"loose_reports":plate.max_contacts_reported,"rail_reports":rail.max_contacts_reported}
	matrix[key]=row
	print(key," ",row)
	if not baseline:
		check(row.peak_depth_mm<=2.0,key+" peak transient depth within 2 mm")
		check(absf(row.settled_gap_mm)<=2.0 and row.final_swing_mm<0.6,key+" settled face within 2 mm")
	check(not plate.fastened and (rail==base or system.physics_root(rail)==contact_root),key+" separate plate supported by the real compound")

func vehicle_deck() -> void:
	var vehicle:=VehicleReference.build(supply)
	check(vehicle.ok,"Physical reference vehicle build "+vehicle.error)
	if not vehicle.ok:
		return
	await frames(60)
	var deck: InteractableObject=vehicle.plates[2]
	var plate:=article("flat_plate_280mm",deck.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,0.020,0)))
	var points:=PackedVector3Array()
	for x in [-0.139,0.0,0.139]:
		for z in [-0.214,0.0,0.214]:
			points.append(Vector3(x,0.009,z))
	await measure("powered_vehicle",plate,deck,points,deck,"vehicle")
	var left: VehicleModule=vehicle.eyes[0]
	var right: VehicleModule=vehicle.eyes[1]
	var center:=BridgeCrane.eye_marker(left).global_position.lerp(BridgeCrane.eye_marker(right).global_position,0.5)
	await stage_empty_hook(center)
	var issue:=crane.attach_load(left,left.global_position,right,right.global_position)
	check(issue.is_empty(),"Actual bridle picks up loaded vehicle "+issue)
	if not issue.is_empty():
		return
	crane.adjust_hook_steps(10.0,false)
	await measure("suspended_vehicle",plate,deck,points,deck,"suspended")

func inheritance() -> void:
	# A solid 20 ft flat has no hollow-section contact flag of its own.
	var heavy:=article("industrial_flat_20ft",Transform3D(Basis.IDENTITY,Vector3(-1,0.00635,10.8)))
	var tube:=article("square_tube_400mm",heavy.global_transform*Transform3D(Basis(Vector3.UP,PI/2),Vector3(0,0.05135,0)))
	var pos:=heavy.to_global(Vector3(0.039,0.104,0))
	var bolt:=system.create_round(FasteningTool.GRADES[1])
	var issue:=system.install(bolt,pos,Vector3.DOWN,0.14)
	check(issue=="","Heavy solid and hollow stock form a real island: "+issue)
	if issue!="":
		return
	check(system.physics_root(tube)==heavy and tube.max_contacts_reported==1,"Real solid stock owns the protected follower")
	if not baseline:
		check(heavy.max_contacts_reported==1 and not heavy.contact_monitor,"Solver root inherits protected follower contact behavior")
	system.rebuild()
	if not baseline:
		check(heavy.max_contacts_reported==1,"Rebuilding preserves inherited root contact reporting")
	check(system.remove(bolt),"Normal bolt extraction separates compound members")
	check(heavy.max_contacts_reported==0 and tube.max_contacts_reported==1,"Disassembly returns both individual contact settings")
	heavy.queue_free()
	tube.queue_free()
	await frames(3)

func photo(base: InteractableObject, face_y: float, key: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	var panel:=facility.get_node("InteractionUI") as CanvasLayer
	panel.hide()
	var cam:=Camera3D.new()
	cam.near=0.008
	cam.fov=38
	facility.add_child(cam)
	cam.global_position=base.to_global(Vector3(0.34,face_y+0.10,0.58))
	cam.look_at(base.to_global(Vector3(0,face_y-0.018,0)))
	cam.make_current()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(photo_dir.path_join(key+".webp"),false,0.94)
	cam.queue_free()
	panel.show()

func custom_deck() -> void:
	var fixture=load(custom_jig).new()
	var custom: Dictionary=await fixture.build(facility,hall.to_global(Vector3(2,0.015,5)))
	check(custom.ok,"Player-built Stage II frame and three deck plates: "+custom.error)
	if not custom.ok:
		return
	await frames(60)
	var deck:=custom.plates[2] as InteractableObject
	var plate:=article("flat_plate_280mm",deck.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,0.020,0)))
	var points:=PackedVector3Array()
	for x in [-0.139,0.0,0.139]:
		for z in [-0.214,0.0,0.214]:
			points.append(Vector3(x,0.009,z))
	await measure("custom_stage_ii",plate,deck,points,deck,"vehicle")

func fixed_foundation() -> void:
	# True static scenery owns the solver island when bolted to a foundation.
	var bed:=StaticBody3D.new()
	var block:=BoxShape3D.new()
	block.size=Vector3(1,0.12,0.6)
	var shape:=CollisionShape3D.new()
	shape.shape=block
	bed.add_child(shape)
	facility.add_child(bed)
	bed.global_position=Vector3(-2.3,0.1,9.5)
	system.sync_body_transform(bed)
	var rail:=article("square_tube_750mm",bed.global_transform.translated_local(Vector3.UP*0.105))
	var origin:=rail.to_global(Vector3(0.24,0.051,0.039))
	var bolt:=system.create_round(FasteningTool.GRADES[1])
	var issue:=system.install(bolt,origin,Vector3.DOWN,0.15)
	check(issue.is_empty(),"Hollow stock bolts to a static foundation: "+issue)
	if not issue.is_empty():
		return
	check(system.physics_root(rail)==bed,"Foundation is the actual solver root")
	if not baseline:
		check(PhysicsServer3D.body_get_max_contacts_reported(bed.get_rid())==1,"Static solver root inherits its member's contact mode")
	# A plain unflagged box rests on the built rail face.
	var loose:=article("solid_block_130mm",rail.global_transform.translated_local(Vector3.UP*0.0895))
	var worst:=0.0
	var final_gap:=0.0
	for tick in 120:
		await physics_frame
		var relative:=rail.global_transform.affine_inverse()*loose.global_transform
		final_gap=INF
		for x in [-0.063,0.063]:
			for z in [-0.04,0.04]:
				var bottom:=relative*(Vector3.DOWN*0.0425)
				var distance:=relative.basis.y.dot(bottom-Vector3(x,0.045,z))/relative.basis.y.y
				final_gap=minf(final_gap,distance)
		worst=minf(worst,final_gap)
	matrix["loose_block_on_static_compound"]={"peak_depth_mm":-1000*worst,"settled_gap_mm":1000*final_gap}
	if not baseline:
		check(absf(final_gap)<0.002 and worst> -0.002,"Independent solid block rests flush on static compound")
	check(system.remove(bolt) and PhysicsServer3D.body_get_max_contacts_reported(bed.get_rid())==0,"Extracting the bolt restores the original static reporting mode")
	loose.queue_free()
	rail.queue_free()
	bed.queue_free()
	await frames(3)
