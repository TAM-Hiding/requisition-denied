extends "res://tests/fixtures/rd030b1/cold.gd"
## Reuse the two-process fixture's isolated checkpoint and cold verification.
func run() -> void:
	checkpoint_path = "user://rd030b34-maintenance.json"
	checkpoint_title = "RD-030B.3 maintenance"
	await super.run()

func stage_hook(world: Node,point: Vector3) -> void:
	var hall: Node3D = world.get_node("EngineeringTestHall")
	var crane: BridgeCrane = world.overhead_crane
	crane.clear_controls()
	var position := hall.to_local(point) + Vector3.UP * 1.05
	crane.trolley.position = position.x
	crane.bridge.position = position.z
	crane.trolley.velocity = 0.0
	crane.bridge.velocity = 0.0
	crane.suspension.height = position.y
	crane.suspension.velocity = 0.0
	crane.suspension.request_height(position.y)
	var pose := Transform3D(hall.global_basis, hall.to_global(position))
	crane.hook.global_transform = pose
	crane.hook.linear_velocity = Vector3.ZERO
	crane.hook.angular_velocity = Vector3.ZERO
	PhysicsServer3D.body_set_state(crane.hook.get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, pose)
	for tick in 12: await physics_frame

func place(piece: RigidBody3D,pose: Transform3D) -> void:
	piece.global_transform = pose
	piece.linear_velocity = Vector3.ZERO
	piece.angular_velocity = Vector3.ZERO
	graph.sync_body_transform(piece)

func walk_and_save(world: Node) -> void:
	if OS.has_environment("RD_CAPTURE"): RenderingServer.render_loop_enabled = false
	graph = world.fastening
	supply = world.scrap_supply
	var kit := OemPlatform.assemble(supply,10)
	if not check(kit.ok,"Service biped "+kit.error): return
	var base: VehicleModule = kit.parts[0]
	var vc: VehicleModule = kit.parts[-2]
	var stub: VehicleModule = kit.parts[-1]
	var crane: BridgeCrane = world.overhead_crane
	var head: VehicleModule
	for recipe in OemOptics.entries():
		if recipe.recipe=="oem_head_3":
			head = supply.create_article(recipe,supply.next_id,base.global_transform.translated(Vector3(1.5,0,0)))
	await stage_hook(world,base.to_global(Vector3(0,.59,0)))
	if not check(graph.remove(graph.incident(stub)[0].bolts[0]),"Unbolt stub"): return
	place(stub,base.global_transform.translated(Vector3(-1,0,0)))
	var clearance := PlacementClearance.new()
	if not check(clearance.configure(head),"Configure mill head"): return
	var site := Transform3D(Basis.IDENTITY,Vector3(0,.6205,-.135))
	check(not clearance.release_clear(base.global_transform*site),"Original VC physically blocks head")
	if not check(graph.remove(graph.incident(vc)[0].bolts[0]),"Unbolt controller"): return
	place(vc,base.global_transform.translated(Vector3(-1.5,0,0)))
	var error := crane.attach_load(base,base.to_global(Vector3(0,.59,0)))
	if not check(error.is_empty(),"Attach to torso "+error): return
	var start := base.global_position
	crane.adjust_hook_steps(4,false)
	for tick in 90: await physics_frame
	check(base.global_position.y-start.y>.2 and not world.robotics.balancing(vc),"Lift unpowered torso")
	print("LIFT ",base.global_position-start," up ",base.global_basis.y)
	crane.adjust_hook_steps(-4,false)
	for tick in 90: await physics_frame
	check(absf(base.global_position.y-start.y)<.05 and base.global_basis.y.y>.95,"Set back upright")
	var target := base.global_transform*site
	check(clearance.release_clear(target),"Vacated site clear")
	# Bring the eye to an elevated service position. Use J on the actual
	# compound torso and use the resulting goal for the installation.
	var actor: OtisController = world.get_node("Otis")
	var eye := actor.camera
	var old := eye.global_transform
	var alignment := PlacementAlignment.new()
	place(head,target.translated(base.global_basis.y*.14))
	eye.global_position = base.to_global(Vector3(.62,1.13,-.49))
	eye.look_at(target.origin-base.global_basis.y*.0005)
	error = alignment.select_face(actor.placement,head)
	if not check(error.is_empty() and alignment.target==base,"Acquire torso crown "+error): return
	var goal := alignment.motion_goal(actor.placement,head,head.global_transform,head.global_position)
	eye.global_transform = old
	check(goal.distance_to(target.origin)<.0001,"Flange datum aligned to crown")
	target.origin = goal
	place(head,target)
	var pad := head.to_global(Vector3(.129,.012,.129))
	var ray := head.global_basis*Vector3(.63,.35,.12)
	var grazing := head.global_basis*Vector3(.63,.15,.12)
	check(graph.probe(pad+grazing,-grazing,1.2).issue=="INVALID APPROACH DIRECTION","Reject grazing ray")
	var overhead := graph.probe(pad+head.global_basis.y*.55,-head.global_basis.y,1.2)
	check(not overhead.issue.is_empty() and overhead.point.distance_to(pad)>.1,"Sweep obstructs overhead bolt")
	var pair := graph.probe(pad+ray,-ray,1.2)
	if not check(pair.issue.is_empty() and pair.a==head and pair.b==base,"Exposed flange to crown "+pair.issue): return
	error = graph.install(graph.create_round(FasteningTool.GRADES[1]),pad+ray,-ray,1.2)
	if not check(error.is_empty(),"Mill flange "+error): return
	var cluster_site := base.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,.6285,.185))
	clearance.configure(vc)
	check(clearance.release_clear(cluster_site),"Relocated controller clears sweep")
	place(vc,cluster_site)
	var side := vc.global_basis*Vector3(.6,.65,0)
	error = graph.install(graph.create_round(FasteningTool.GRADES[1]),vc.to_global(Vector3(.108,.008,-.065))+side,-side,1.2)
	if not check(error.is_empty(),"Controller "+error): return
	check(crane.detach_load().is_empty(),"Release strap")
	for tick in 60:
		await physics_frame
	if OS.has_environment("RD_CAPTURE"):
		var cam := Camera3D.new()
		world.add_child(cam)
		cam.global_position = base.to_global(Vector3(1.15,1.02,-.88))
		cam.look_at(base.to_global(Vector3(0,.56,0)))
		cam.fov = 36
		cam.make_current()
		for tick in 3:
			await process_frame
			RenderingServer.force_draw()
		root.get_texture().get_image().save_webp("res://docs/rd030b34/head.webp",false,.94)
		cam.queue_free()
		return
	var machine: Dictionary = world.machines.describe(vc)
	var result: String = world.optics.pilot.start(vc)
	if not check(result.is_empty(),"Pilot service biped "+result): return
	world.optics.tilt(140.)
	for tick in 60:
		await physics_frame
	check(world.optics.selected==head and absf(head.get_node("Azimuth/Elevation").rotation.x)>.01,"Pilot through moving mill optics")
	start = vc.global_position
	var event := InputEventKey.new()
	event.physical_keycode = KEY_W
	event.pressed = true
	world.optics.route(event)
	for tick in 100:
		await physics_frame
	print("Travel ",(vc.global_position-start).dot(machine.forward))
	check((vc.global_position-start).dot(machine.forward)>.3,"Walk before checkpoint")
	event.pressed = false
	world.optics.route(event)
	for tick in 90: await physics_frame
	check(base.global_basis.y.y>.95,"Stand after braking")
	event = InputEventKey.new()
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	world.optics.route(event)
	await verify_idle(world,vc,"After exit")
	await publish(world)
	check(WorldPersistence.load_candidate(checkpoint_path).ok,"Reopen saved checkpoint")
	audit_flanges()

