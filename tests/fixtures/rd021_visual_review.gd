extends SceneTree
## Matched positions, stock recipes, serials and old world across both revisions.
var facility: Node3D
var cam := Camera3D.new()
var output: String
var stage := Vector3(4.37,0.004,15.7)

func _initialize() -> void:
	run.call_deferred()

func look(at: Vector3, target: Vector3, angle := 52.0) -> void:
	cam.fov = angle
	cam.global_position = at
	cam.look_at(target)
	cam.make_current()

func shot(name_: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(name_+".png"))

func stock(recipe: String, serial: int, offset: Vector3, yaw := 0.0) -> void:
	var supply: ScrapSupply = facility.scrap_supply
	for row in supply.catalog:
		if row.recipe == recipe:
			var point: Vector3 = stage + offset + Vector3.UP*row.size.y*0.5
			var body := supply.create_article(row,serial,Transform3D(Basis(Vector3.UP,yaw),point))
			body.freeze = true
			return
	push_error("Missing recipe " + recipe)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[1]
	DirAccess.make_dir_recursive_absolute(output)
	var saved := WorldPersistence.load_candidate(args[0])
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 20
	facility.pending_world = saved.data
	root.add_child(facility)
	current_scene = facility
	await facility.world_restored
	facility.get_node("InteractionUI").hide()
	cam.near = 0.05
	cam.cull_mask &= ~WayfarerRig.FIRST_PERSON_ITEM
	facility.add_child(cam)
	var actor: OtisController = facility.get_node("Otis")
	var locker: LayoutPlaceholder = facility.get_node("InteractionUI").layout_editor.workspace.items["99067a5f1e59612450e2360676c29aec"]
	var head := Vector3(0,2.45,6.10)
	var bolt: InstalledFastener = facility.fastening.connections[0].bolts[0]
	stock("industrial_w12x50_30ft",201,Vector3(-4.572,0,-0.25))
	stock("angle_iron_650mm",202,Vector3(-0.14,0,0.14),-0.12)
	stock("flat_plate_280mm",203,Vector3(-0.52,0,0.45),0.09)
	stock("square_tube_400mm",204,Vector3(-0.50,0.018,0.47),0.68)
	stock("industrial_round_20ft",205,Vector3(-3.048,0,-0.49))
	for light_mode in ["shift","overcast","economy"]:
		FacilityLighting.apply(facility, light_mode)
		look(head+Vector3(0.42,-0.88,0.88),head,57)
		await shot("door-"+light_mode)
		look(stage+Vector3(0.92,0.67,1.10),stage+Vector3(-0.36,0.12,0),48)
		await shot("stock-"+light_mode)
		look(bolt.visual.to_global(Vector3(0.36,0.12,0.64)),bolt.visual.global_position,43)
		await shot("bolt-"+light_mode)
		look(locker.to_global(Vector3(0.26,0.68,-1.54)*locker._base_size),
			locker.to_global(Vector3(-0.12,0.56,-0.10)*locker._base_size))
		await shot("cabinet-"+light_mode)
	FacilityLighting.apply(facility,"shift")
	for step in 10:
		var t := step/9.0
		look(head+Vector3(lerpf(-0.42,0.48,t),lerpf(-0.94,-0.78,t),lerpf(1.15,0.52,t)),head,57)
		await shot("sweep-%02d" % step)
	look(head+Vector3(0.42,-0.88,0.88),head,57)
	var shadow_lights := []
	for lamp: Light3D in facility.find_children("*","Light3D",true,false):
		if lamp.shadow_enabled:
			shadow_lights.append(lamp)
			lamp.shadow_enabled = false
	await shot("door-no-shadows")
	cam.near = 0.15
	await shot("door-near-150mm")
	cam.near = 0.05
	facility.get_node("HallDoorLintel").get_child(0).hide()
	await shot("door-without-wall-render")
	facility.get_node("HallDoorLintel").get_child(0).show()
	for lamp: Light3D in shadow_lights:
		lamp.shadow_enabled = true
	var hall := facility.get_node("EngineeringTestHall") as Node3D
	for cell: Node3D in hall.get_node("StorageCells").get_children():
		var local_head := cell.get_node("DoorHead") as Node3D
		look(cell.to_global(local_head.position + Vector3(0.16,-0.48,-0.80)),local_head.global_position)
		await shot(cell.name)
	actor.global_position = Vector3(0,0.01,8.55)
	actor.global_rotation = Vector3.ZERO
	actor.camera.rotation = Vector3(0.31,0,0)
	actor.view_camera.third_person = false
	actor.view_camera.restore_view()
	for i in 8:
		await physics_frame
	await shot("door-first")
	actor.view_camera.third_person = true
	actor.view_camera.restore_view()
	for i in 30:
		await physics_frame
	await shot("door-third")
	print("Rendered workshop ",output)
	facility.queue_free()
	await process_frame
	quit()
