extends Control
## Facility Builder. A pending plan never mutates the committed plan.
## Snapshots contain pure design data and the associated selection only.
signal play_requested(spawn_id: String, resume: bool)
signal leave_requested

const Plan = preload("res://scripts/builder/plan.gd")
const Files = preload("res://scripts/builder/files.gd")
const Library = preload("res://scripts/builder/library.gd")
const Kit = preload("res://scripts/builder/kit.gd")
const Panels = preload("res://scripts/builder/editor_panels.gd")
const Surface = preload("res://scripts/builder/editor_surface.gd")
const MAX_HISTORY := 80
const ANGLES := ["yaw", "pitch", "roll"]

var doc: Dictionary = {}
var selection: Array = []
var active_floor := ""
var test_point := Vector3.INF
var path := ""
var catalog := {}
var panels = Panels.new()
var surface = Surface.new()
var history: Array = []
var future: Array = []
var committed := {}
var draft := {}
var draft_label := ""
var draft_error := ""
var original := {}
var issues: Array = []
var issue_index := 0
var grid := 0.1
var increment := 15.0
var axis := ""
var tool := "Select"
var placement := ""
var snapping := true
var datum := 0.0
var selection_mode := "record"
var last_rebuild_ms := 0.0
var _before_generate := {}
var _auto_quit := true
var _insert_yaw := 0.0
var _file_action := ""
var _prompt: ConfirmationDialog
var _dialog: FileDialog
var _next := Callable()
var _load_request := {}
var _busy := false

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_auto_quit = get_tree().auto_accept_quit
	get_tree().auto_accept_quit = false
	catalog = Library.catalog()
	add_child(panels)
	panels.setup(self)
	surface.setup(self)
	_prompt = ConfirmationDialog.new()
	_prompt.title = "Leave unsaved changes?"
	_prompt.ok_button_text = "Discard and proceed"
	_prompt.confirmed.connect(_confirm)
	add_child(_prompt)
	_dialog = FileDialog.new()
	_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_dialog.add_filter("*.rdplan", "Editable department / room")
	_dialog.file_selected.connect(file_selected)
	add_child(_dialog)
	if _load_request.is_empty():
		load_plan(Plan.blank())
	else:
		load_plan(_load_request.value, _load_request.path)
		_load_request.clear()
	resume_edit()

func _exit_tree() -> void:
	get_tree().auto_accept_quit = _auto_quit

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready() and can_process() and is_visible_in_tree():
		guard(get_tree().quit)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		surface.clear_motion()

func resume_edit() -> void:
	_busy = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	surface.clear_motion()
	surface.resume()
	surface.grab_focus()

func load_plan(value: Dictionary, source := "") -> void:
	if not is_node_ready() and _dialog == null:
		_load_request = {"value":value, "path":source}
		return
	var error := String(value.get("error", ""))
	if error.is_empty():
		error = Plan.validate(value)
	if not error.is_empty():
		notice(error)
		return
	doc = value.duplicate(true)
	path = source
	committed = doc.duplicate(true)
	draft = {}
	draft_error = ""
	original = {}
	selection = []
	active_floor = doc.floors[0].id
	selection_mode = "record"
	datum = 0
	history.clear()
	future.clear()
	active_tool("Select")
	surface.set_view("Plan")
	surface.isolate = false
	surface.hide_roof = true
	surface.reset_measure()
	rebuild()
	surface.frame(true)
	for room in doc.rooms:
		if room.get("wake",false):
			select_record(room.id)
			surface.frame()
			break
	notice("Draw on the grid or use + Room to enter exact sizes." if doc.rooms.is_empty() else
		("Opened  " + source if not source.is_empty() else "Choose a start in the tree or press F6 to play."))

func current() -> Dictionary:
	return doc if draft.is_empty() else draft

func selected() -> Dictionary:
	if selection.is_empty(): return {}
	return Plan.get_record(current(), selection.back())

func dirty() -> bool:
	return not draft.is_empty() or doc != committed

func floor_y() -> float:
	return float(Plan.get_record(current(), active_floor).get("y", 0.0))