func verify_idle(world: Node,vc: VehicleModule,phase: String) -> void:
	var machine: Dictionary = world.machines.describe(vc)
	var eye := OemOptics.primary(machine)
	check(eye and eye.module_kind==&"head" and eye.stage==3,phase+" retains OH-III")
	await super.verify_idle(world,vc,phase)

func audit_flanges() -> void:
	# Separate post-save metrology jig. Evaluate approach on actual registered
	# shape owners, then install all articulated optics on rotated plate.
	var jig := Transform3D(Basis.from_euler(Vector3(.29,-.34,.14)),Vector3(3,5,0))
	var steel: Dictionary
	for entry in ScrapCatalog.entries():
		if entry.recipe=="flat_plate_750mm": steel = entry
	var count := 0
	var pads := 0
	for entry in OemCatalog.entries()+VehicleCatalog.entries():
		if not entry.recipe.begins_with("oem_") and entry.kind not in ["cluster","battery"]: continue
		jig.origin.x += 2.
		var part := supply.create_article(entry,supply.next_id,jig)
		graph.sync_body_transform(part)
		var found := false
		for owner in part.get_shape_owners():
			var shape := part.shape_owner_get_owner(owner) as CollisionShape3D
			if not shape or not shape.has_meta(&"oem_pad"): continue
			var size: Vector3 = shape.shape.size
			var axis := size.min_axis_index()
			var index := part.shape_owner_get_shape_index(owner,0)
			var normal := shape.global_basis[axis]
			var tangent := shape.global_basis[(axis+1)%3]
			var hit := {"collider":part,"shape":index,"normal":normal}
			check(FasteningSystem.approach_valid(hit,-(.4*normal+tangent).normalized()),"Broad pad "+entry.recipe)
			hit.normal = tangent
			check(not FasteningSystem.approach_valid(hit,-(.4*tangent+normal).normalized()),"Thin rim "+entry.recipe)
			found = true
			pads += 1
		check(found,"Mounting pad "+entry.recipe)
		count += 1
		if entry.kind!="head": continue
		var plate := supply.create_article(steel,supply.next_id,jig.translated(-jig.basis.y*(steel.size.y*.5+.0005)))
		graph.sync_body_transform(plate)
		var offset: float = OemOptics.OpticSkin.PLATES[entry.stage-1]*.5-.016
		var pad := part.to_global(Vector3(offset,.012,offset))
		var ray := jig.basis*Vector3(.63,.35,.12)
		var pair := graph.probe(pad+ray,-ray,1.2)
		if check(pair.issue.is_empty() and pair.a==part and pair.b==plate,"Fabricated support "+entry.recipe+" "+pair.issue):
			var issue := graph.install(graph.create_round(FasteningTool.GRADES[1]),pad+ray,-ray,1.2)
			check(issue.is_empty() and graph.physics_root(part)==graph.physics_root(plate),"Install "+entry.recipe+" "+issue)
	print("Audited %d articles, %d pads" % [count,pads])
