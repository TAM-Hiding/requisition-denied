extends "res://tests/fixtures/rd031b1/service.gd"
## Start near the plate. Place two pairs of the authored tubes next to
## it to isolate the mouse and press checks from traversal and scavenging.
const V3:="res://data/builder/RD-Stage01-First-Awakening-v03.rdplan"
const Stock=preload("res://scripts/awakening/press_stock.gd")
var board

func show_board(_stage:String) -> void:
	board._board()
	check(board.paint.size()>20 or service.busy,"Drawing instructions ready")

func _mouse(at:Vector2,down:bool) -> void:
	var e:=InputEventMouseButton.new()
	e.position=board.position+at
	e.global_position=e.position
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	root.push_input(e,true)

func _drag(index:int,target:int) -> void:
	_mouse(board.card(index).get_center(),true)
	await frames(1)
	var motion_event:=InputEventMouseMotion.new()
	motion_event.position=board.position+board.drive(target).get_center()
	motion_event.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion_event,true)
	check(board.dragging,"Valid drag")
	_mouse(board.drive(target).get_center(),false)
	await frames(2)

func _click(at:Vector2) -> void:
	_mouse(at,true)
	_mouse(at,false)
	await frames(2)

func _place(id:String,x:float) -> void:
	var b:InteractableObject=facility.builder_items[id]
	b.global_transform=Transform3D(Basis(Vector3.UP,PI/2),service.cradle.to_global(Vector3(x,.069,1.10)))
	b.linear_velocity=Vector3.ZERO
	b.angular_velocity=Vector3.ZERO
	b.sleeping=false
	facility.fastening.sync_body_transform(b)

func _load_tubes(tube:String,box:String) -> void:
	_place(tube,.54)
	_place(box,-.54)
	await frames(48)
	print("Stock on pad ",board.pad)
	check(tube in board.pad and box in board.pad,"Round and square stock on pad")
	await _click(board.LOAD.get_center())
	for id in [tube,box]:
		var b=facility.builder_items[id]
		check(id in service.mill.bins and b.freeze and not b.visible and b.collision_layer==0,"Stock enters hopper once")
		check(service.mill.feed(service,[id])==0,"No repeat deposit")