func owner_room(record: Dictionary) -> String:
	return record.get("room", record.get("a", record.get("id", "")))

func active_room() -> Dictionary:
	var data := current()
	var id := owner_room(selected())
	for room in data.rooms:
		if room.id == id and room.floor == active_floor:
			return room
	for room in data.rooms:
		if room.floor == active_floor: return room
	return {}

func floor_change(id: String) -> void:
	active_floor = id
	selection.clear()
	selection_mode = "record"
	datum = 0.0
	active_tool("Select")
	surface.reset_measure()
	surface.update_visibility()
	panels.sync()
	surface.frame(true)

func settings(mode: String) -> void:
	selection = []
	selection_mode = mode
	active_tool("Select")
	panels.sync()
	surface.queue_redraw()

func select_record(id: String, extra := false, individual := false) -> void:
	var previous_floor := active_floor
	var next: Array = []
	if id != "":
		next.append(id)
		var rec := Plan.get_record(current(), id)
		var room := Plan.get_record(current(), owner_room(rec))
		if room.has("floor") and active_floor != room.floor:
			active_floor = room.floor
			datum = 0
			surface.update_visibility()
		if not individual and rec.get("group","") != "":
			for key in ["rooms","items","links"]:
				for other in current()[key]:
					if other.get("group","") == rec.group and other.id != id:
						next.push_front(other.id)
	if not extra: selection = []
	for key in next:
		if key in selection: selection.erase(key)
		else: selection.append(key)
	selection_mode = "record"
	panels.sync(previous_floor != active_floor)
	surface.queue_redraw()

func review_issue() -> void:
	if issues.is_empty():
		notice("No outstanding clearance notices.")
		return
	var issue: Dictionary = issues[issue_index]
	if not Plan.get_record(current(), issue.id).is_empty():
		select_record(issue.id, false, true)
		surface.frame()
	notice("%d / %d    %s" % [issue_index + 1, issues.size(), issue.message], true)
	issue_index = (issue_index + 1) % issues.size()

func notice(message: String, warning := true) -> void:
	if panels.is_inside_tree(): panels.report(message, warning)

func _summary(ok: String) -> void:
	if not draft_error.is_empty():
		notice(draft_error)
	elif not issues.is_empty():
		var first: Dictionary = issues[0]
		var priority := -1
		for warning in issues:
			var rank := int(warning.id in selection) + 2 * int(warning.blocking)
			if rank > priority:
				priority = rank
				first = warning
				if rank == 3: break
		notice(("Play blocked   ·   " if first.blocking else "Check   ·   ") + first.message)
	else:
		notice(ok, false)

func rebuild() -> void:
	var start := Time.get_ticks_usec()
	var data := current()
	issues = Library.issues(data)
	issue_index = 0
	# Structurally invalid geometry must not be sent to physics. Retain the
	# last good mesh with a red editable dimension preview in the overlay.
	if draft_error.is_empty():
		surface.rebuild(data)
	panels.sync()
	surface.queue_redraw()
	last_rebuild_ms = (Time.get_ticks_usec() - start) / 1000.0

func snapshot() -> Dictionary:
	return {"doc":doc.duplicate(true), "selection":selection.duplicate(), "floor":active_floor}

func preview(candidate: Dictionary, ids: Array, action: String, issue := "") -> void:
	if candidate.has("error"):
		notice(candidate.error)
		return
	if draft.is_empty():
		original = snapshot()
	draft = candidate
	draft_label = action
	draft_error = issue if not issue.is_empty() else Files.validate(candidate)
	selection = ids.duplicate()
	if Plan.get_record(candidate, active_floor).is_empty(): active_floor = candidate.floors[0].id
	var room := Plan.get_record(candidate, owner_room(selected()))
	if room.has("floor"): active_floor = room.floor
	selection_mode = "record"
	active_tool("Select")
	rebuild()
	_summary("Preview   ·   Enter accepts this edit. Esc cancels it.")
	surface.grab_focus()

