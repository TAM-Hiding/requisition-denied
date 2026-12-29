extends SceneTree
## Input replay for the actual editor and Builder session. Use an isolated
## profile. With a display, --snapshots saves viewport captures and --step
## pauses at each view until Space. These switches are independent.
const Session = preload("res://scripts/builder/session.gd")
const Files = preload("res://scripts/builder/files.gd")
const Plan = preload("res://scripts/builder/plan.gd")
const Library = preload("res://scripts/builder/library.gd")
var session
var ed
var panels
var canvas
var checks := 0
var failed := 0
var snapshots := false
var saves := ""
var edits := 0
var step_views := false
var mouse_position := Vector2.ZERO

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, text: String) -> bool:
	checks += 1
	if not ok:
		failed += 1
		push_error("Builder UI · "+text)
	return ok

func frames(n := 3) -> void:
	for i in n:
		await process_frame

func capture(title: String) -> void:
	print("UI ",title," · ",ed.current().rooms.size()," rooms · ",ed.current().items.size()," items · ",panels.report_label.text)
	if not snapshots and not step_views: return
	await frames(5)
	await RenderingServer.frame_post_draw
	if snapshots:
		var image := root.get_texture().get_image()
		check(image.save_png(saves.path_join(title+".png"))==OK,"Saved viewport "+title)
	if step_views:
		paused = true
		var overlay := CanvasLayer.new()
		overlay.layer = 120
		var label := Label.new()
		label.text = "   UI REPLAY    /    " + title + "     •     Space to advance   "
		label.add_theme_font_size_override("font_size",16)
		var style := StyleBoxFlat.new()
		style.bg_color = Color("114c4b")
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		label.add_theme_stylebox_override("normal",style)
		overlay.add_child(label)
		root.add_child(overlay)
		label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP,Control.PRESET_MODE_MINSIZE,4)
		while not Input.is_key_pressed(KEY_SPACE): await process_frame
		while Input.is_key_pressed(KEY_SPACE): await process_frame
		overlay.queue_free()
		paused = false
		await frames()

func key(code: Key, ctrl:=false, shift:=false) -> void:
	for pressed in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.ctrl_pressed = ctrl
		event.shift_pressed = shift
		event.pressed = pressed
		root.push_input(event,true)

