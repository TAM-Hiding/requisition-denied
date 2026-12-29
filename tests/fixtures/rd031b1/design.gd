extends SceneTree
## Scripted inspector submissions and a file selection. Shell and Play use
## production code, with the same 60 Hz physics space as an interactive run.
const Plan = preload("res://scripts/builder/plan.gd")
const Files = preload("res://scripts/builder/files.gd")
const Kit = preload("res://scripts/builder/kit.gd")
const Library = preload("res://scripts/builder/library.gd")
const Shell = preload("res://scripts/builder/shell.gd")
const Session = preload("res://scripts/builder/session.gd")
const SOURCE := "res://data/builder/RD-Stage01-First-Descent-v01.rdplan"
const CANDIDATE := "res://data/builder/RD-Stage01-First-Awakening-v02.rdplan"
const PIN := "b35f45a506dbb4f19b6823880ca4dce429a2e9db5b9b3a799638be0c5583629a"
var count := 0
var failed := 0
var doc := {}
var session
var editor

func _initialize() -> void:
	_run.call_deferred()

func check(ok:bool, message:String) -> bool:
	count+=1
	if not ok:
		failed+=1
		push_error("B.1 design · "+message)
	return ok

func _run() -> void:
	var source := Files.read_plan(SOURCE)
	doc = Files.read_plan(CANDIDATE)
	if not check(FileAccess.get_sha256(SOURCE)==PIN and not source.has("error"),"Author's unedited v01"):
		quit(1)
		return
	if not check(not doc.has("error"),doc.get("error","Read v02")):
		quit(1)
		return
	check(source.version==1 and doc.version==2 and doc.links==source.links,"Keep all original doors and sills")
	for item in source.items:
		if item.room!="recovery":
			check(item==Plan.get_record(doc,item.id),"Preserve "+item.id)
	check(Library.issues(doc).is_empty(),"Clear fixture volumes and approach")
	_reject()
	await _geometry()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1280,720)
	session = Session.new()
	root.add_child(session)
	current_scene = session
	editor = session.editor
	editor.load_plan(source)
	check(editor.surface.model.has_node("Feature_recovery/EWall"),"Original rectangular shell")
	editor.load_plan(doc)
	check(editor.surface.model.has_node("Feature_recovery/Liner"),"Curve in the edit viewport")
	for i in 5: await process_frame
	await _drag()
	var edited := _edit()
	if not edited.is_empty():
		editor.load_plan(edited)
		await _play(edited)
	check(FileAccess.get_sha256(SOURCE)==PIN,"Source remained byte identical")
	session.queue_free()
	for i in 5: await process_frame
	print("RD-031B.1 design · ",count-failed,"/",count)
	quit(1 if failed else 0)

func _reject() -> void:
	var wider := doc.duplicate(true)
	var prior := Plan.portal(doc,Plan.get_record(doc,"iris"))
	check(Plan.resize(wider,"recovery","E",.25)=="" and wider.rooms[0].w==10.25 and wider.rooms[0].d==10.25,"Move a cylinder tangent")
	check(Plan.portal(wider,Plan.get_record(wider,"iris")).is_equal_approx(prior),"Keep the opposite surveyed tangent")
	for change in [["otis","vx",3.],["otis","room","overlook"],["riser","floating",true],
			["mount_ankle","slot","../bogus"],["drift_00","recipe","industrial_casting_5t"],
			["recovery","shape","script"],["recovery","window",0],["iris","offset",.4],
			["service","h",.91],["recovery","d",11.]]:
		var invalid := doc.duplicate(true)
		Plan.get_record(invalid,change[0])[change[1]]=change[2]
		check(not Files.validate(invalid).is_empty(),"Reject "+str(change))
	var invalid := doc.duplicate(true)
	invalid.version = 1
	check(not Files.validate(invalid).is_empty(),"No unsupported fields in old files")
	invalid = doc.duplicate(true)
	var loose := Plan.get_record(invalid,"cue")
	for key in ["floating","vx","vy","vz"]: loose.erase(key)
	check(Library.issues(invalid).any(func(r): return r.id=="cue" and r.blocking),"Unsupported stock needs floating mode")
	loose.floating = true
	loose.x=4.
	loose.z=4.
	check(Library.issues(invalid).any(func(r): return r.id=="cue" and r.blocking),"No invisible corner")