func accept() -> void:
	if draft.is_empty(): return
	if not draft_error.is_empty():
		notice(draft_error)
		return
	history.append(original)
	if history.size() > MAX_HISTORY: history.pop_front()
	future.clear()
	doc = draft
	_clear_draft()
	panels.sync()
	surface.queue_redraw()
	_committed("Edit accepted.")

func _clear_draft() -> void:
	draft = {}
	draft_error = ""
	draft_label = ""
	original = {}
	_before_generate.clear()

func _committed(message: String) -> void:
	var warning := Files.save(doc, Files.autosave(), true)
	if warning.is_empty(): _summary(message)
	else: notice("Recovery save failed   ·   " + warning)
	surface.grab_focus()

func cancel() -> void:
	active_tool("Select")
	surface.reset_measure()
	if not draft.is_empty():
		if not _before_generate.is_empty(): surface.set_pose(_before_generate)
		restore(original)
		_summary("Preview cancelled.")
	else:
		notice("Select a room, opening or fitting.", false)
	surface.grab_focus()

func restore(state: Dictionary) -> void:
	doc = state.doc
	active_floor = state.floor
	selection = state.selection.duplicate()
	selection_mode = "record"
	_clear_draft()
	rebuild()

func step(redo := false) -> void:
	if not draft.is_empty():
		cancel()
		return
	var take := future if redo else history
	var give := history if redo else future
	if take.is_empty():
		notice("No further edits.")
		return
	give.append(snapshot())
	active_tool("Select")
	restore(take.pop_back())
	_committed("Redone." if redo else "Undone.")

func ready_to_edit() -> bool:
	if not draft.is_empty():
		notice("Accept or cancel the current preview first.")
		return false
	return true

func active_tool(next: String, kind := "") -> void:
	tool = next
	placement = kind
	_insert_yaw = 0.0
	surface.clear_motion()
	if surface.is_inside_tree():
		surface.mouse_default_cursor_shape = CURSOR_ARROW if tool == "Select" else CURSOR_CROSS
		surface.queue_redraw()
	if panels.is_inside_tree(): panels.tool_changed()

func choose(next: String, kind := "") -> void:
	if not ready_to_edit(): return
	if next == "Place" and active_room().is_empty():
		notice("Draw a room on this floor before placing equipment.")
		return
	if next in ["Draw","Place","Test"] and surface.view in ["Front","Side"]:
		surface.set_view("Plan")
	active_tool(next, kind)
	surface.grab_focus()
	match next:
		"Measure":
			surface.reset_measure()
			notice("Click two points or snap targets. Tab cycles nearby targets. Esc exits.", false)
		"Draw": notice("Drag between clear inside corners. Hold Shift to bypass snapping.", false)
		"Place": notice("Click to preview. R rotates. Elevation is relative to this floor.", false)
		"Test": notice("Click a supported point. Otis must fit on the active level.", false)
		_: notice("Ctrl+click adds to the selection. F frames it.", false)

func new_room(p: Vector3, w: float, d: float) -> void:
	if not ready_to_edit(): return
	var candidate := doc.duplicate(true)
	var id := Library.uid()
	var room := Plan.room(id,p.x,p.z,w,d,6.0,active_floor)
	room.name = "Bay %02d" % (candidate.rooms.size()+1)
	candidate.rooms.append(room)
	preview(candidate, [id], "New room")
	surface.frame()

func suggest_room() -> void:
	if not ready_to_edit(): return
	var edge := -INF
	for room in doc.rooms:
		if room.floor == active_floor:
			edge = maxf(edge, room.x + absf(cos(room.yaw))*room.w/2 + absf(sin(room.yaw))*room.d/2 + room.t)
	new_room(Vector3(edge + 4.0 if is_finite(edge) else 0.0,0,0),6,6)

