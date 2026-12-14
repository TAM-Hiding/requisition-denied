extends "res://tests/fixtures/rd029/guided.gd"
## Aim through the real nozzle and camera. A second process reopens the
## generated world using the actual Continue button, with no active tool.
const SAVE := "user://rd030a1-diagonal.json"
const END := Vector3(-.120,0,.150)
const TRAVEL := .072
const RUN := TRAVEL + FusionTool.TACK * .5

func run() -> void:
	if "--restore" in OS.get_cmdline_user_args():
		await reopen()
		if not failures:
			for suffix in ["", ".bak"]:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + suffix))
	else:
		world = preload("res://scenes/facility.tscn").instantiate()
		world.world_save_path = SAVE
		root.add_child(world)
		current_scene = world
		while not world.world_ready: await physics_frame
		await fabricate()
	if is_instance_valid(hud): hud.queue_free()
	if is_instance_valid(current_scene): current_scene.queue_free()
	await process_frame
	OS.delay_msec(100)
	await process_frame
	print("RD-030A.1 diagonal deposition: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func bolt(item: InteractableObject, local: Vector3) -> InstalledFastener:
	var system: FasteningSystem = world.fastening
	var fastener := system.create_round(FasteningTool.GRADES[1])
	var issue := system.install(fastener,item.to_global(local),-item.global_basis.y,.12)
	check(issue.is_empty(),"Fit "+item.name+" "+issue)
	return fastener

func fabricate() -> void:
	actor = world.get_node("Otis")
	tool = world.fusion
	hud = TestHUD.new()
	root.add_child(hud)
	for label in [hud.prompt,hud.tool_readout,hud.help]:
		hud.add_child(label)
	world.get_node("InteractionUI").set_physics_process(false)
	actor.set_physics_process(false)
	center = world.get_node("EngineeringTestHall").to_global(Vector3(2,.34,5))
	var cart: WelderCart = world.welder
	var parked := cart.global_transform
	cart.freeze = true
	cart.global_position = center + Vector3(1.9,-.33,1.5)
	cart.held = true
	var plate := article("flat_plate_750mm",Vector3(.17,-.009,0))
	var gusset := article("triangular_gusset_240mm",Vector3.UP*.010)
	var vc := article("veh_cluster",Vector3(.36,.008,0))
	var pack := article("veh_battery_1",Vector3(.17,-.026,0),Basis(Vector3.RIGHT,PI))
	await physics_frame
	bolt(vc,Vector3(.108,.019,0))
	bolt(pack,Vector3(-.129,.019,0))
	var clamp_bolt := bolt(gusset,Vector3(-.07,.035,-.08))
	if failures: return
	await physics_frame
	var system: FasteningSystem = world.fastening
	var joint := system.between(gusset,plate)
	if joint == null:
		check(false,"No plate connection")
		return
	actor.camera.global_position = center + Vector3(.58,.62,.65)
	var along := END.normalized()
	var start := END - along*TRAVEL
	tool.route(action("tool_secondary_aim"),hud)
	tool.route(action("tool_primary"),hud)
	aim(start)
	check(tool.firing and joint.welds.size()==1,"Diagonal tack "+tool.message)
	if failures: return
	check(absf(total(joint)-.006)<.00001,"Single 6 mm tack")
	for i in 12:
		aim(start+along*.006*(i+1))
	var early := total(joint)
	check(early > .006 and early <= .01601,"50 mm/s ceiling after 200 ms")
	# Continue aiming past the vertex. The trace must end at the physical corner.
	for i in 95: aim(END+Vector3.BACK*.018)
	print("LF-01 after 200 ms %.3f mm, final %.3f mm, %s" % [early*1000,total(joint)*1000,tool.message])
	check(tool.terminated and not tool.firing and "SEAM COMPLETE" in tool.message,"Endpoint "+tool.message)
	var issued := system.next_weld
	for i in 10: aim(END+Vector3.FORWARD*.04)
	check(tool.terminated and system.next_weld==issued,"Held trigger cannot turn onto the adjoining edge")
	tool.route(action("tool_primary",false),hud)
	tool.route(action("tool_primary"),hud)
	aim(start)
	check(not tool.terminated and not tool.firing and system.next_weld==issued and tool.message=="Existing bead","No repeat strength on reacquisition")
	tool.release()
	cart.global_transform = parked
	cart.freeze = false
	system.sync_body_transform(cart)
	inspect(joint,gusset,plate)
	check(joint.bolts==[clamp_bolt],"Mixed connection")
	if failures: return
	if "--capture" in OS.get_cmdline_user_args():
		await photograph()
		return
	plate.freeze = false
	var initial := plate.global_position
	plate.apply_central_impulse(Vector3.RIGHT*plate.mass*.32)
	for i in 90: await physics_frame
	print("Mixed plate translation ",plate.global_position-initial)
	check(absf(plate.global_position.x-initial.x)>.015,"Free assembly moved")
	inspect(joint,gusset,plate)
	var result := WorldPersistence.save(world,SAVE)
	check(result.ok,"Publish mixed checkpoint "+result.get("error",""))
	if not result.ok: return
	var digest := FileAccess.get_sha256(SAVE)
	var bead := joint.welds[0]
	var original := bead.start
	bead.start += Vector3.UP*.05
	check(not WorldPersistence.save(world,SAVE).ok and FileAccess.get_sha256(SAVE)==digest,"Corrupt seam cannot replace good checkpoint")
	bead.start = original

func total(joint: FastenerConnection) -> float:
	var length := 0.
	for bead in joint.welds: length += bead.start.distance_to(bead.end)
	return length

func inspect(joint: FastenerConnection, gusset: InteractableObject, plate: InteractableObject) -> void:
	var system: FasteningSystem = world.fastening
	var machine: Dictionary = world.machines.describe(gusset)
	check(machine.controlled and machine.available_w==400 and machine.members.size()==4,"A single powered four-part machine")
	var report := system.diagnostics({},gusset)
	check("WELD" in report and "75.0 mm" in report and "bolt" in report,"Inspect weld and bolt together")
	var length := total(joint)
	check(absf(length-RUN)<.00005,"75 mm diagonal run")
	var along := END.normalized()
	var start := END-along*RUN
	var rating := 0.
	var exterior := (Vector3.UP+Vector3(.150,0,.120).normalized()).normalized()
	var intervals: Array[Vector2] = []
	for bead in joint.welds:
		rating += bead.strength()
		var a := gusset.to_local(bead.a.to_global(bead.start))+Vector3.UP*.010
		var b := gusset.to_local(bead.a.to_global(bead.end))+Vector3.UP*.010
		var lo := (a-start).dot(along)
		var hi := (b-start).dot(along)
		intervals.append(Vector2(minf(lo,hi),maxf(lo,hi)))
		check((a-start).cross(along).length()<.00005 and (b-start).cross(along).length()<.00005,"On the physical diagonal")
		var normal := gusset.global_basis.inverse() * (bead.a.global_basis * bead.normal)
		check(normal.dot(exterior)>.999,"Bead faces the exposed fillet")
		var mesh := bead.visual as MeshInstance3D
		check(mesh and mesh.is_visible_in_tree() and mesh.get_parent()==bead.a and mesh.to_global(mesh.get_aabb().get_center()).distance_to(bead.head())<.005,"Visible bead tracks material")
	intervals.sort()
	var cursor := 0.
	for span in intervals:
		check(absf(span.x-cursor)<.00005,"Contiguous bead run")
		cursor = span.y
	check(absf(cursor-RUN)<.00005,"Last bead at gusset vertex")
	check(absf(rating-FasteningTool.GRADES[0].strength*RUN/WeldSegment.INCH)<.1,"Length-rated strength")

func reopen() -> void:
	var candidate := WorldPersistence.load_candidate(SAVE)
	check(candidate.ok,"Read original checkpoint")
	if not candidate.ok: return
	var digest := FileAccess.get_sha256(SAVE)
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	menu.save_path = SAVE
	root.add_child(menu)
	current_scene = menu
	for button in menu.find_children("*","Button",true,false):
		if button.text=="Continue saved world":
			button.pressed.emit()
			break
	for i in 120:
		await physics_frame
		if current_scene != null and current_scene != menu and current_scene.world_ready: break
	check(current_scene != null and current_scene != menu and current_scene.world_ready,"Cold Continue")
	if failures: return
	world = current_scene
	var system: FasteningSystem = world.fastening
	var rows: Array = candidate.data.connections.welding.welds
	var gusset := WorldEntities.resolve(world,rows[0].a) as InteractableObject
	var plate := WorldEntities.resolve(world,rows[0].b) as InteractableObject
	if gusset.get_meta(&"stock_recipe")!="triangular_gusset_240mm":
		var tmp := gusset
		gusset = plate
		plate = tmp
	var joint := system.between(gusset,plate)
	check(joint and joint.bolts.size()==1 and joint.welds.size()==rows.size(),"Mixed group restored")
	if failures: return
	inspect(joint,gusset,plate)
	var second := WorldPersistence.save(world,SAVE)
	check(second.ok and FileAccess.get_sha256(SAVE+".bak")==digest,"Re-save with original backup")
	if not second.ok: return
	var restored := WorldPersistence.load_candidate(SAVE)
	check(restored.ok and restored.data.connections.welding.welds==rows,"Material frames and serials survive re-save")
	check(system.remove(joint.bolts[0]),"Withdraw clamp bolt")
	var center_load := gusset.to_global(END-END.normalized()*RUN*.5-Vector3.UP*.010)
	var rating: float = FasteningTool.GRADES[0].strength*RUN/WeldSegment.INCH
	system.apply_structural_load(gusset,center_load,Vector3.DOWN*rating*.80,false,plate)
	check(gusset.fastened and system.failed_welds.is_empty() and world.machines.describe(gusset).controlled,"Weld alone carries 80% load")
	system.apply_structural_load(gusset,center_load,Vector3.DOWN*rating*1.2,false,plate)
	check(not gusset.fastened and system.failed_welds.size()==rows.size() and not world.machines.describe(gusset).controlled,"Overload separates gusset and revokes membership")

## Optional graphical inspection of the actual fixture, after releasing
## the trigger. No parenting, light or material changes to the assembly.
func photograph() -> void:
	var lens := Camera3D.new()
	world.add_child(lens)
	lens.near = .005
	lens.fov = 42
	lens.make_current()
	world.get_node("InteractionUI").hide()
	hud.hide()
	for key in ["assembly","toe"]:
		var target := center+Vector3(.075,.01,0) if key=="assembly" else center+END-END.normalized()*.042
		var offset := Vector3(.23,.63,.48) if key=="assembly" else Vector3(.094,.104,.084)
		lens.global_position = target+offset
		lens.look_at(target)
		for tick in 3: await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		check(img.save_webp("res://docs/rd030a1/images/"+key+".webp",true,.96)==OK,"Write "+key)