func _ray(start:Vector3,end:Vector3) -> String:
	var t := Plan.frame(doc,"recovery")
	var cast := PhysicsRayQueryParameters3D.create(t*start,t*end)
	var result := root.world_3d.direct_space_state.intersect_ray(cast)
	if result.is_empty(): return ""
	return str(result.collider.name)

func _geometry() -> void:
	var shell := Node3D.new()
	root.add_child(shell)
	var doors := Shell.build(shell,doc)
	for i in 4: await physics_frame
	check(_ray(Vector3(4,1,4),Vector3(4,-1,4))=="","No rectangular slab")
	check(_ray(Vector3(1,1,0),Vector3(1,-1,0))=="Slab","Continuous floor")
	check(_ray(Vector3(1,11,0),Vector3(1,13,0))=="Roof","Solid roof")
	check(_ray(Vector3(2,2,2),Vector3(4,2,4))=="Liner","Diagonal meets the arc")
	check(_ray(Vector3(0,11.43,0),Vector3(-.6,11.43,0))=="Riser","Purchase in shoulder reach")
	for side in [-1.,1.]:
		var reveal := _ray(Vector3(-4.9,1,side*1.32),Vector3(-4.9,1,side*1.76))
		check(reveal=="Liner","Arc returns meet jamb "+str(side))
		var skin := _ray(Vector3(-4.65,1,side*1.27),Vector3(-5.12,1,side*1.27))
		check(skin.begins_with("Pocket"),"Protected pocket "+str(side))
		check(_ray(Vector3(-4.96,.4,side*1.17),Vector3(-4.96,-.1,side*1.17))=="Slab","Floor through fillet")
		check(not _ray(Vector3(-4.45,1,side*.62),Vector3(-5.42,1,side*.62)).is_empty(),"Closed leaf")
	doors.iris.set_open(true)
	for i in 4: await physics_frame
	for side in [-1.,1.]:
		check(_ray(Vector3(-4.45,1,side*1.18),Vector3(-5.42,1,side*1.18))=="","Clear open throat")
		check(_ray(Vector3(-5.10,1,side*1.247),Vector3(-5.10,1,side*2.45))!="","Leaf is physically pocketed")
	shell.queue_free()
	await process_frame

