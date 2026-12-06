extends SceneTree
## Generates matched captures using the retained workshop and production search UI.
var facility: Node3D
var actor: OtisController
var ui: CanvasLayer
var observer: Camera3D
var output: String
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func frames(amount: int) -> void:
	for step in amount:
		await physics_frame

func look(at: Vector3, target: Vector3, fov: float) -> void:
	observer.fov = fov
	observer.global_position = at
	observer.look_at(target)
	observer.make_current()

func shot(title: String) -> void:
	for draw in 3:
		await RenderingServer.frame_post_draw
	var path := output.path_join(title + ".webp")
	if root.get_texture().get_image().save_webp(path, false, 0.91) != OK:
		failures.append("Saving " + path)

func review_case(id: String, short_name: String) -> void:
	var body := WorldEntities.resolve(facility, id) as PhysicalContainer
	# Stage the same saved item on the fabrication table for unobstructed matched
	# exterior and interior views. Its original contents and orientation survive.
	var table: LayoutPlaceholder
	for furniture: LayoutPlaceholder in ui.layout_editor.workspace.items.values():
		if furniture._type == "fabrication_table_long":
			table = furniture
			break
	var datum := table.to_global(Vector3(0, table._base_size.y + body.capacity.y*0.5 + 0.017, 0))
	body.freeze = true
	body.global_transform = Transform3D(Basis.IDENTITY, datum)
	actor.global_position += datum + Vector3(0.09,0.55,0.64) - actor.camera.global_position
	actor.camera.look_at(body.global_position)
	actor.reset_physics_interpolation()
	await frames(4)
	ui.hide()
	look(datum+Vector3(0.34,0.32,0.47), datum, 44)
	await shot(short_name+"-world")
	ui.show()
	actor.camera.make_current()
	var search: ContainerSearch = ui.container_search
	var issue := search.enter(body,ui.hud)
	if not issue.is_empty():
		failures.append(short_name + ": " + issue)
		return
	search.bag.view_yaw = 0.22
	search.bag.view_tilt = 0.59
	search.bag.update_camera()
	await frames(6)
	await shot(short_name+"-search")
	search.leave()
	body.position.y += 2.0

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		quit(2)
		return
	output = args[1]
	DirAccess.make_dir_recursive_absolute(output)
	var saved := WorldPersistence.load_candidate(args[0])
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 20
	facility.pending_world = saved.data
	root.add_child(facility)
	current_scene = facility
	await facility.world_restored
	actor = facility.get_node("Otis")
	ui = facility.get_node("InteractionUI")
	actor.set_physics_process(false)
	observer = Camera3D.new()
	observer.near = 0.03
	observer.cull_mask &= ~WayfarerRig.FIRST_PERSON_ITEM
	facility.add_child(observer)
	ui.hide()
	var locker: LayoutPlaceholder = ui.layout_editor.workspace.items["99067a5f1e59612450e2360676c29aec"]
	var hall := facility.get_node("EngineeringTestHall") as Node3D
	var plate := hall.get_node("Markings/ChamberReturnSign") as Node3D
	for preset in ["shift","economy","overcast"]:
		FacilityLighting.apply(facility,preset)
		look(locker.to_global(Vector3(-0.1,0.68,-1.73)*locker._base_size),locker.to_global(Vector3(0,0.60,0)*locker._base_size),55)
		await shot("locker-" + preset + "-front")
		for step in 7:
			var t := step/6.0
			look(locker.to_global(Vector3(lerpf(-0.1,0.26,t),0.68,lerpf(-1.73,-1.54,t))*locker._base_size),
				locker.to_global(Vector3(-0.12,0.56,-0.10)*locker._base_size),53)
			await RenderingServer.frame_post_draw
		await shot("locker-" + preset + "-oblique")
		look(plate.to_global(Vector3(2.13,-0.40,1.60)),plate.global_position,62)
		await shot("threshold-" + preset)
	FacilityLighting.apply(facility,"shift")
	var west := hall.get_node("WestServiceWall") as Node3D
	look(west.to_global(Vector3(0.15,2.13,8.55)),west.to_global(Vector3(0.15,2.65,0)),55)
	await shot("department")
	var north := facility.get_node("ChamberTerminalWall") as Node3D
	look(north.to_global(Vector3(0.82,2.2,4.65)),north.to_global(Vector3(0,2.22,0)),49)
	await shot("terminal-notice")
	await review_case("RD017-TOOLS","toolbox")
	await review_case("RD017-CRATE","crate")
	print("Storage and signage captures: ",failures)
	facility.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
