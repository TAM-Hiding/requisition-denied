extends "res://tests/fixtures/rd030b/gait.gd"
## Bench with a fixed service flange, real hinges, gravity and a physical
## stroke stop. No pilot assistance or body transform writes during travel.
const MeshCapture := preload("res://tests/fixtures/rd030b76/mesh_capture.gd")
var output := OS.get_environment("RD77_MODELS")

func record(article: VehicleModule,name: String) -> void:
	if output.is_empty(): return
	var pose := Transform3D(Basis.IDENTITY,article.global_position)
	check(MeshCapture.save(output.path_join(name+".json"),[article],pose)==OK,"Capture "+name)

func bench(row: Dictionary) -> VehicleModule:
	var article := VehicleModule.new()
	var hand: int = row.handedness
	article.definition = ObjectDefinition.new()
	article.definition.object_id = row.recipe
	article.definition.mobility = ObjectDefinition.Mobility.MOVABLE
	article.definition.mass_kg = row.mass
	article.set_meta(&"stock_recipe",row.recipe)
	article.configure(row)
	article.position = Vector3(0,2.,0)
	article.basis = Basis(Vector3.UP*hand,Vector3.RIGHT*hand,Vector3.FORWARD) if row.kind=="arm" else Basis(Vector3.RIGHT,PI)
	if row.kind=="fork": article.basis = Basis.IDENTITY
	root.add_child(article)
	article.freeze = true
	return article

func run() -> void:
	var variants := {}
	var deflections := {}
	for entry in OemLimbs.wayfarer_arms()+OemLimbs.starter_arms()+OemLimbs.wayfarer_legs()+OemLimbs.spring_legs()+OemCatalog.Fork.entries():
		var body := bench(entry)
		var rig: Dictionary = body.get_meta(&"oem_rig")
		var kg := body.mass
		for link in rig.joints:
			kg += link.mass
			check(link.shape_find_owner(0)>=0 and not link.freeze,"Physical link "+entry.recipe)
		check(absf(kg-entry.mass)<.001,"Full mass "+entry.recipe)
		check(rig.datum.get_parent()==rig.joints.back(),"Physical terminal "+entry.recipe)
		if entry.kind=="arm":
			check(rig.family==entry.arm_family and body.service_class()==1,"Class I "+entry.recipe)
			check(rig.joints.size()==3 and rig.has("swing"),"Service flange "+entry.recipe)
			if rig.family=="GA-1":
				check(rig.hoist.global_position.y>rig.fairlead.global_position.y and rig.fairlead.global_position.y>body.position.y,"Separate lifting and retrieval exits")
			var mesh: MeshInstance3D = rig.joints.back().get_node_or_null("Tool")
			if mesh: variants[rig.family] = mesh.mesh
		record(body,entry.recipe)
		if rig.get("family")=="RA-1": await stroke(body,rig)
		if rig.get("family") in ["WA-1","PA-1"] and entry.handedness==1:
			rig.targets = [-15.,28.,20.]
			await motor(body,18,1.)
			deflections[rig.family] = 75.+rig.angles[0]
		body.queue_free()
		await physics_frame
	check(variants.size()==5 and variants.values().all(func(mesh): return variants.values().count(mesh)==1),"Five specialized tools")
	print("Shoulder in .30 s ",deflections)
	check(deflections["PA-1"]>.5 and deflections["PA-1"]<.75*deflections["WA-1"],"Fine shoulder reduction")
	print("B.7.7 limb models · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func motor(arm: VehicleModule,ticks: int,power: float) -> void:
	for i in ticks:
		OemLimbs.drive(arm,1./60.,power)
		await physics_frame

func stroke(arm: VehicleModule,rig: Dictionary) -> void:
	var shoulder := arm.to_global(OemLimbs.anchor(2,true,0).origin)
	var base := shoulder.distance_to(rig.datum.global_position)
	OemLimbs.set_extension(arm,1.)
	await motor(arm,40,1.)
	var paused: float = rig.extension
	await motor(arm,45,0.)
	check(paused>.30 and paused<.44 and absf(paused-rig.extension)<.025,"Brake after power interruption")
	var locked: float = rig.extension
	var wrist: RigidBody3D = rig.joints[2]
	var guide: Node3D = rig.joints[1]
	for i in 120:
		if i==60: OemLimbs.rebind(arm,null)
		wrist.apply_central_force(guide.global_basis.y*32.)
		await motor(arm,1,0.)
	var actual := guide.to_local(wrist.global_position).y-.264
	check(rig.locked and absf(actual-locked*OemLimbs.REACH_STROKE)<.002,"Loaded guide holds position through rebind")
	await motor(arm,30,1.)
	check(absf(paused-rig.extension)<.025,"No queued motion upon restart")
	OemLimbs.set_extension(arm,1.)
	await motor(arm,140,1.)
	var length := shoulder.distance_to(rig.datum.global_position)
	print("Reach %.3f → %.3f m · %.2f× · %.1f kg" % [base,length,length/base,arm.rated_capacity_kg])
	check(rig.extension>.985 and arm.rated_capacity_kg<4.2,"Rated extension")
	check(length/base>1.80 and rig.guard.shape.size.y>.62,"Real wrist and guide displacement")
	record(arm,String(arm.get_meta(&"stock_recipe"))+"_extended")
	OemLimbs.set_extension(arm,0.)
	await motor(arm,150,1.)
	check(rig.extension<.015 and arm.rated_capacity_kg>11.8,"Rated retraction")
	# Block the traveling wrist with a broad slab across the forearm path.
	var block := StaticBody3D.new()
	var stop := CollisionShape3D.new()
	stop.shape = BoxShape3D.new()
	stop.shape.size = Vector3(1.2,.08,1.2)
	block.add_child(stop)
	var rail: Node3D = rig.joints[1]
	block.transform = Transform3D(rail.global_basis,rig.datum.global_position+rail.global_basis.y*.230)
	root.add_child(block)
	OemLimbs.set_extension(arm,1.)
	await motor(arm,100,1.)
	print("Mechanical stop %.1f mm · %d contacts" % [rig.extension*600.,rig.contacts])
	check(rig.contacts>0 and rig.extension>.18 and rig.extension<.65,"Extension stops against actual contact")
	await motor(arm,10,0.)
	block.queue_free()
	var stopped: float = rig.extension
	await motor(arm,45,1.)
	check(absf(rig.extension-stopped)<.04,"No stored launch after removing stop")