func _key(code: Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode=code
		ev.physical_keycode=code
		ev.pressed=down
		root.push_input(ev,true)

func _pointer(pos:Vector2,press:bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position=pos
	motion.global_position=pos
	motion.button_mask=0 if press else MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	var button := InputEventMouseButton.new()
	button.position=pos
	button.global_position=pos
	button.button_index=MOUSE_BUTTON_LEFT
	button.pressed=press
	root.push_input(button,true)

func _drag() -> void:
	var canvas=editor.surface
	check(editor.panels.size.x<=1280 and canvas.size.x>=600,"Wake controls fit 1280-wide viewport")
	var cue := Plan.get_record(doc,"cue")
	var at:Vector2=canvas.global_position+canvas.camera.unproject_position(Kit.article_pose(doc,cue).origin)
	_key(KEY_Y)
	_pointer(at,true)
	await process_frame
	check(editor.selection==["cue"] and editor.axis=="Y","Plan click selects elevated tube")
	_pointer(at+Vector2(0,.30/canvas._units()),false)
	await process_frame
	if check(not editor.draft.is_empty(),"Y drag opens preview"):
		var moved := Plan.get_record(editor.draft,"cue")
		check(absf(moved.y-10.967)<.06 and moved.x==cue.x and moved.z==cue.z,"Height changes independently of plan projection")
		print("Y drag · ",cue.y," → ",moved.y," m above datum")
	_key(KEY_ESCAPE)
	_key(KEY_Y)
	check(editor.draft.is_empty() and editor.axis=="","Cancel and clear Y axis")

func _edit() -> Dictionary:
	editor.select_record("cue")
	var fields:Dictionary = editor.panels.fields
	check(fields.floating.button_pressed,"Inspector shows explicit floating placement")
	fields.y.text = "11067 mm"
	fields.y.text_submitted.emit(fields.y.text)
	editor.accept()
	check(is_equal_approx(Plan.get_record(editor.doc,"cue").y,11.067),"Vertical inspector edit in millimetres")
	editor.select_record("otis")
	check("riser" in editor.selection,"Spawn and riser move together")
	editor.nudge(Vector3(.08,0,0))
	var moved := Files.revision(editor.doc)
	editor.step(false)
	check(Plan.get_record(editor.doc,"otis").x==0.,"Undo wake assembly")
	editor.step(false)
	check(Files.revision(editor.doc)==Files.revision(doc),"Undo loose height")
	editor.step(true)
	editor.step(true)
	check(Files.revision(editor.doc)==moved,"Redo both edits")
	editor.select_record("recovery")
	editor.panels.fields.window.text="9.25"
	editor.panels.fields.window.text_submitted.emit("9.25")
	editor.accept()
	var target := Files.root().path_join("Awakening-"+Library.uid()+".rdplan")
	editor._file_action="Export"
	editor.file_selected(target)
	var result := Files.read_plan(target)
	if not check(not result.has("error"),"Export and read back "+result.get("error","")): return {}
	check(Files.revision(result)==Files.revision(editor.doc) and result.rooms[0].window==9.25,"Round trip window and design")
	print("Export v",result.version," · ",Files.revision(result)," · cue base ",Plan.get_record(result,"cue").y," · wake x ",Plan.get_record(result,"otis").x," · grip window ",result.rooms[0].window)
	return result

func _play(reopened:Dictionary) -> void:
	var expected := Files.revision(reopened)
	editor.play()
	for i in 90:
		await process_frame
		if not session.busy: break
	if not check(is_instance_valid(session.world) and session.world.world_ready,"Play exported design "+session.last_error): return
	var world:Node3D = session.world
	var start := Plan.pose(reopened,Plan.get_record(reopened,"otis"))
	check(world.get_node("Otis").global_position.distance_to(start.origin)<.02,"Authored airborne pose")
	var expected_cue := Kit.article_pose(reopened,Plan.get_record(reopened,"cue"))
	check(world.builder_items.cue.global_position.distance_to(expected_cue.origin)<.012,"Authored loose pose")
	check(world.wake_room.window==9.25,"Runtime carries the authored timing")
	var pipe := Plan.pose(reopened,Plan.get_record(reopened,"riser"))
	check(world.get_node("Shell/Feature_riser").global_transform.is_equal_approx(pipe),"Live grip moved with the assembly")
	check(world.location_at(Vector3(19.2,6.,4.))==null,"No room in cut-away corner")
	check(world.location_at(Vector3(10.26,6.,1.12)).room_id=="recovery","Flat throat is mapped")
	for i in 58: await physics_frame
	var actor:OtisController = world.get_node("Otis")
	actor.locomotion.try_turn(PI)
	var bar := Plan.pose(reopened,Plan.get_record(reopened,"brace"))
	actor.camera.look_at(bar.origin+Vector3.UP*.045)
	var target := actor.target_hit(false)
	check(target.get("collider")!=null and target.collider.get_meta("design_id","")=="brace","Sight the rear grip")
	check(actor.physical_grip.begin(target) and actor.locomotion.request_jump(),"Reach the hanging bar and push off")
	check(actor.velocity.x<-.5,"Contact supplied forward momentum")
	session.return_to_edit()
	for i in 60:
		await process_frame
		if not session.busy: break
	check(session.world==null and editor.visible and Files.revision(editor.doc)==expected,"Return preserves the design")