func mouse(point: Vector2, down: bool, shift:=false, ctrl:=false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	move.relative = point-mouse_position
	mouse_position = point
	move.button_mask = MOUSE_BUTTON_MASK_LEFT if not down else 0
	move.shift_pressed = shift
	move.ctrl_pressed = ctrl
	root.push_input(move,true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = down
	event.shift_pressed = shift
	event.ctrl_pressed = ctrl
	root.push_input(event,true)

func click(point: Vector2, shift:=false, ctrl:=false) -> void:
	mouse(point,true,shift,ctrl)
	mouse(point,false,shift,ctrl)

func button(text: String) -> void:
	var node: Button = panels.buttons.get(text)
	if not check(is_instance_valid(node) and node.is_visible_in_tree() and not node.disabled,"Button available "+text): return
	if panels.inspector.is_ancestor_of(node):
		panels.scroll.ensure_control_visible(node)
		await frames()
	click(node.get_global_rect().get_center())
	await frames()

func at(point: Vector3) -> Vector2:
	return canvas.global_position + canvas.camera.unproject_position(point)

func select(id: String) -> void:
	# The outline emits this signal even for a reselected or covered part.
	for i in panels.tree.item_count:
		if panels.tree.get_item_metadata(i) == id:
			panels.tree.item_clicked.emit(i,Vector2.ZERO,MOUSE_BUTTON_LEFT)
			await frames()
			check(ed.selected().id==id,"Outline selects "+id)
			return
	check(false,"Missing outline entry "+id)

func edit(values: Dictionary) -> void:
	# Populate visible inspector fields, then submit through a focused
	# LineEdit with an actual Enter event. No mutations to the document.
	for key_name in values:
		if not check(panels.fields.has(key_name),"Field "+key_name): return
		var field: Control = panels.fields[key_name]
		if field is LineEdit: field.text = str(values[key_name])
		elif field is CheckBox: field.button_pressed = values[key_name]
		elif field is OptionButton:
			for i in field.item_count:
				if field.get_item_metadata(i)==values[key_name]: field.select(i)
			check(field.get_selected_metadata()==values[key_name],"Option "+str(values[key_name]))
	var input: LineEdit = panels.fields.name
	panels.scroll.ensure_control_visible(input)
	await frames()
	input.grab_focus()
	key(KEY_ENTER)
	await frames()
	edits += 1
	check(not ed.draft.is_empty(),"Submission creates a preview")

func accept() -> bool:
	if not check(not ed.draft.is_empty() and ed.draft_error=="","Valid staged change · "+ed.draft_error): return false
	key(KEY_ENTER)
	await frames()
	return check(ed.draft.is_empty(),"Enter commits once")

func place(kind: String, point: Vector3) -> bool:
	for i in panels.palette.item_count:
		if panels.palette.get_item_metadata(i) != kind: continue
		panels.palette.select(i)
		panels.palette.item_selected.emit(i)
		await frames()
		if not check(ed.tool=="Place" and ed.placement==kind,"Select catalogue "+kind): return false
		var pos := at(point)
		if not check(canvas.get_global_rect().has_point(pos),"Visible placement "+kind): return false
		click(pos,true)
		await frames()
		return check(not ed.draft.is_empty() and ed.selected().get("kind")==kind,"Click to preview "+kind+" · "+panels.report_label.text)
	return check(false,"Missing catalog part "+kind)

func authored_pair() -> bool:
	await capture("01-blank")
	await button("Draw")
	if not check(ed.tool=="Draw","Draw receives mouse click"): return false
	mouse(at(Vector3(-6,0,-4.5)),true)
	mouse(at(Vector3(6,0,4.5)),false)
	await frames()
	if not check(ed.doc.rooms.is_empty() and ed.draft.rooms.size()==1,"Drawing stays private until acceptance"): return false
	await edit({"name":"Receiving shop","w":"12000 mm","d":"9 m","h":"6"})
	if not await accept(): return false
	var shop: String = ed.doc.rooms[0].id
	check(ed.doc.rooms[0].w==12 and ed.doc.rooms[0].d==9,"Clear dimensions with m and mm")
	await button("Attach room")
	if not check(ed.draft.get("rooms",[]).size()==2 and ed.draft.links.size()==1,"Attach room stages both faces and door"): return false
	await edit({"name":"Parts store"})
	if not await accept(): return false
	var id: String = ed.doc.links[0].id
	check(ed.doc.rooms[1].w==6.0 and ed.doc.rooms[1].d==6.0 and is_equal_approx(ed.doc.rooms[1].x,9.2),"Sibling clear size and exact shared wall")
	await select(id)
	await edit({"offset":"2800 mm","w":"3400 mm"})
	if not check(ed.draft_error!="" and panels.accept_button.disabled and is_equal_approx(ed.doc.links[0].w,2.4),"Invalid leaf pocket blocked"): return false
	await edit({"offset":"350 mm","w":"1.8 m","travel":"940 mm"})
	if not await accept(): return false
	check(is_equal_approx(ed.doc.links[0].offset,.35) and ed.doc.links[0].w==1.8,"Door correction applied")
	await capture("02-adjusted-door")
	key(KEY_Z,true)
	await frames()
	check(is_equal_approx(ed.doc.links[0].w,2.4) and ed.doc.links[0].offset==0,"Undo door")
	key(KEY_Z,true,true)
	await frames()
	check(ed.doc.links[0].w==1.8 and ed.doc.links[0].id==id,"Redo keeps identity")
	key(KEY_Z,true)
	await frames()
	await select(shop)
	await button("Move wall")
	if not await accept(): return false
	var adjusted: Dictionary = ed.doc.duplicate(true)
	check(is_equal_approx(adjusted.rooms[0].w,12.1) and is_equal_approx(adjusted.rooms[1].w,5.9),"All shared wall dependents moved")
	key(KEY_Z,true)
	await frames()
	check(ed.doc.rooms[0].w==12 and ed.doc.rooms[1].w==6,"One undo restores both bays")
	key(KEY_Z,true,true)
	await frames()
	check(ed.doc==adjusted,"One redo restores full shared wall")
	key(KEY_Z,true)
	await frames()
	# Stage an unambiguous loading conflict, then fix by dragging the same rack.
	if not await place("material_storage_rack",Vector3(4.55,0,0)): return false
	var rack: String = ed.selected().id
	var obstruction := false
	for issue in ed.issues:
		if issue.id==rack and issue.message.contains("mm"): obstruction = true
	if not check(obstruction,"Rack highlights measured freight shortfall"): return false
	await capture("03-rack-clearance")
	mouse(at(Vector3(4.55,0,0)),true,true)
	mouse(at(Vector3(2.55,0,2.4)),false,true)
	await frames()
	if not check(absf(ed.selected().x-2.55)<.002 and absf(ed.selected().z-2.4)<.002,"Drag updates one pending fitting"): return false
	for issue in ed.issues: check(issue.id!=rack,"Previous approach is clear")
	await capture("04-clear-approach")
	key(KEY_ESCAPE)
	await frames()
	check(Plan.get_record(ed.doc,rack).is_empty(),"Esc restores pre-drag state")
	await select(shop)
	var types: OptionButton = panels.inspector.find_child("OpeningType",true,false)
	if not check(is_instance_valid(types),"Opening selector"): return false
	types.select(4)
	await button("Add opening")
	if not check(ed.selected().kind=="vent","Vent preview before sill correction"): return false
	await edit({"name":"Intake","w":"1200 mm","h":"1200 mm","sill":"3650 mm"})
	if not await accept(): return false
	if not check(ed.doc.links.size()==2,"Duct and door share one boundary"): return false
	# A real catalogue placement on the derived vent mouth. Wrong facing
	# must be rejected before the matching 90 degree rotation is applied.
	for i in panels.palette.item_count:
		if panels.palette.get_item_metadata(i)=="duct":
			panels.palette.item_selected.emit(i)
			break
	await frames()
	var mouth := at(Vector3(6,4.25,0))
	click(mouth)
	await frames()
	if not check(ed.draft.is_empty() and canvas.connection_error.contains("face"),"Reject misaligned vent connection"): return false
	for i in 6: key(KEY_R)
	click(mouth)
	await frames()
	if not check(ed.selected().get("kind")=="duct" and is_equal_approx(ed.selected().x,5.0) and is_equal_approx(ed.selected().y,3.65),"Duct meets flush vent mouth"): return false
	key(KEY_ESCAPE)
	await frames()
	await capture("05-plan")
	return true

func furnishings() -> bool:
	# Treat the example as a bill of materials and surveyed positions.
	# All fittings are recreated via the catalogue and inspector.
	var reference := Library.example()
	for rec: Dictionary in reference.items:
		var point: Vector3 = Plan.pose(reference,rec).origin
		if not await place(rec.kind,point): return false
		var changes := {"name":rec.name,"x":rec.x,"y":rec.y,"z":rec.z,"yaw":rad_to_deg(rec.yaw)}
		if panels.fields.has("w"): changes.merge({"w":rec.w,"h":rec.h,"d":rec.d})
		for field in ["energy","recipe","charge"]:
			if rec.has(field): changes[field] = rec[field]
		await edit(changes)
		if not await accept(): return false
		if not check(ed.selected().kind==rec.kind and ed.selected().name==rec.name,"Name and type preserved"): return false
	check(ed.doc.items.size()==reference.items.size(),"Every requested item created in the UI")
	for issue in ed.issues: check(not issue.blocking,"Room fit · "+issue.message)
	key(KEY_2)
	await frames()
	key(KEY_F,false,true)
	await frames()
	check(canvas.view=="Orbit","Perspective view")
	await capture("06-perspective")
	key(KEY_1)
	await frames()
	# Confirm that numeric fields consume editor shortcuts.
	var x: LineEdit = panels.fields.x
	x.grab_focus()
	key(KEY_D,true)
	check(ed.draft.is_empty(),"Editing a number cannot duplicate a room")
	key(KEY_ESCAPE)
	await frames()
	check(not x.has_focus(),"Esc leaves numeric editing")
	return true

func play_return() -> bool:
	var pristine: Dictionary = ed.doc.duplicate(true)
	var view: Dictionary = canvas.pose()
	var ids: Array = ed.selection.duplicate()
	var count: int = ed.history.size()
	key(KEY_F6)
	for i in 80:
		await process_frame
		if not session.busy: break
	if not check(is_instance_valid(session.world) and session.world.world_ready and not ed.visible,"F6 builds a live department · "+session.last_error): return false
	var otis: Node3D = session.world.get_node("Otis")
	var room: FacilityRoom = session.world.location_at(otis.global_position)
	check(room!=null and room.room_id==pristine.rooms[0].id,"Correct lower spawn")
	await capture("07-otis")
	key(KEY_F6)
	for i in 80:
		await process_frame
		if not session.busy and session.world==null: break
	check(ed.visible and ed.can_process() and not session.world,"F6 retires world and restores editor")
	check(ed.history.size()==count and ed.doc==pristine and canvas.pose()==view and ed.selection==ids,"Design, history, selection and view are intact")
	await capture("08-return")
	return true

func save_department() -> void:
	var target := Files.root().path_join("Trial-"+Library.uid()+".rdplan")
	key(KEY_S,true,true)
	await frames()
	if not check(ed._dialog.visible,"Save As dialog"): return
	ed._dialog.hide()
	ed._dialog.file_selected.emit(target)
	await frames()
	check(ed.path==target and FileAccess.file_exists(target) and not ed.dirty(),"Save As completed · "+panels.report_label.text)
	check(Files.recent()==target and Files.revision(Files.read_plan(target))==Files.revision(ed.doc),"Recovery and round trip")
	check(FileAccess.file_exists(Files.autosave()),"Separate interrupted-work copy")
	print("UI saved ",target)

func file_action(action: String, filename: String) -> void:
	ed.open_file(action)
	await frames()
	if not check(ed._dialog.visible,"File picker opens for "+action): return
	ed._dialog.hide()
	ed._dialog.file_selected.emit(filename)
	await frames()

func five_spaces() -> void:
	var module := Files.root().path_join("Store-"+Library.uid()+".rdplan")
	var output := Files.root().path_join("Exchange-"+Library.uid()+".rdplan")
	await select("store")
	await file_action("Template",module)
	if not check(Files.read_plan(module).get("rooms",[]).size()==1,"Store exported as a reusable module"): return
	var width: LineEdit = panels.inspector.find_child("AttachWidth",true,false)
	var depth: LineEdit = panels.inspector.find_child("AttachDepth",true,false)
	width.text = "3 m"
	depth.text = "12400 mm"
	await button("Attach room")
	await edit({"name":"Service corridor"})
	if not await accept(): return
	var corridor: String = ed.selected().id
	var copies := []
	for direction in [-1,1]:
		await file_action("Insert",module)
		if not check(ed.draft.get("rooms",[]).size()==4+copies.size(),"Insert room from template"): return
		await edit({"name":"Store "+str(copies.size()+1),"x":18.6,"z":3.1*direction})
		if not await accept(): return
		var copy: String = ed.selected().id
		copies.append(copy)
		var ports := []
		for opening in ed.doc.links:
			if opening.a==copy: ports.append(opening.id)
		if not check(ports.size()==2,"Independent intake and door"): return
		for port in ports:
			await select(port)
			await button("Pair to adjacent room")
			if not await accept(): return
			check(ed.selected().b==corridor,"Pair external connection to service corridor")
	await select(copies[0])
	await edit({"h":"6200 mm"})
	if not await accept(): return
	check(is_equal_approx(ed.selected().h,6.2) and Plan.get_record(ed.doc,copies[1]).h==6.0,"Independent copy heights")
	for issue in ed.issues: check(not issue.blocking,"Five spaces · "+issue.message)
	key(KEY_F,false,true)
	await frames()
	await capture("10-five-spaces")
	await file_action("Export",output)
	var exported := Files.read_plan(output)
	check(not exported.has("error") and Files.revision(exported)==Files.revision(ed.doc),"Reopen portable five-space export")
	print("UI exported ",output)

func extra_tools() -> void:
	var before: Dictionary = ed.doc.duplicate(true)
	await button("Generate")
	if not check(ed.draft.get("rooms",[]).size()==5 and ed.doc==before,"Seeded annex is a preview"): return
	print("UI five-room preview + rebuild ",ed.last_rebuild_ms," ms")
	await capture("09-annex")
	key(KEY_ESCAPE)
	await frames()
	check(ed.doc==before,"Cancel generation is lossless")
	await button("Generate")
	if not await accept(): return
	check(ed.doc.rooms.size()==5,"Annex commit")
	key(KEY_Z,true)
	await frames()
	check(ed.doc==before,"One undo for generated department")
	await button("Example")
	check(ed.doc.id=="returns_repair","Open packaged example")
	await select("task_wn")
	key(KEY_D,true)
	await frames()
	if not check(ed.draft.get("items",[]).size()==ed.doc.items.size()+1 and ed.selected().id!="task_wn","Ctrl+D assigns a fresh ID"): return
	key(KEY_ESCAPE)
	await frames()
	await button("Preview linear array")
	check(ed.draft.get("items",[]).size()==ed.doc.items.size()+2,"Array adds two independent lights")
	key(KEY_ESCAPE)
	await frames()
	ed.select_record("task_en",true)
	key(KEY_G,true)
	await frames()
	if not await accept(): return
	await select("task_wn")
	check("task_en" in ed.selection,"Group selection follows identity")
	key(KEY_Z,true)
	await frames()
	await select("shop")
	await button("Isolate floor")
	await button("Roof")
	check(canvas.isolate and not canvas.hide_roof,"Roof and active-floor visibility")
	await button("Roof")
	await select("upper")
	check(ed.selected().y==3.0 and canvas.hide_roof,"Select vertically overlapping start without moving either")
	key(KEY_M)
	await frames()
	click(at(Vector3(0,0,0)),true)
	click(at(Vector3(1,0,0)),true)
	check(canvas.measure.size()==2 and absf(canvas.measure[0].distance_to(canvas.measure[1])-1)<.002,"Metre measurement from mouse input")
	key(KEY_ESCAPE)
	await frames()
	check(canvas.measure.is_empty(),"Cancel tape")
	await button("Blank")
	check(ed.doc.rooms.is_empty(),"Blank restores new design")
	await button("Example")
	await five_spaces()

func cold_open() -> bool:
	var start := Time.get_ticks_usec()
	ed.open_file("Recent")
	await frames()
	print("UI cold reopen ",(Time.get_ticks_usec()-start)*.001," ms · ",panels.report_label.text)
	if not check(ed.doc.rooms.size()==2 and ed.doc.links.size()==2 and ed.doc.items.size()==Library.example().items.size(),"Reopened independent persisted design"): return false
	var rec: Dictionary = ed.doc.rooms[1]
	await select(rec.id)
	await edit({"name":"Parts and returns","d":"6400 mm"})
	if not await accept(): return false
	check(ed.doc.rooms[1].id==rec.id and is_equal_approx(ed.doc.rooms[1].d,6.4),"Cold dimension edit preserves identity")
	return await play_return()

func _run() -> void:
	snapshots = "--snapshots" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
	step_views = "--step" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless"
	if snapshots:
		saves = Files.root().path_join("walkthrough")
		DirAccess.make_dir_recursive_absolute(saves)
		print("Viewport captures · ",saves)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280,720)
	session = Session.new()
	root.add_child(session)
	current_scene = session
	ed = session.editor
	panels = ed.panels
	canvas = ed.surface
	await frames(5)
	check(panels.size.x<=1280 and panels.size.y<=720 and canvas.size.x>=600 and canvas.size.y>=360,"Workspace fits at 1280 × 720")
	if "--restore" in OS.get_cmdline_user_args():
		await cold_open()
	elif await authored_pair() and await furnishings() and await play_return():
		await save_department()
		await extra_tools()
	root.size = Vector2i(1920,1080)
	await frames()
	check(panels.size.x<=1920 and panels.size.y<=1080 and canvas.size.x>=1000 and canvas.size.y>=720,"Workspace fits at 1920 × 1080")
	session.queue_free()
	await frames(8)
	print("Builder editor · %d field submissions · %d checks · %d failures" % [edits,checks,failed])
	quit(int(failed>0))