func attach(id: String, side: String, w: float, d: float, offset: float, opening: String) -> void:
	if not ready_to_edit(): return
	var candidate := doc.duplicate(true)
	var parent := Plan.get_record(candidate, id)
	var along_x := side in ["E","W"]
	var span: float = float(parent.w + w if along_x else parent.d + d)*0.5 + parent.t
	var tangent := Vector3.BACK if along_x else Vector3.RIGHT
	var point := Plan.frame(candidate, id) * (tangent * offset)
	point += Plan.facing(parent.yaw,side)*span
	var room := Plan.room(Library.uid(),point.x,point.z,w,d,parent.h,parent.floor)
	room.name = "Bay %02d" % (candidate.rooms.size()+1)
	room.yaw = parent.yaw
	room.t = parent.t
	room.slab = parent.slab
	candidate.rooms.append(room)
	if opening != "":
		candidate.links.append(_link(id,room.id,side,offset,opening))
	preview(candidate,[room.id],"Attach bay")
	surface.frame(true)

func move_wall(id: String, side: String, amount: float) -> void:
	if not ready_to_edit(): return
	var candidate := doc.duplicate(true)
	var error := Plan.resize(candidate,id,side,amount)
	if not error.is_empty():
		notice(error + "  Cancel or unlink the port.")
		return
	preview(candidate,[id],"Move %s wall" % side)

func _link(a: String, b: String, side: String, offset: float, kind: String) -> Dictionary:
	var sizes := {"door":[2.4,3.0],"personnel":[1.1,2.2],
		"window":[1.6,1.1],"vent":[.8,.8],"opening":[2.4,3.0]}
	var wh: Array = sizes[kind]
	var result := Plan.link(Library.uid(),a,b,side,offset,wh[0],wh[1],"opening" if kind=="personnel" else kind)
	if kind == "window": result.sill = 1.1
	if kind == "vent": result.sill = 2.4
	return result

func add_port(id: String, side: String, offset: float, kind: String) -> void:
	if not ready_to_edit(): return
	var candidate := doc.duplicate(true)
	var peer := Plan.neighbor(candidate,id,side,offset)
	var record := _link(id,peer,side,offset,kind)
	candidate.links.append(record)
	preview(candidate,[record.id],"New port")

func pair(id: String, unlink: bool) -> void:
	var candidate := current().duplicate(true)
	var record := Plan.get_record(candidate,id)
	var other := "" if unlink else Plan.neighbor(candidate,record.a,record.side,record.offset)
	if not unlink and other.is_empty():
		notice("No matching opposing face at this offset. Align the rooms first.")
		return
	record.b = other
	preview(candidate,[id],"Unlink port" if unlink else "Pair port")

func new_floor() -> void:
	if not ready_to_edit(): return
	var candidate := doc.duplicate(true)
	var y := floor_y() + 3.0
	for room in doc.rooms:
		if room.floor == active_floor:
			y = maxf(y,floor_y()+room.h+room.slab*2.0)
	var id := Library.uid()
	candidate.floors.append({"id":id,"name":"Level %02d" % (candidate.floors.size()+1),"y":y})
	preview(candidate,[],"New level")
	active_floor = id
	selection_mode = "floor"
	panels.sync()
	surface.update_visibility()

func fill_item(p: Vector3, room_id: String, id: String) -> Dictionary:
	var s: Vector3 = catalog[placement].size
	var frame := Plan.frame(doc,room_id)
	var local := frame.affine_inverse() * p
	var record := Plan.item(id,placement,room_id,local.x,local.y,local.z,s.x,s.y,s.z)
	record.name = catalog[placement].name
	record.yaw = _insert_yaw
	if placement=="mount": record.slot = "ankle"
	if placement=="conduit": record.h = Plan.get_record(doc,room_id).h
	if placement == "light" and local.y < .001:
		record.y = maxf(0.0,Plan.get_record(doc,room_id).h-s.y-.1)
	var recipes := Kit.recipes(placement)
	if not recipes.is_empty(): record.recipe = recipes.keys()[0]
	return record

func place(p: Vector3, room_id: String) -> void:
	if room_id == "":
		notice("Place inside a room on the active level.")
		return
	var candidate := doc.duplicate(true)
	var entry := fill_item(p,room_id,Library.uid())
	candidate.items.append(entry)
	if entry.kind in Plan.WAKE_PLANT: candidate.version = 2
	preview(candidate,[entry.id],"Place fitting")

