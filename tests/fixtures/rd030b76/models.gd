extends "res://tests/fixtures/rd030b75/browse.gd"
## Physical OEM delivery and skin/collider metrology. Cart assembly uses
## scripted positioning and the production drilling, connection and latch API.
const Flat := preload("res://scripts/robotics/flat_power.gd")
const MeshCapture := preload("res://tests/fixtures/rd030b76/mesh_capture.gd")
var output := OS.get_environment("RD76_MODELS")
var stock := {}
var supply: ScrapSupply
var world: Node
var visual := {}

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	ui = world.robotics_session.scrap_panel
	supply = world.scrap_supply
	for row in supply.vehicle_catalog+supply.oem_catalog:
		check(not stock.has(row.recipe),"Unique model "+row.recipe)
		stock[row.recipe] = row
	var actor: OtisController = world.get_node("Otis")
	actor.view_camera.third_person = true
	actor.view_camera.restore_view()
	for tick in 4: await physics_frame
	record("otis",[actor.get_node("ICF01_Wayfarer")],actor.global_transform)
	# Record the unchanged direct-mount controls alongside replacements.
	for id in ["veh_battery_1","veh_battery_2","veh_battery_3",VehicleCatalog.SPRINT]:
		var legacy := supply.create_article(stock[id],supply.next_id,Transform3D(Basis.IDENTITY,Vector3.UP*25)) as VehicleModule
		measure(legacy,stock[id],false)
		legacy.queue_free()
	await physics_frame
	ui.get_viewport().notify_mouse_entered()
	click(ui._tabs[2].get_global_rect().get_center())
	for tick in 2: await process_frame
	click(ui.filters.get_child(3).get_global_rect().get_center())
	for tick in 2: await process_frame
	var delivered := 0
	for i in ui.stock.item_count:
		var row := supply.oem_catalog[ui.stock.get_item_metadata(i)]
		if not Flat.is_pack(row.recipe) and not Flat.is_socket(row.recipe): continue
		ui.stock.item_selected.emit(i)
		ui.stock.ensure_current_is_visible()
		await physics_frame
		check(framed() and ui.product.text.contains(row.title) and ui.product.text.contains(row.rating),"Browse "+row.recipe)
		var serial := supply.next_id
		click(ui.dispense_button.get_global_rect().get_center())
		var part := world.get_node_or_null("Scrap_%d"%serial) as VehicleModule
		check(part and part.get_meta("stock_recipe")==row.recipe and ui.feedback.text.contains(row.title),"Order "+row.recipe)
		if not part: continue
		delivered += 1
		measure(part,row,true)
		if row.kind=="battery":
			check(part.get_node("FuelGauge").level==5 and part.charge_wh==row.capacity_wh,"Full on delivery")
			part.charge_wh = row.capacity_wh*.45
			check(part.get_node("FuelGauge").level==3,"Partial charge visible")
			part.charge_wh = 0.
			check(part.get_node("FuelGauge").level==0,"Dark on discharge")
		else:
			check(part.get_node("EmptyTray").visible,"Open tray marked")
		part.queue_free()
	check(delivered==10,"Five batteries plus five matching receivers")
	if visual.has("oem_bp_05"):
		var reduction: float = 1.-visual.oem_bp_05.get_volume()/visual.veh_battery_3.get_volume()
		print("Largest external volume reduction %.2f%%" % (reduction*100.))
		check(reduction>=.30 and visual.oem_bp_05.size.y<visual.veh_battery_3.size.y,"Guard-inclusive reduction")
	for i in Flat.PACKS.size():
		await physics_frame
		await install(i)
	world.queue_free()
	for i in 4: await physics_frame
	print("B.7.6 stock and mounting · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func record(key: String,parts: Array,frame: Transform3D) -> void:
	if not output.is_empty():
		check(MeshCapture.save(output.path_join(key+".json"),parts,frame)==OK,"Record "+key)

func measure(body: VehicleModule,row: Dictionary,flat: bool) -> void:
	var box := AABB()
	var triangles := 0
	var first := true
	var frame := body.global_transform.affine_inverse()
	for piece: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		if not piece.is_visible_in_tree() or not piece.mesh: continue
		var t := frame*piece.global_transform
		for k in piece.mesh.get_surface_count():
			var data := piece.mesh.surface_get_arrays(k)
			var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			for point in points:
				if first:
					box = AABB(t*point,Vector3.ZERO)
					first = false
				else:
					box = box.expand(t*point)
			triangles += int((data[Mesh.ARRAY_INDEX].size() if data[Mesh.ARRAY_INDEX]!=null else points.size())/3.)
	var collider: AABB = supply.contact_profile(row).bounds
	visual[row.recipe] = box
	print("%s · visual %s mm · %.3f L · shape %s mm · %.2f kg · %d Wh · %d W · %d triangles" %
		[row.recipe,box.size*1000,box.get_volume()*1000,collider.size*1000,row.mass,row.capacity_wh,row.power_w,triangles])
	if flat:
		check(box.size.distance_to(row.size)<.00005 and box.position.distance_to(collider.position)<.00005,"Guards at actual envelope "+row.recipe)
		check(collider.size.distance_to(row.size)<.00005 and absf(collider.position.y)<.00005,"Collider and datum "+row.recipe)
		check(absf(body.mass-row.mass)<.001 and body.service_class()==row.service_class,"Mass and class "+row.recipe)
		var legends := body.find_children("Stamped*","MeshInstance3D",false,false)
		check(not legends.is_empty() and legends[0].mesh.get_aabb().has_surface(),"Physical markings "+row.recipe)
	record(row.recipe,[body],body.global_transform)

func install(i: int) -> void:
	var rows := OemPlatform.preview(1)
	rows.resize(5)
	var top := VehicleReference.DECK_Y+.009
	var socket: Dictionary = stock[Flat.SOCKETS[i]]
	var datum := Transform3D(Basis.IDENTITY,Vector3(.120,top,0))
	rows.append({"entry":stock.veh_cluster,"pose":Transform3D(Basis.IDENTITY,Vector3(-.263,top+.008,0)),
		"bolt":Vector3(.108,.019,0)})
	rows.append({"entry":socket,"pose":datum,"bolt":Vector3(.017-socket.size.x*.5,.027,socket.size.z*.5-.017)})
	rows.append({"entry":stock[Flat.PACKS[i]],"pose":datum.translated_local(Flat.SEAT),"socket":6})
	var rig := OemPlatform.assemble_plan(supply,rows,AABB(Vector3(-.42,0,-.43),Vector3(.84,.62,.86)))
	check(rig.ok,"Drilled test cart "+socket.title+" "+rig.error)
	if not rig.ok: return
	var pack: VehicleModule = rig.parts[7]
	var tray: VehicleModule = rig.parts[6]
	for tick in 12: await physics_frame
	var bus: Dictionary = world.machines.describe(rig.parts[5])
	check(bus.controlled and bus.batteries==[pack] and is_equal_approx(bus.available_w,pack.peak_w),"Physical supply "+pack.name)
	check(not tray.get_node("EmptyTray").visible and absf(tray.get_node("Keeper2").rotation.y)<.001,"Keeper closed")
	check(pack.charge_wh < pack.capacity_wh and pack.charge_wh > 0,"Actual standing draw")
	record("cart%d"%(i+1),rig.parts,rig.parts[0].global_transform)
	print(socket.title," · ",bus.available_w," W available · ",pack.charge_wh," Wh")
