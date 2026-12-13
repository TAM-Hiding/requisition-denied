extends SceneTree
## Run 'write' with RD-022A and 'read' with RD-022B against the same path.
## The old fastening code preserves the deliberately slightly cocked joint.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[0] not in ["write","read"]:
		quit(2)
		return
	var f=preload("res://scenes/facility.tscn").instantiate()
	if args[0] == "read":
		var loaded := WorldPersistence.load_candidate(args[1])
		if not loaded.ok:
			push_error(loaded.error)
			quit(1)
			return
		f.pending_world = loaded.data
	root.add_child(f)
	current_scene = f
	while not f.world_ready:
		await physics_frame
	var a: InteractableObject
	var b: InteractableObject
	if args[0] == "write":
		var supply: ScrapSupply = f.scrap_supply
		var datum := Vector3(0,1.2,15.7)
		a = supply.create_article(supply.catalog[14],1,Transform3D(Basis(Vector3.BACK,deg_to_rad(2)),datum + Vector3.UP*.015))
		b = supply.create_article(supply.catalog[15],2,Transform3D(Basis.IDENTITY,datum - Vector3.UP*.009))
		for part: InteractableObject in [a,b]:
			part.gravity_scale=0.0
			f.fastening.sync_body_transform(part)
		var outcome: String = f.fastening.install(f.fastening.create_round(FasteningTool.GRADES[1]),datum+Vector3.UP*.4,Vector3.DOWN,1)
		if not outcome.is_empty():
			push_error(outcome)
			quit(1)
			return
		var published := WorldPersistence.save(f,args[1])
		if not published.ok:
			push_error(published.error)
			quit(1)
			return
	else:
		a = WorldEntities.resolve(f,"RD-SCRAP-1")
		b = WorldEntities.resolve(f,"RD-SCRAP-2")
	var gap := b.global_basis.y.dot(a.to_global(Vector3.DOWN*.009)-b.to_global(Vector3.UP*.009))
	var angular_error := rad_to_deg(a.global_basis.y.angle_to(b.global_basis.y))
	var edge: FastenerConnection = f.fastening.between(a,b)
	var intact := edge != null and edge.bolts.size()==1 and edge.bolts[0].id==41 and edge.bolts[0].grade==FasteningTool.GRADES[1]
	print("Historic joint %s %.5f mm / %.5f deg, grade and identity intact %s" % [args[0],gap*1000,angular_error,intact])
	var ok := intact and absf(gap-.006005)<.00003 and absf(angular_error-2.0)<.005
	f.queue_free()
	await process_frame
	quit(int(not ok))