func apply_record(id: String, changes: Dictionary, mode: String) -> void:
	var candidate := current().duplicate(true)
	var rec := candidate if mode == "department" else Plan.get_record(candidate,id)
	if rec.is_empty(): return
	if rec.has("travel") and changes.has("w") and changes.w != rec.w and is_equal_approx(changes.travel, rec.travel) and is_equal_approx(rec.travel, rec.w/2.0+.04):
		changes.travel = changes.w/2.0+.04
	if changes.get("spare","")!="":
		changes.recipe = "solid_block_130mm"
		changes.finish = ""
	if changes.has("recipe") and changes.recipe != rec.get("recipe",""):
		var recipe: Dictionary = Kit.recipes(rec.kind)[changes.recipe]
		var s: Vector3 = recipe.size
		changes.merge({"w":s.x,"h":s.y,"d":s.z},true)
		if changes.has("charge"): changes.charge = minf(changes.charge,recipe.capacity)
	rec.merge(changes,true)
	# Do not upgrade an existing rectangular document for ordinary edits.
	if rec.has("floor"):
		if rec.get("shape")=="box": rec.erase("shape")
		if not rec.get("berths",false) or rec.get("shape")!="cylinder": rec.erase("berths")
		if not rec.get("wake",false):
			rec.erase("wake")
			rec.erase("window")
		if rec.has("shape") or rec.has("wake"): candidate.version = 2
	if rec.has("room"):
		if not rec.get("floating",false):
			for key in ["floating","vx","vy","vz"]: rec.erase(key)
		for key in ["spare","finish"]:
			if rec.get(key,"")=="": rec.erase(key)
		if rec.has("floating") or rec.has("finish") or rec.has("spare"): candidate.version = 2
	preview(candidate,selection,"Parameters")
	if mode != "record":
		selection_mode = mode
		panels.sync(false)

func translated(delta: Vector3) -> Dictionary:
	var candidate := current().duplicate(true)
	for room in candidate.rooms:
		if room.id in selection:
			room.x += delta.x
			room.z += delta.z
	for item in candidate.items:
		if item.id in selection and item.room not in selection:
			var v := Plan.frame(candidate,item.room).basis.inverse()*delta
			item.x += v.x
			item.y += v.y
			item.z += v.z
	for link in candidate.links:
		if link.id in selection and link.a not in selection:
			var v := Plan.frame(candidate,link.a).basis.inverse()*delta
			link.offset += v.z if link.side in ["E","W"] else v.x
			link.sill += v.y
	return candidate

func nudge(delta: Vector3) -> void:
	if selection.is_empty(): return
	var was_preview := not draft.is_empty()
	preview(translated(delta),selection,"Nudge")
	if not was_preview and draft_error.is_empty(): accept()

func rotate_selection(direction: float) -> void:
	var turn := direction * deg_to_rad(increment)
	if tool == "Place":
		_insert_yaw += turn
		surface.refresh_cursor()
		panels.tool_changed()
		surface.queue_redraw()
		return
	if selection.is_empty(): return
	var candidate := current().duplicate(true)
	for id in selection:
		var rec := Plan.get_record(candidate,id)
		if rec.has("yaw") and rec.get("room","") not in selection:
			rec.yaw = wrapf(rec.yaw + turn,-PI,PI)
	preview(candidate,selection,"Rotate")

func duplicate_records(count := 1, vector := Vector3.ZERO) -> void:
	if not ready_to_edit() or selection.is_empty(): return
	var candidate := doc.duplicate(true)
	var created := []
	var part := Library.template(doc,selection)
	var shift := vector
	if shift == Vector3.ZERO:
		var rec := selected()
		shift = Vector3.RIGHT * (float(rec.w) + float(rec.get("t",.2)))
		if rec.has("floor"): shift = Plan.frame(doc,rec.id).basis * shift
	for i in count:
		created.append_array(Library.copy_selection(candidate,selection,shift*(i+1),part))
	preview(candidate,created,"Duplicate" if count==1 else "Linear array")