func _writer() -> void:
	if not await _open(): return
	board=service._panel
	await _walk("move_forward",2,-2.42,230)
	await _tap(KEY_E)
	check(service.docked,"Dock on pad")
	if not service.docked: return
	show_board("dock")
	var base:float=otis.chassis.effective(AndroidChassis.Attribute.LIFT_KG)
	var kg:float=otis.body_mass_kg
	var speed:float=otis.movement_speed
	var initial:Dictionary=service.snapshot()
	await _drag(7,0)
	check(not service.busy and service.snapshot()==initial,"Wrong target preserves hardware")
	await _drag(7,4)
	check(service.busy,"Drop ankle onto matching slot")
	await frames(87)
	check(not motion.noisy and service.tray==["ICF-01-05"],"Rack exchange")
	await _click(board.card(4).get_center())
	show_board("missing")
	await _click(board.FIT.get_center())
	check(not service.busy and service.mill.work.is_empty(),"No free fabrication")
	await _load_tubes("drift_19","drift_09")
	show_board("loaded")
	await _drag(4,2)
	check(service.busy and service.snapshot().has("error"),"Forming starts, blocks save")
	await frames(28)
	await _tap(KEY_ESCAPE)
	check(not service.busy and service.mill.work.is_empty() and service.mill.bins.size()==2,"Cancel holds stock")
	await _tap(KEY_E)
	await _drag(4,2)
	await frames(90)
	check(service.busy and service.mill.bins.size()==2,"Ram moving, uncommitted")
	await frames(68)
	check(service.installed.left_leg=="FAB-001" and service.mill.bins.is_empty(),"First lift leg installed")
	check(is_equal_approx(otis.chassis.effective(AndroidChassis.Attribute.LIFT_KG),base+18.),"Real lift gain")
	check(is_equal_approx(otis.body_mass_kg,kg+4.) and is_equal_approx(otis.movement_speed,speed+.35-.3),"Loaded mass and walking trade")
	await _load_tubes("drift_23","drift_20")
	await _click(board.card(5).get_center())
	await _click(board.FIT.get_center())
	await frames(160)
	show_board("pair")
	check(service.installed.right_leg=="FAB-002" and service.mill.work.size()==2,"Second lift leg via click")
	check(is_equal_approx(otis.chassis.effective(AndroidChassis.Attribute.LIFT_KG),base+36.) and is_equal_approx(otis.body_mass_kg,kg+8.),"Pair stacks only once")
	var record:Dictionary=service.snapshot()
	print("Manufactured ",record.work," / ",record.installed," / tray ",record.tray)
	if record.work.size()==2:
		var bad:=record.duplicate(true)
		bad.work[1].inputs=bad.work[0].inputs
		check(service.restore(bad)!="" and service.snapshot()==record,"Reject duplicated stock")
		bad=record.duplicate(true)
		bad.work[0].kind="right_arm"
		check(service.restore(bad)!="" and service.snapshot()==record,"Reject substituted recipe")
	await _click(board.CLOSE.get_center())
	# Start with an actual physical precision grab while the plate is idle.
	var raw:RigidBody3D=facility.builder_items.drift_05
	raw.global_transform=Transform3D(Basis.IDENTITY,otis.camera.to_global(Vector3(0,-.35,-.65)))
	raw.linear_velocity=Vector3.ZERO
	raw.angular_velocity=Vector3.ZERO
	facility.fastening.sync_body_transform(raw)
	await frames(2)
	otis.camera.look_at(raw.global_position)
	check(otis.placement.begin_world(raw),"Precision-lift stock · "+otis.placement.last_grab_feedback)
	await frames(2)
	await _tap(KEY_E)
	check(service.docked and otis.placement.is_grabbing() and "drift_05" in board.pad,"Dock while holding stock")
	await _click(board.LOAD.get_center())
	check(not otis.placement.is_grabbing() and "drift_05" in service.mill.bins,"Hand off material")
	record=service.snapshot()
	await _click(board.CLOSE.get_center())
	check(not service.docked and otis.controls_enabled,"Mouse release")
	await frames(35)
	print("Save ",facility.save_world())
	var cold:=Files.test(doc)
	check(not cold.has("error") and Files.revision(cold.state.wake.service)==Files.revision(record),"Saved fabrication state")

func _read_back() -> void:
	var cold:=Files.test(doc)
	if cold.has("error"):
		check(false,cold.error)
		return
	facility=Runtime.create(doc,"",cold.state)
	root.add_child(facility)
	current_scene=facility
	var issue:String=await facility.world_restored
	check(issue=="","Cold restore · "+issue)
	if issue!="": return
	otis=facility.get_node("Otis")
	service=facility.wake.service
	await frames(64)
	check(service.installed.left_leg=="FAB-001" and service.installed.right_leg=="FAB-002","Fitted serials")
	check(service.tray==["ICF-01-05","ICF-01-03","ICF-01-04"] and service.mill.bins==["drift_05"],"Tray and feed")
	var cap:=AndroidChassis.Attribute
	check(is_equal_approx(otis.chassis.effective(cap.LIFT_KG),otis.chassis.base(cap.LIFT_KG)+36.),"Derived capability")
	for id in ["drift_19","drift_09","drift_23","drift_20"]:
		var b=facility.builder_items[id]
		check(not b.visible and b.freeze and b.collision_layer==0 and not service.mill.can_load(service,b),"Consumed "+id)
	print("Cold service ",service.installed," / ",service.tray," lift kg ",otis.chassis.effective(cap.LIFT_KG))

func run() -> void:
	doc=Files.read_plan(V3)
	if OS.get_cmdline_user_args().has("--restore"): await _read_back()
	else: await _writer()
	if is_instance_valid(facility): await _close()
	print("Service library · ",checks," checks · ",failures," failures")
	quit(1 if failures else 0)
