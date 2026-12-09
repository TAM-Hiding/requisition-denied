extends SceneTree
## Run under either revision with its own project path. The two inputs are an
## identical RD-019 world file and an output directory outside the project.
var facility: Node3D
var actor: OtisController
var ui: CanvasLayer
var observer: Camera3D
var output: String
var exporting := true
var summary := {"scenarios":{}, "errors":[]}
var samples := 24
var flavor := "default"
var mode := "both"

func _initialize() -> void:
	main.call_deferred()

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func shot(name_: String) -> void:
	if not exporting:
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_webp(output.path_join(name_ + ".webp"), false, 0.89) != OK:
		summary.errors.append("Capture failed: " + name_)

func look(at: Vector3, target: Vector3, fov := 61.0) -> void:
	observer.fov = fov
	observer.global_position = at
	observer.look_at(target)
	observer.make_current()
	ui.hide()

func memory_kb() -> int:
	var lines: Array = []
	if OS.execute("ps", ["-o", "rss=", "-p", str(OS.get_process_id())], lines) == OK and not lines.is_empty():
		return String(lines[0]).strip_edges().to_int()
	return 0

func measure(label: String) -> void:
	if mode == "images":
		return
	for i in 5:
		await RenderingServer.frame_post_draw
	var ms: Array[float] = []
	var cpu := 0.0
	var gpu := 0.0
	var draws := 0.0
	var primitives := 0.0
	var viewport_primitives := 0.0
	var physics_ms := 0.0
	var previous := Time.get_ticks_usec()
	var physics_start := Engine.get_physics_frames()
	for i in samples:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		ms.append((now - previous) / 1000.0)
		previous = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		viewport_primitives += RenderingServer.viewport_get_render_info(root.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		physics_ms += 1000.0 * Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var total: float = ms.reduce(func(a: float,b: float) -> float: return a+b, 0.0)
	ms.sort()
	summary.scenarios[label] = {"n":samples,"fps":1000.0*samples/total,"median_ms":ms[samples/2],"p95_ms":ms[ceili(samples*0.95)-1],
		"render_cpu_ms":cpu/samples,"render_gpu_ms":gpu/samples,"draws":draws/samples,"primitives":primitives/samples,"visible_primitives":viewport_primitives/samples,
		"physics_ms":physics_ms/samples,"physics_ticks":Engine.get_physics_frames()-physics_start,"rss_kib":memory_kb()}
	print(label, " ", summary.scenarios[label])

func main() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		quit(2)
		return
	output = args[1]
	mode = args[2] if args.size() > 2 else "both"
	flavor = args[3] if args.size() > 3 else "default"
	samples = int(args[4]) if args.size() > 4 else 24
	exporting = mode != "metrics"
	DirAccess.make_dir_recursive_absolute(output)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	var started := Time.get_ticks_msec()
	var candidate := WorldPersistence.load_candidate(args[0])
	if not candidate.ok:
		push_error(candidate.error)
		quit(1)
		return
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 20
	facility.pending_world = candidate.data
	root.add_child(facility)
	current_scene = facility
	await facility.world_restored
	summary["load_ready_ms"] = Time.get_ticks_msec()-started
	if not facility.world_ready:
		push_error("Reference world failed to restore")
		quit(1)
		return
	summary["startup_world_ms"] = Time.get_ticks_msec()
	summary["world_restore_ms"] = facility.last_world_report.get_slice("\n",2).get_slice(" · ",3).to_int()
	summary["save_sha256"] = FileAccess.get_sha256(args[0])
	summary["renderer"] = RenderingServer.get_video_adapter_name()
	summary["resolution"] = [root.size.x,root.size.y]
	summary["flavor"] = flavor
	if flavor != "default":
		var path := "res://scripts/rendering/facility_lighting.gd"
		if not ResourceLoader.exists(path):
			push_error("Unknown lighting script " + path)
			quit(1)
			return
		load(path).apply(facility,flavor)
	if mode == "boot":
		finish()
		return
	actor = facility.get_node("Otis")
	ui = facility.get_node("InteractionUI")
	observer = Camera3D.new()
	observer.near = 0.03
	observer.cull_mask &= ~WayfarerRig.FIRST_PERSON_ITEM
	facility.add_child(observer)
	await frames(8)
	if mode == "grips":
		var shop := actor.equipment.workshop
		actor.global_position = Vector3(2.7,0.04,14.6)
		actor.global_rotation = Vector3.ZERO
		actor.camera.rotation = Vector3(-0.15,0,0)
		await frames(18)
		await shot("wrench")
		var issue := shop.choose(1)
		if issue.is_empty():
			issue = shop.choose(2)
		if not issue.is_empty():
			summary.errors.append(issue)
		await frames(22)
		await shot("uni-bolt")
		actor.set_tool_aiming(true)
		await frames(30)
		await shot("uni-bolt-aim")
		finish()
		return
	look(Vector3(-6.3,3.2,8.35),Vector3(1.7,3.0,24.5),66)
	await shot("01-hall")
	await measure("hall")
	look(Vector3(4.7,2.8,4.65),Vector3(-0.9,1.25,-2.5),66)
	await shot("02-chamber")
	await measure("chamber")
	var bench: Vector3 = facility.equipment_bench.global_position
	look(bench + Vector3(3.05,2.05,2.10),bench + Vector3(-1.35,1.78,-0.45),57)
	await shot("03-maintenance")
	await measure("fabrication")
	var generator: Vector3 = facility.generator.global_position
	look(generator+Vector3(2.1,1.15,2.9), generator + Vector3(0,0.1,0.28),47)
	await shot("04-generator")
	var machine: LayoutPlaceholder = ui.layout_editor.workspace.items["48a0725cc900bdd5885c3cc59f9f3bba"]
	look(machine.to_global(Vector3(1.5,1.55,3.05)), machine.to_global(Vector3(0,0.77,0)),48)
	await shot("05-machinery")
	var locker: LayoutPlaceholder = ui.layout_editor.workspace.items["99067a5f1e59612450e2360676c29aec"]
	look(locker.to_global(Vector3(-0.72,1.10,-2.8)*locker._base_size),locker.to_global(Vector3(0,0.52,0)*locker._base_size),57)
	await shot("06-storage")
	var sign_: Node3D = facility.get_node("EngineeringTestHall/Markings/ChamberReturnSign")
	look(sign_.global_position+Vector3(0.55,-0.6,3.65),sign_.global_position + Vector3(0,-0.2,0),53)
	await shot("07-signage")
	actor.global_position = Vector3(2.5,0.02,17.75)
	actor.global_rotation = Vector3.ZERO
	actor.camera.rotation = Vector3(-0.12,0,0)
	actor.view_camera.third_person = true
	actor.view_camera.restore_view()
	await frames(5)
	var rig := actor.view_camera.rig
	rig.set_process(false)
	rig.visible = true
	look(actor.global_position + Vector3(1.25,1.18,-3.05),actor.global_position + Vector3(0,1.0,0),42)
	await shot("08-otis")
	rig.set_process(true)
	var probe: AuroraProbe = facility.aurora
	var probe_point: Vector3 = probe.global_position
	var probe_pose := probe.global_transform
	probe.freeze = true
	await frames(2)
	var optic: Node3D = probe.chassis.optic
	look(optic.to_global(Vector3(0.18,0.09,-1.00)),probe_point,38)
	await shot("09-aurora")
	probe.global_transform = probe_pose
	probe.freeze = false
	probe.command(&"resume_independent_activity")
	await measure("aurora")
	actor.global_position = bench + Vector3(0.40,0.035,2.15)
	actor.view_camera.third_person = false
	actor.view_camera.restore_view()
	ui.show()
	await frames(6)
	await shot("10-first-person")
	actor.view_camera.third_person = true
	actor.view_camera.restore_view()
	await frames(32)
	await shot("11-third-person")
	var walk_start := actor.global_position
	Input.action_press("move_right")
	await measure("third_person")
	summary["third_person_travel_m"] = actor.global_position.distance_to(walk_start)
	Input.action_release("move_right")
	if mode != "images":
		var crane: BridgeCrane = facility.overhead_crane
		look(Vector3(2.8,2.7,15.3),crane.hook.global_position,55)
		crane.set_controls(0.40,0.15,false)
		await measure("crane")
		crane.set_controls(0,0,false)
		ui.show()
		actor.view_camera.third_person = false
		actor.view_camera.restore_view()
		if ui.inventory.show_inventory(ui.hud):
			await measure("inventory")
			ui.inventory.hide_inventory()
		else:
			summary.errors.append("Inventory did not open")
		var target := WorldEntities.resolve(facility,"RD016B-SEARCH-POUCH") as InteractableObject
		var stored := actor.equipment.store_world(target)
		if not stored.ok:
			summary.errors.append("Carry search pouch: " + stored.message)
		var issue: String = ui.container_search.enter(target,ui.hud)
		if issue.is_empty():
			await measure("physical_search")
			ui.container_search.leave()
		else:
			summary.errors.append("Physical search: " + issue)
	finish()

func finish() -> void:
	var file := FileAccess.open(output.path_join("measurements.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(summary,"\t"))
	file.close()
	print("VISUAL RUN ",summary.errors)
	facility.queue_free()
	await process_frame
	quit(0 if summary.errors.is_empty() else 1)