func group_records() -> void:
	if not ready_to_edit() or selection.is_empty(): return
	var candidate := doc.duplicate(true)
	for id in selection:
		if not Plan.get_record(candidate,id).has("room"):
			notice("Group fittings and structural items. Rooms own their own assemblies.")
			return
	var remove: bool = selected().get("group","") != ""
	var group := Library.uid()
	for id in selection:
		var rec := Plan.get_record(candidate,id)
		if remove: rec.erase("group")
		else: rec.group = group
	preview(candidate,selection,"Ungroup" if remove else "Group")

func delete_records() -> void:
	if not ready_to_edit() or selection.is_empty(): return
	var candidate := doc.duplicate(true)
	candidate.rooms = candidate.rooms.filter(func(r): return r.id not in selection)
	candidate.items = candidate.items.filter(func(r): return r.id not in selection and r.room not in selection)
	candidate.links = candidate.links.filter(func(r): return r.id not in selection and r.a not in selection)
	for link in candidate.links:
		if link.b in selection: link.b = ""
	for rec in candidate.items:
		if rec.get("mounted","") in selection: rec.mounted = ""
	preview(candidate,[],"Delete %d selected" % selection.size())

func generate(seed_value: int) -> void:
	if not ready_to_edit(): return
	var candidate := Library.annex(seed_value)
	if candidate.has("error"):
		notice(candidate.error)
		return
	_before_generate = surface.pose()
	preview(candidate,[],"Replace plan   ·   seed %d" % seed_value)
	surface.frame(true)

func play(resume := false, id := "") -> void:
	if _busy or not ready_to_edit(): return
	if not resume:
		for issue in issues:
			if issue.blocking:
				notice(issue.message)
				if not Plan.get_record(doc,issue.id).is_empty():
					select_record(issue.id,false,true)
					surface.frame()
				return
		if id == "" and selected().get("kind","") == "spawn": id = selected().id
	active_tool("Select")
	_busy = true
	surface.clear_motion()
	play_requested.emit(id,resume)
	# Validation can reject synchronously while leaving the Editor enabled.
	if is_visible_in_tree() and can_process(): _busy = false

func _confirm() -> void:
	var callback := _next
	_next = Callable()
	if callback.is_valid(): callback.call()

func guard(callback: Callable) -> void:
	if not dirty():
		callback.call()
		return
	_next = callback
	_prompt.dialog_text = "The department has unsaved changes.\nCancel to save a copy or discard the edits."
	_prompt.popup_centered()

func open_file(action: String) -> void:
	if action in ["Test design","Previous design"]:
		var snapshot_plan := Files.snapshot(action=="Previous design")
		if snapshot_plan.has("error"): notice(snapshot_plan.error)
		else: guard(_open.bind(snapshot_plan,"",true))
		return
	if action not in ["Open","Recent","Recover"] and not ready_to_edit(): return
	_file_action = action
	if action == "Recent":
		if Files.recent().is_empty(): notice("No recent department on this profile.")
		else: file_selected(Files.recent())
		return
	if action == "Recover":
		file_selected(Files.autosave())
		return
	if action == "Save" and not path.is_empty():
		file_selected(path)
		return
	var saving := action in ["Save","Save As","Export","Template"]
	_dialog.title = {"Template":"Save selection as template","Insert":"Insert a template","Export":"Export editable department"}.get(action,action)
	_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if saving else FileDialog.FILE_MODE_OPEN_FILE
	_dialog.current_dir = Files.root()
	_dialog.current_file = (String(doc.name).validate_filename()+("-room" if action=="Template" else "")+".rdplan") if saving else ""
	_dialog.popup_centered_ratio(.78)

