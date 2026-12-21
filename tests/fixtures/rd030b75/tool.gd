extends "res://tests/validate_universal_fastening.gd"
# Isolate the mechanism from aim. Two ordinary pieces receive the real round.
const Catalog := preload("res://scripts/inventory/machine_module.gd")
var cues: Array[StringName] = []

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	system = facility.fastening
	tool = facility.bolt_tool
	actor = facility.get_node("Otis")
	while not facility.world_ready: await physics_frame
	await frames(4)
	var bench: WorkshopEquipmentBench = facility.equipment_bench
	var gun := bench.registry[WorkshopEquipmentBench.UNI] as FasteningTool
	check_fit(gun,Vector3(.155,.236,.390),.801)
	check_fit(tool,Vector3(.155,.236,.390),.801)
	check_fit(facility.crane_remote,Vector3(.125,.085,.242),.741)
	for row in Catalog.entries():
		if row.recipe=="equip_tool":
			check(row.size==FasteningTool.ENVELOPE and row.shapes[0][2].origin==FasteningTool.CENTER,"Preview and delivery use the same registration")
	check_belt(bench,gun)
	await check_action()
	facility.queue_free()
	await process_frame
	print("B.7.5 tools · %s checks · %s failures" % [checks,failures])
	quit(int(failures>0))

func check_fit(item: InteractableObject,before: Vector3,limit: float) -> void:
	var shape := item.get_node("CollisionShape3D") as CollisionShape3D
	var dims: Vector3 = shape.shape.size
	var ratio := dims/before
	check(maxf(ratio.x,maxf(ratio.y,ratio.z))<=limit,"Compact envelope "+item.name)
	var profile := item.definition.held_profile
	check(profile.envelope==shape.shape and profile.envelope_transform==shape.transform,"Held item uses live shape")
	var bounds := AABB(shape.position-dims*.5,dims).grow(.0001)
	var measured := AABB()
	for part in WorkshopEquipmentVisual.model_meshes(item):
		var local := item.global_transform.affine_inverse()*part.global_transform
		var extent := local*part.mesh.get_aabb()
		measured = extent if not measured.has_volume() else measured.merge(extent)
		check(bounds.encloses(extent),"%s should enclose %s %s" % [item.name,part.name,extent])
	print("TOOL ",item.name," envelope mm ",dims*1000," visual mm ",measured.size*1000)
	check(bounds.has_point(item.definition.grip.center),"Grip remains inside profile")

func check_belt(bench: WorkshopEquipmentBench,gun: FasteningTool) -> void:
	var belt := bench.packed_belt
	var sleeve := bench.registry[WorkshopEquipmentBench.DEEP] as WorkshopWearable
	var eq := actor.equipment
	var shop := eq.workshop
	check(shop.wear(belt,true).is_empty(),"Wear bench belt")
	check(eq.pick_up(sleeve).ok and shop.install(sleeve,0,0).is_empty(),"Install deep pouch")
	check(shop.transfer(gun,sleeve.storage).is_empty(),"Load compact tool")
	var count := 0
	# Exercise every cell and orientation on the loaded rig.
	for cell in belt.mounting_cells-sleeve.footprint+1:
		for turn in [0,180]:
			if turn and not sleeve.reversible: continue
			check(shop.rearrange(sleeve,cell,turn).is_empty(),"Move occupied pouch")
			var display := Node3D.new()
			facility.add_child(display)
			WorkshopEquipmentVisual.build_belt(display,belt)
			var pocket := display.get_node(String(sleeve.definition.object_id))
			var replica := pocket.get_node(String(gun.definition.object_id)) as Node3D
			check(replica.transform.is_equal_approx(WorkshopEquipmentVisual.dock(sleeve,gun,turn!=0)),"Draw starts at the same rendered pose")
			var grip := display.to_local(replica.to_global(FasteningTool.HANDLE_CENTER))
			print("CELL ",cell," turn ",turn," grip ",grip)
			check(Vector2(grip.x,grip.z).length()>.14,"Grip lies outside belt center")
			display.free()
			count += 1
	print("BELT independent placements ",count)

func check_action() -> void:
	var mixer := FacilitySound.for_source(tool)
	mixer.cue_started.connect(func(cue,source,_voice):
		if source==tool: cues.append(cue))
	var panel := piece("ToolTestPanel",Vector3(3.3,1.4,4.38),Vector3(.4,.4,.04))
	var backing := piece("ToolTestSupport",Vector3(3.3,1.4,4.46),Vector3(.4,.4,.10))
	await frames(3)
	var from := Vector3(3.3,1.4,3.3)
	var shot: InstalledFastener = tool.rounds.back()
	var before := tool.rounds.duplicate()
	for i in 12: tool.fire_ray(Vector3(0,2.7,2.9),Vector3.UP,actor)
	check(tool.rounds==before and not tool._spin and cues.has(&"denied"),"Refusal preserves ammunition and drive")
	tool.rounds.clear()
	check(tool.fire_ray(from,Vector3.BACK,actor)=="MAGAZINE EMPTY" and not tool._spin and cues.has(&"uni_empty"),"Empty trigger has its own cue and no motion")
	tool.rounds.assign(before)
	var status := tool.fire_ray(from,Vector3.BACK,actor)
	check(status.begins_with("INSTALLED") and shot.a==panel and shot.b==backing and tool._spin==1,"Install stroke follows accepted connection · "+status)
	await frames(5)
	check(tool._sleeve.position.z>FasteningTool.MUZZLE.z+.009 and not tool._driver.basis.is_equal_approx(Basis.IDENTITY),"Driven contact and rotation")
	await frames(15)
	check(tool._spin==0 and tool._sleeve.position.is_equal_approx(FasteningTool.MUZZLE),"Spring returns to physical muzzle")
	check(cues.has(&"uni_install") and cues.has(&"wrench_tick") and cues.has(&"wrench_snap"),"Install cycle, chatter and clunk")
	tool.removing = true
	status = tool.fire_ray(from,Vector3.BACK,actor)
	check(status.begins_with("RECOVERED") and tool.rounds.back()==shot and tool._spin==-1,"Reverse drive follows recovery · "+status)
	await frames(19)
	check(not tool._spin and cues.has(&"uni_remove") and cues.has(&"bolt_out"),"Reverse stroke returns and signals extraction")
	check(cues.count(&"denied")<=3 and mixer._active.size()<=FacilitySound.MAX_VOICES,"Burst limited by existing voice budget")
	print("DRIVE ",cues)
	# A direct inventory operation can deactivate the body mid-stroke.
	tool.removing = false
	check(tool.fire_ray(from,Vector3.BACK,actor).begins_with("INSTALLED"),"Immediate second cycle")
	await frames(4)
	tool.process_mode = Node.PROCESS_MODE_DISABLED
	check(not tool._spin and tool._sleeve.position==FasteningTool.MUZZLE,"Stow resets mechanism before preview")
	tool.process_mode = Node.PROCESS_MODE_INHERIT
	await frames(2)
	check(not tool._spin and tool._driver.rotation.z==0.,"No stale motion on redraw")
