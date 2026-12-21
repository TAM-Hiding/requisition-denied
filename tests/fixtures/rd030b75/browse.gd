extends "res://tests/fixtures/rd030a/catalog.gd"
## Exercise the live Hall panel. Select filtered list rows through the same
## signals as a click when scrolled offscreen. Click every OEM order button.
var ui: ScrapPanel
var seen := {}
var shots := ["oem_arm_wayfarer_left","oem_arm_wayfarer_right","oem_leg_lw2_left","oem_leg_lw2_right","oem_leg_lw2h_left","oem_leg_lw2h_right","equip_tool"]
var directory := OS.get_environment("OEM_CAPTURE")

func run() -> void:
	var world := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	ui = world.robotics_session.scrap_panel
	var source: ScrapSupply = world.scrap_supply
	for tab in [0,1,4]:
		ui._tabs[tab].pressed.emit()
		var choices: Array = {0:source.catalog,1:source.vehicle_catalog,4:source.equipment_catalog}[tab]
		check(choices.size()==ui.stock.item_count,"Catalog tab %d" % tab)
		for i in choices.size():
			ui.stock.item_selected.emit(i)
			var row: Dictionary = choices[i]
			var label := ui.product if tab==4 else ui.detail
			check(ui.selected==i and label.text.contains(row.title) and ui.stock.get_item_text(i).contains(row.title),row.recipe)
			if tab==4:
				check(framed(),"Equipment "+row.recipe)
				if row.recipe in shots: await capture(row.recipe)
		print("Stock tab ",tab," rows ",choices.size())
	ui._tabs[3].pressed.emit()
	for i in ScrapPanel.HandlingJig.LABELS.size():
		ui.stock.item_selected.emit(i)
		check(ui.selected==i and ui.stock.get_item_text(i)==ScrapPanel.HandlingJig.LABELS[i] and not ui.detail.text.is_empty(),"Hall jig %d" % i)
	for i in 3: await process_frame
	ui.get_viewport().notify_mouse_entered()
	click(ui._tabs[2].get_global_rect().get_center())
	check(ui.oem_mode,"Pointer enters OEM tab")
	var first := source.next_id
	var count := source.oem_catalog.size()
	for i in ui.stock.item_count:
		ui.stock.item_selected.emit(i)
		check(ui.selected==i and framed(),"Unfiltered item %d" % i)
	ui.filters.get_child(4).pressed.emit()
	for i in ScrapPanel.PROTOTYPES.size():
		ui.stock.item_selected.emit(i)
		check(ui.selected==count+i and framed() and ui.product.text.contains(ScrapPanel.PROTOTYPES.values()[i]),"Filtered jig %d" % i)
	check(source.next_id==first,"No serial allocation during browsing")
	for group in [1,2,3]:
		for frame in 2: await process_frame
		click(ui.filters.get_child(group).get_global_rect().get_center())
		for frame in 2: await process_frame
		var previous := -1
		for i in ui.stock.item_count:
			var at := ui.stock.get_item_rect(i).get_center()
			if ui.stock.get_global_rect().has_point(ui.stock.global_position+at) and ui.stock.get_v_scroll_bar().value==0.:
				click(ui.stock.global_position+at)
			else:
				ui.stock.item_selected.emit(i)
			var index := ui.selected
			var row := source.oem_catalog[index]
			var category := 1 if row.kind=="arm" else (2 if row.kind=="leg" else 3)
			check(category==group and previous<index and not seen.has(row.recipe),"Stable group "+row.recipe)
			seen[row.recipe] = true
			previous = index
			check(ui.stock.get_item_text(i)==row.title and ui.product.text.contains(row.recipe) and ui.product.text.contains(row.title),"Model identity "+row.recipe)
			check(framed(),"In frame "+row.recipe)
			await physics_frame
			var serial := source.next_id
			click(ui.dispense_button.get_global_rect().get_center())
			var body := world.get_node_or_null("Scrap_%d" % serial) as VehicleModule
			check(body!=null and ui.feedback.text.contains(row.title),"Deliver "+row.recipe+" "+ui.feedback.text)
			if not body: continue
			check(body.get_meta(&"stock_recipe")==row.recipe and body.handedness==row.handedness and body.definition.display_name==row.title,"Physical identity "+row.recipe)
			if row.recipe.begins_with("oem_arm_wayfarer") or row.recipe.begins_with("oem_leg_lw"):
				var mounted := Basis(Vector3.RIGHT,PI)
				if group==1:
					var side: int = row.handedness
					mounted = Basis(Vector3.UP*side,Vector3.RIGHT*side,Vector3.FORWARD)
				check(matches_delivery(body,Transform3D(mounted,Vector3.ZERO)),"All shell pieces at installed orientation "+row.recipe)
				print(row.title," · ",ui.preview.model.get_child_count()," meshes · ",body.definition.object_id)
				if row.recipe in shots: await capture(row.recipe)
			body.queue_free()
	check(seen.size()==count and source.next_id==first+count,"Delivered each OEM article exactly once")
	ui._tabs[2].pressed.emit()
	check(ui.stock.item_count==count+ScrapPanel.PROTOTYPES.size() and ui.selected==0,"Fresh tab restores all")
	world.queue_free()
	for i in 3: await physics_frame
	print("B.7.5 terminal · %d deliveries · %d checks · %d failures" % [seen.size(),checks,failures])
	quit(int(failures>0))

func click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	ui.get_viewport().push_input(motion,true)
	for down in [true,false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = point
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		ui.get_viewport().push_input(mouse,true)

func framed() -> bool:
	var t := ui.preview
	var h: float = t.camera.size*.5
	var w: float = h*t.viewport.size.x/t.viewport.size.y
	if t.model.get_child_count()==0 or h<=0.: return false
	for m: MeshInstance3D in t.model.get_children():
		var box := (t.camera.transform.affine_inverse()*t.model.transform*m.transform)*m.mesh.get_aabb()
		if box.position.x < -w or box.end.x > w or box.position.y < -h or box.end.y > h or box.end.z > -t.camera.near: return false
	return true

func matches_delivery(body: VehicleModule,mount: Transform3D) -> bool:
	var live := body.find_children("*","MeshInstance3D",true,false).filter(func(m): return m.visible)
	var preview := ui.preview.model
	if live.size()!=preview.get_child_count() or live.size()<20: return false
	for i in live.size():
		var displayed := preview.get_child(i) as MeshInstance3D
		var actual := live[i] as MeshInstance3D
		var relative := body.global_transform.affine_inverse()*actual.global_transform
		if not displayed.transform.is_equal_approx(mount*relative): return false
		if not displayed.mesh.get_aabb().is_equal_approx(actual.mesh.get_aabb()): return false
	return true

func capture(recipe: String) -> void:
	ui.stock.ensure_current_is_visible()
	for i in 3: await process_frame
	check(ui.size.x<=800 and ui.size.y<=490 and ui.specs.size.y>=60,"Panel fits "+recipe)
	if directory.is_empty(): return
	if DisplayServer.get_name()!="headless":
		ui.preview._frame()
		var screen := ui.get_viewport() as SubViewport
		screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		for i in 3: await RenderingServer.frame_post_draw
		check(screen.get_texture().get_image().save_png(directory.path_join(recipe+".png"))==OK,"Save screen")
		screen.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	else:
		preload("res://tests/fixtures/rd030b75/browse_export.gd").save(ui,directory.path_join(recipe+".json"))
