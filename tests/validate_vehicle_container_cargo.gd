extends SceneTree

const TOOLBOX := "RD017-TOOLS"
const SHIMS := "RD017-SHIMS"
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func fresh(saved := {}) -> Node3D:
	var facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 42
	facility.pending_world = saved
	root.add_child(facility)
	current_scene = facility
	for i in 120:
		await physics_frame
		if facility.world_ready:
			break
	return facility

func run() -> void:
	var facility = await fresh()
	var reference: Dictionary = facility.scrap_session.scrap_panel.build_reference()
	if not check(reference.ok, "Reference cart available: " + reference.error):
		quit(1)
		return
	var deck: InteractableObject = reference.plates.back()
	var cluster: VehicleModule = reference.cluster
	var deck_id := WorldEntities.id_for(deck)
	var box := WorldEntities.resolve(facility,TOOLBOX) as PhysicalContainer
	var shims := WorldEntities.resolve(facility,SHIMS) as InteractableObject
	if not check(box != null and box.storage.contains(shims) and is_equal_approx(box.mass,1.44),
			"Seeded service toolbox holds its original shim pack and contributes 1.44 kg"):
		quit(1)
		return
	# Stage only the initial loose load. From here every motion comes from
	# gravity, deck contact, and the normal drive commands.
	box.global_transform = deck.global_transform.translated_local(Vector3.UP*0.108)
	box.linear_velocity = Vector3.ZERO
	box.angular_velocity = Vector3.ZERO
	facility.fastening.sync_body_transform(box)
	await frames(45)
	var start := box.global_position
	var start_local := deck.to_local(start)
	var deck_start := deck.global_position
	var max_slip := 0.0
	for tick in 240:
		var throttle := minf(0.65,(tick+1.0)/50.0)
		facility.vehicle_drive.command(cluster,Vector2(0,throttle) if tick<170 else Vector2.ZERO,0,tick>=170)
		await physics_frame
		var offset := deck.to_local(box.global_position)-start_local
		max_slip = maxf(max_slip,Vector2(offset.x,offset.z).length())
	var traveled := box.global_position.distance_to(start)
	var final_local := deck.to_local(box.global_position)
	var deck_travel := deck.global_position.distance_to(deck_start)
	print("Toolbox travel %.3f m, deck %.3f m, peak slip %.4f m, final local %s" % [traveled,deck_travel,max_slip,final_local])
	check(traveled > 0.7 and deck_travel > 0.7 and max_slip < 0.12 and final_local.y > 0.06,
		"Loaded toolbox follows the moving deck by physical contact and stays supported")
	check(not box.fastened and facility.fastening.physics_root(box) == box and box.storage.contains(shims),
		"Loose toolbox stays independent throughout the drive")
	var packed := box.storage.records()[0].internal_pose
	var path := "user://rd022-transported-container-%d.json" % OS.get_process_id()
	var saved := WorldPersistence.save(facility,path)
	if not check(saved.ok,"Publish complete world with the transported toolbox: " + String(saved.get("error",""))):
		quit(1)
		return
	var loaded := WorldPersistence.load_candidate(path)
	if not check(loaded.ok,"Reopen the saved container and vehicle from disk"):
		quit(1)
		return
	var records: Dictionary = loaded.data.entities.records
	check(records[TOOLBOX].where == "world" and records[SHIMS].where == "storage" and records[SHIMS].owner == TOOLBOX,
		"Disk records preserve separate world cargo and the exact inner owner ID")
	facility.queue_free()
	await frames(3)
	facility = await fresh(loaded.data)
	box = WorldEntities.resolve(facility,TOOLBOX) as PhysicalContainer
	shims = WorldEntities.resolve(facility,SHIMS) as InteractableObject
	deck = WorldEntities.resolve(facility,deck_id) as InteractableObject
	check(facility.world_ready and box != null and deck != null and box.storage.contains(shims)
		and box.storage.records()[0].internal_pose.is_equal_approx(packed) and is_equal_approx(box.mass,1.44),
		"New Facility preserves container, content identity, packing pose and gross mass")
	var restored_error := deck.to_local(box.global_position).distance_to(final_local)
	await frames(45)
	check(restored_error < 0.012 and deck.to_local(box.global_position).distance_to(final_local)<0.035 and not box.fastened,
		"Restored loose cargo settles on the same rear plate")
	print("Cold container relative-position error %.5f m" % restored_error)
	facility.queue_free()
	await frames(3)
	for suffix in ["",".bak",".lock"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("RD-022 container transport: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