func file_selected(filename: String) -> void:
	if _file_action in ["Recent","Recover","Open","Insert"]:
		var plan := Files.read_plan(filename)
		if plan.has("error"):
			notice(plan.error)
			return
		if _file_action == "Insert":
			var target: Vector3 = surface.focus
			var ref: Vector3 = Plan.frame(plan,plan.rooms[0].id).origin if plan.rooms.size() else Vector3.ZERO
			var candidate := doc.duplicate(true)
			var ids := []
			for key in ["rooms","items","links"]:
				for rec in plan[key]: ids.append(rec.id)
			var inserted := Library.copy_selection(candidate,ids,Vector3(target.x-ref.x,0,target.z-ref.z),plan)
			if inserted.is_empty():
				notice("Choose a room before inserting an assembly.")
				return
			preview(candidate,inserted,"Insert template")
			surface.frame()
			return
		guard(_open.bind(plan,filename,_file_action=="Recover" or filename.simplify_path()==Files.autosave().simplify_path()))
		return
	if filename.get_extension().to_lower() not in ["rdplan","json"]: filename += ".rdplan"
	var output := doc
	if _file_action == "Template":
		if selection.is_empty():
			notice("Choose a room or assembly to save as a template.")
			return
		output = Library.template(doc,selection)
		if output.has("error"):
			notice(output.error)
			return
	var result := Files.save(output,filename,_file_action=="Save" and filename==path)
	if not result.is_empty():
		notice(result)
		return
	if _file_action in ["Save","Save As"]:
		path = filename
		committed = doc.duplicate(true)
		Files.remember(path)
		panels.sync(false)
	notice("Saved   ·   " + filename,false)

func _open(plan: Dictionary, filename: String, recovery: bool) -> void:
	load_plan(plan,"" if recovery else filename)
	if recovery:
		committed = {}
		panels.sync(false)
		notice("Recovered a working copy. Use Save As to keep it.",false)
	else: Files.remember(filename)

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _busy or _dialog.visible or _prompt.visible or panels.in_dialog(): return
	if not event is InputEventKey or not event.pressed or event.echo: return
	var field := get_viewport().gui_get_focus_owner()
	if field is LineEdit or field is TextEdit:
		if event.keycode == KEY_ESCAPE:
			surface.grab_focus()
			get_viewport().set_input_as_handled()
		return
	var code: Key = event.keycode
	if code == KEY_NONE: code = event.physical_keycode
	if event.ctrl_pressed:
		match code:
			KEY_S: open_file("Save As" if event.shift_pressed else "Save")
			KEY_O: open_file("Open")
			KEY_Z: step(event.shift_pressed)
			KEY_Y: step(true)
			KEY_G: group_records()
			KEY_D: duplicate_records()
			KEY_A:
				selection = []
				for item in current().items:
					if Plan.get_record(current(),item.room).floor == active_floor: selection.append(item.id)
				panels.sync(false)
				surface.queue_redraw()
			_: return
	elif surface.flying and code != KEY_ESCAPE:
		return
	else:
		match code:
			KEY_F6: play()
			KEY_F8: play(true)
			KEY_F9: play(true,"@recover")
			KEY_F1: panels.help()
			KEY_ESCAPE: cancel()
			KEY_ENTER, KEY_KP_ENTER: accept()
			KEY_DELETE, KEY_BACKSPACE: delete_records()
			KEY_F: surface.frame(event.shift_pressed)
			KEY_D: choose("Draw")
			KEY_M: choose("Measure")
			KEY_Q: choose("Select")
			KEY_R: rotate_selection(-1 if event.shift_pressed else 1)
			KEY_TAB: surface.cycle()
			KEY_X,KEY_Y,KEY_Z:
				var value := OS.get_keycode_string(code)
				axis = "" if axis == value else value
				panels.tool_changed()
			KEY_1: surface.set_view("Plan")
			KEY_2: surface.set_view("Orbit")
			KEY_3: surface.set_view("Front")
			KEY_4: surface.set_view("Side")
			KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_PAGEUP,KEY_PAGEDOWN:
				var vector: Vector3 = {KEY_UP:Vector3.FORWARD,KEY_DOWN:Vector3.BACK,KEY_LEFT:Vector3.LEFT,
					KEY_RIGHT:Vector3.RIGHT,KEY_PAGEUP:Vector3.UP,KEY_PAGEDOWN:Vector3.DOWN}[code]
				nudge(vector*(.01 if event.shift_pressed else grid))
			_: return
	get_viewport().set_input_as_handled()
