extends Node
## A Wayfarer is the owner of its fitted cartridges. The rack and the tray
## retain their own serials. A found kit is a loose steel carrier containing
## one cartridge. The empty carrier stays in the ordinary equipment graph.
signal completed
const Model = preload("res://scripts/awakening/cradle_model.gd")
const SLOTS := ["left_arm","right_arm","left_leg","right_leg","ankle"]
const TITLES := {"left_arm":"L  /  Forearm", "right_arm":"R  /  Forearm", "left_leg":"L  /  Shin",
	"right_leg":"R  /  Shin", "ankle":"L  /  Ankle", "grip":"L  /  Power grip"}
const CYCLE := 1.35
const MILL_TIME := 1.15
const Stock = preload("res://scripts/awakening/press_stock.gd")
var mill := Stock.new()
var pick := ""
var before_mouse := Input.MOUSE_MODE_CAPTURED
var world
var actor: OtisController
var motion
var cradle: StaticBody3D
var docked := false
var busy := false
var installed := {}
var tray := []
var stock := []
var condition := {}
var _kind := {}
var _carrier := {}
var _display := {}
var _returns := Node3D.new()
var _shuttle: Node3D
var _ram: Node3D
var _drive: Node3D
var _old: Node3D
var _stage := {}
var _elapsed := 0.
var _selected := 0
var _choice := 0
var _panel := preload("res://scripts/awakening/press_board.gd").new()
var _hint := Label.new()
var _message := ""
var _interact := "E"
var _consume := false

func setup(owner_world: Node3D, player: OtisController, body_motion: Node) -> void:
	world = owner_world
	actor = player
	mill.setup(world.builder_doc)
	motion = body_motion
	for i in SLOTS.size():
		var serial := "ICF-01-%02d" % (i+1)
		installed[SLOTS[i]] = serial
		_kind[serial] = SLOTS[i]
	for item: Dictionary in world.builder_doc.items:
		if item.kind=="cradle":
			cradle = Model.cradle(world,item)
			continue
		var mounted: bool = item.kind=="mount"
		if not mounted and not item.has("spare"): continue
		var kind: String = item.slot if mounted else item.spare
		var serial := ("M-" if mounted else "K-")+String(item.id)
		_kind[serial] = kind
		stock.append(serial)
		condition[serial] = "online"
		if mounted:
			var rack := Model.rack(world,item,TITLES[kind])
			var unit := Model.cartridge(kind,"online")
			rack.add_child(unit)
			unit.position = Vector3(0,.46,.127)
			unit.set_meta("drive_serial",serial)
			_display[serial] = unit
		else:
			var part: Node3D = world.builder_items[item.id]
			_carrier[serial] = part
			var kit := Node3D.new()
			part.add_child(kit)
			kit.set_meta("drive_serial",serial)
			Model.box(kit,Vector3(.132,.087,.046),Vector3.ZERO,"yellow")
			Model.box(kit,Vector3(.054,.088,.132),Vector3.ZERO,"service_green")
			var tag := Model.stamp(kit,TITLES[kind],Vector3(0,.045,0),.014)
			tag.rotation.x = -PI/2
			_display[serial] = kit
	stock.sort()
	if cradle:
		cradle.add_child(_returns)
		_shuttle = Model.carriage(cradle)
		_ram = Model.ram(cradle)
		_park()
	else:
		_returns.free()
		_panel.free()
		_hint.free()
		set_physics_process(false)
		set_process_input(false)
	_read_motion()
	_fit()
	if cradle: _build_panel()

static func _slot(kind: String) -> String:
	return Stock.slot(kind)

func _joint(slot: String) -> Node3D:
	var limb: Dictionary = actor.equipment.rig().limbs[1 if slot.begins_with("right") else 0]
	return limb.foot if slot=="ankle" else limb.forearm if slot.ends_with("arm") else limb.shin

func _read_motion() -> void:
	for slot in SLOTS:
		condition[installed[slot]] = "offline" if slot in motion.failed else "rough" if slot=="ankle" and motion.noisy else "online"

func _apply() -> void:
	var failed := []
	for slot in SLOTS:
		if condition[installed[slot]]=="offline": failed.append(slot)
	motion.set_condition(failed,condition[installed.ankle]=="rough",_kind[installed.left_arm]=="grip")
	var active:=0
	var mass:=0
	for slot in ["left_leg","right_leg"]:
		var lift:bool=_kind[installed[slot]].begins_with("lift_")
		Model.lift_kit(_joint(slot),lift)
		if lift:
			mass+=4
			if slot not in failed: active+=1
	var spec:=AndroidChassis.Attribute
	actor.chassis.set_contribution(&"icf01.reduction",{
		spec.LIFT_KG:18.*active if motion.arms_out==0 else 0.,
		spec.WALK_MPS:-.30*active if motion.legs_out==0 else 0.,
		spec.MASS_KG:float(mass)})
	_fit()

func _fit() -> void:
	for slot in SLOTS:
		var serial: String = installed[slot]
		Model.fit(_joint(slot),slot,serial,condition[serial],not serial.begins_with("ICF-01-"))
	for serial in _display:
		var unit: Node3D = _display[serial]
		unit.visible = serial in stock
		if unit.visible:
			unit.set_meta("drive_serial",serial)
			unit.set_meta("drive_condition",condition[serial])
		else:
			unit.remove_meta("drive_serial")
			unit.remove_meta("drive_condition")
	if not cradle: return
	for node in _returns.get_children(): node.free()
	for index in tray.size():
		var serial: String = tray[index]
		var unit := Model.cartridge(_kind[serial],condition[serial])
		unit.name = "Return_%02d" % index
		unit.set_meta("drive_serial",serial)
		unit.set_meta("drive_condition",condition[serial])
		_returns.add_child(unit)
		unit.position = _tray_at(index)
		unit.scale = Vector3.ONE*.72
		Model.stamp(unit,"%02d"%(index+1),Vector3(0,-.15,.079),.046)

func _tray_at(index: int) -> Vector3:
	return Vector3(-.54+.118*(index%10),.352,.278-.104*(index/10))

func snapshot() -> Dictionary:
	if busy: return {"error":"Wait for the press to retract before saving."}
	if _changed():
		_read_motion()
		_fit()
	return {"version":2,"bins":mill.bins.duplicate(),"work":mill.work.duplicate(true),"installed":installed.duplicate(),"tray":tray.duplicate(),
		"stock":stock.duplicate(),"condition":condition.duplicate()}

static func validate_manifest(doc: Dictionary, data: Dictionary) -> String:
	# Reconstruct every allowed serial and compatibility class from the
	# verified plan. No paths or serialized capability values are accepted.
	var kinds := {}
	for i in SLOTS.size(): kinds["ICF-01-%02d" % (i+1)] = SLOTS[i]
	for item: Dictionary in doc.items:
		if item.kind=="mount": kinds["M-"+item.id] = item.slot
		elif item.has("spare"): kinds["K-"+item.id] = item.spare
	if not WorldEntitySchema.integer(data.get("version"),1,2) or not data.get("installed") is Dictionary or not data.get("tray") is Array or not data.get("stock") is Array or not data.get("condition") is Dictionary:
		return "Invalid Wayfarer service record."
	var problem:=Stock.validate(doc,data,kinds)
	if not problem.is_empty(): return problem
	if data.tray.size()>20 or data.installed.size()!=SLOTS.size() or data.condition.size()!=kinds.size():
		return "Incomplete cartridge record."
	var seen := {}
	var count := 0
	for slot in SLOTS:
		var serial = data.installed.get(slot)
		if not serial is String or _slot(kinds.get(serial,""))!=slot: return "Incorrect drive at "+slot
		if data.condition.get(serial)=="offline": count += 1
	if count>2: return "Invalid opening injury count."
	for serial in data.installed.values()+data.tray+data.stock:
		if not serial is String or seen.has(serial) or not kinds.has(serial):
			return "Repeated or foreign Wayfarer serial."
		seen[serial] = true
		var status = data.condition.get(serial)
		if status not in ["online","offline","rough"]: return "Invalid drive condition."
		if serial in data.stock and (serial.begins_with("ICF-01-") or serial.begins_with("FAB-") or status!="online"):
			return "Invalid stock ownership."
		if (status=="rough")!=(serial=="ICF-01-05") or (status=="offline" and kinds[serial]=="ankle"):
			return "Invalid ankle condition."
	if seen.size()!=kinds.size(): return "Missing Wayfarer cartridge."
	return ""

func restore(data: Dictionary) -> String:
	if busy or docked: return "Release the cradle before loading."
	var issue := validate_manifest(world.builder_doc,data)
	if not issue.is_empty(): return issue
	mill.restore(self,data)
	for i in mill.work.size(): _kind[Stock.serial(i)]=mill.work[i].kind
	installed = data.installed.duplicate()
	tray = data.tray.duplicate()
	stock = data.stock.duplicate()
	condition = data.condition.duplicate()
	_apply()
	return ""

func on_pad() -> bool:
	if not cradle or motion.zero_g or not actor.is_on_floor(): return false
	var p := cradle.to_local(actor.global_position)
	return absf(p.y)<.21 and absf(p.x)<.87 and p.z>=.30 and p.z<=1.91

func _available() -> bool:
	if actor.placement.is_grabbing():
		var kit = _carrier.find_key(actor.placement._grab)
		if kit==null:
			if not mill.can_load(self,actor.placement._grab): return false
		elif kit not in stock or not _reachable(kit): return false
	if not on_pad() or not actor.controls_enabled or actor.vehicle_seated or actor.physical_grip.active or actor.locomotion.climbing or actor.equipment.placing: return false
	var ui = world.get_node("InteractionUI")
	return ui.application_focused and not (ui.menu_open or ui.inventory.active or ui.container_search.visible or ui.active_station() or ui.probe_remote.active() or world.optics.active())

func _reachable(serial: String) -> bool:
	if not _carrier.has(serial):
		return _display[serial].global_position.distance_to(cradle.global_position)<3.0
	var item: InteractableObject = _carrier[serial]
	if not is_instance_valid(item) or item.fastened or item.has_meta(CraneRigging.ATTACHED_META): return false
	if actor.equipment.held_item()==item: return true
	if actor.placement.is_grabbing() and actor.placement._grab==item:
		return item.support_carrier==actor and item.global_position.distance_to(cradle.global_position)<2.25
	if item.state!=InteractableObject.State.WORLD: return false
	var p := cradle.to_local(item.global_position)
	return absf(p.x)<.88 and p.z>.38 and p.z<=1.93 and p.y>=-.01 and p.y<1.21

func offers(slot: String) -> Array:
	var standard := []
	var heavy := []
	for serial in stock:
		if _slot(_kind[serial])!=slot or not _reachable(serial): continue
		if _kind[serial]=="grip": heavy.append(serial)
		else: standard.append(serial)
	return standard+heavy

func dock() -> bool:
	if docked or not _available(): return false
	if actor.placement.is_grabbing(): actor.placement.set_input_suspended(true)
	world.get_node("InteractionUI").cancel_hold()
	actor.locomotion.cancel_input()
	actor.controls_enabled = false
	docked = true
	_read_motion()
	_selected = SLOTS.find(motion.failed[0]) if not motion.failed.is_empty() else SLOTS.find("ankle")
	_choice = 0
	_message = "Drag a part onto a drive or select a part to compare."
	before_mouse=Input.mouse_mode
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if actor.placement.is_grabbing():
		var kit = _carrier.find_key(actor.placement._grab)
		if kit!=null:
			var slot := _slot(_kind[kit])
			_selected = SLOTS.find(slot)
			_choice = offers(slot).find(kit)
			_message = "Hand feed   /   "+kit
		else:
			_message="Load the held stock into the feed bin."
	_select_offer()
	_panel.cancel_drag()
	_panel.show()
	_hint.hide()
	_refresh()
	FacilitySound.play(cradle,&"dock_in",.72)
	return true

func release() -> void:
	if busy: _reset_cycle()
	docked = false
	_panel.cancel_drag()
	Input.mouse_mode=before_mouse
	if actor.placement.is_grabbing(): actor.placement.set_input_suspended(false)
	actor.controls_enabled = true
	_panel.hide()
	FacilitySound.play(cradle,&"dock_out",.67)

func _park() -> void:
	_shuttle.position = Vector3(0,.533,.226)
	_ram.hide()

func _clear(slot: String, serial: String, recipe: String="") -> String:
	if not docked or not on_pad(): return "Step onto the striped pad."
	if not recipe.is_empty():
		if not Stock.RECIPES.has(recipe) or _slot(recipe)!=slot: return "Wrong drive interface."
		if mill.ingredients(recipe).size()!=Stock.RECIPES[recipe].size(): return "Load the missing stock first."
	elif slot not in SLOTS or serial not in stock or _slot(_kind[serial])!=slot:
		return "Drive unavailable or wrong interface."
	elif not _reachable(serial): return "Bring the kit onto the striped pad."
	if tray.size()>=20: return "Return drawer full."
	# A clearance check at both ends of the stroke keeps a new obstruction
	# from turning a pending command into a destructive partial exchange.
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.32,.21,.26)
	query.shape = shape
	query.transform = cradle.global_transform.translated_local(Vector3(0,.54,.45))
	query.collision_mask = 1|2|4
	query.exclude = [cradle.get_rid(),actor.get_rid()]
	var space := cradle.get_world_3d().direct_space_state
	if not space.intersect_shape(query,1).is_empty():
		return "Clear the press aperture."
	# The external ram also needs free travel to the live joint, including
	# when prone. Never include the operator in the environmental sweep.
	var probe := SphereShape3D.new()
	probe.radius = .044
	if _carrier.has(serial): query.exclude = [cradle.get_rid(),actor.get_rid(),_carrier[serial].get_rid()]
	query.shape = probe
	query.motion = _joint(slot).global_position-query.transform.origin
	if space.cast_motion(query)[0]<.999: return "Object in ram path. Shift on the pad."
	return ""

func request(slot: String, serial: String, recipe: String="") -> String:
	if busy: return "Press in motion."
	if not recipe.is_empty(): serial=Stock.serial(mill.work.size())
	var issue := _clear(slot,serial,recipe)
	if not issue.is_empty(): return issue
	_read_motion()
	busy = true
	_panel.fraction=0.
	_elapsed = 0.
	_stage = {"slot":slot,"in":serial,"recipe":recipe}
	if recipe.is_empty():
		_drive = _display[serial]
	else:
		_drive = Model.cartridge(recipe,"online")
		cradle.add_child(_drive)
		_drive.position=Vector3(.43,.53,.26)
	_stage.start = _drive.global_transform
	_stage.parent = _drive.get_parent()
	_stage.local = _drive.transform
	if _drive.get_parent()!=cradle: _drive.reparent(cradle)
	_old = Model.cartridge(_kind[installed[slot]],condition[installed[slot]])
	cradle.add_child(_old)
	_old.global_position = _joint(slot).global_position
	FacilitySound.play(cradle,&"motor_start",.54)
	_message = ("Retracting   /   "+installed[slot]) if recipe.is_empty() else "Forming   /   "+Stock.NAMES[recipe]
	_refresh()
	return ""

func _reset_cycle() -> void:
	if not busy: return
	if _stage.recipe=="":
		_drive.reparent(_stage.parent)
		_drive.transform = _stage.local
	else:
		_drive.free()
	_old.free()
	_park()
	_stage.clear()
	busy = false
	_elapsed = 0.


func _advance(delta: float) -> void:
	_elapsed += delta
	var recipe:String = _stage.recipe
	var start_at:=0. if recipe.is_empty() else MILL_TIME
	_panel.fraction=clampf(_elapsed/(CYCLE+start_at),0.,1.)
	_panel.queue_redraw()
	if _elapsed<start_at:
		_shuttle.position.x=.39*sin(PI*_elapsed/start_at)
		_drive.position.z=lerpf(.13,.26,_elapsed/start_at)
		return
	_shuttle.position.x=0.
	var phase := minf(1.,(_elapsed-start_at)/CYCLE)
	var serial: String = _stage["in"]
	var slot: String = _stage.slot
	var start: Transform3D = _stage.start
	var tip := cradle.to_global(Vector3(0,.51,.51))
	var joint := _joint(slot).global_position
	_shuttle.position.z = .226+.245*sin(PI*phase)
	_old.global_position = joint.lerp(tip,smoothstep(0.,.25,phase)).lerp(cradle.to_global(_tray_at(tray.size())),smoothstep(.25,.55,phase))
	_drive.global_position = start.origin.lerp(tip,smoothstep(.29,.74,phase)).lerp(joint,smoothstep(.74,1.,phase))
	var target := _old.global_position if phase<.55 else _drive.global_position
	if phase>.45 and phase<.60:
		target = _old.global_position.lerp(_drive.global_position,smoothstep(.45,.60,phase))
	Model.reach(_ram,_shuttle.global_position,target,cradle.global_basis.y)
	_message=("Seating   /   "+serial) if phase>=.55 else ("Retracting   /   "+installed[slot])
	if phase<1.: return
	var issue := _clear(slot,serial,recipe)
	var removed: String = installed[slot]
	_reset_cycle()
	if issue.is_empty():
		# Commit after all fallible checks, in one physics callback. No stock
		# or condition is mutated during the animation or on interruption.
		_read_motion()
		if actor.placement.is_grabbing():
			# Release the carrier through the ordinary clearance path. Its
			# serial, mass and pose remain in the physical stock graph.
			actor.placement.cancel()
			actor.placement.set_input_suspended(false)
		tray.append(removed)
		if recipe.is_empty():
			stock.erase(serial)
		else:
			serial=mill.fabricate(recipe)
			_kind[serial]=recipe
			condition[serial]="online"
		installed[slot] = serial
		_apply()
		_message = "Tray %02d   /   %s   ·   %s" % [tray.size(),removed,condition[removed]]
		_choice = 0
		if motion.failed.size()>0: _selected = SLOTS.find(motion.failed[0])
		_select_offer()
		FacilitySound.play(cradle,&"latch",.92)
		completed.emit()
	else:
		_message = issue
		FacilitySound.play(cradle,&"denied",.58)
	_refresh()

func _build_panel() -> void:
	for event in InputMap.action_get_events("interact"):
		if event is InputEventKey:
			_interact = OS.get_keycode_string(event.physical_keycode if event.physical_keycode else event.keycode)
			break
	var canvas := CanvasLayer.new()
	canvas.layer = 59
	add_child(canvas)
	canvas.add_child(_hint)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_hint.offset_left = -310
	_hint.offset_right = 310
	_hint.offset_top = 58
	_hint.offset_bottom = 88
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size",18)
	_hint.add_theme_constant_override("outline_size",6)
	_hint.add_theme_color_override("font_outline_color",Color("#091b1b"))
	_hint.add_theme_color_override("font_color",Color("#f6d281"))
	_hint.text = "%s     /     Dock at Wayfarer service cradle" % _interact
	_hint.hide()
	canvas.add_child(_panel)
	_panel.service=self
	_panel.hide()

func _select_offer() -> void:
	var slot:String=SLOTS[_selected]
	var available:=offers(slot)
	_choice=posmod(_choice,available.size()) if available else 0
	pick=_kind[available[_choice]] if available else slot

func _refresh() -> void:
	if docked: _panel.update_board()

func choose(part:String) -> void:
	if not Stock.RECIPES.has(part): return
	_selected=SLOTS.find(_slot(part))
	_choice=0
	pick=part
	_message="Drag onto the highlighted drive or use the fit button."
	_refresh()

func select_slot(index:int) -> void:
	_selected=index
	_choice=0
	_select_offer()
	_message="Fitted   /   "+Stock.NAMES[_kind[installed[SLOTS[index]]]]
	_refresh()

func ready_part(kind:String) -> String:
	var spares:=offers(_slot(kind))
	if _choice>=0 and _choice<spares.size() and _kind[spares[_choice]]==kind:
		return spares[_choice]
	for serial in spares:
		if _kind[serial]==kind: return serial
	return ""

func install_choice(slot:String) -> void:
	if busy: return
	if _slot(pick)!=slot:
		_message="Wrong side or interface. Use the highlighted drive."
	else:
		var serial:=ready_part(pick)
		var issue:=request(slot,serial,pick if serial.is_empty() else "")
		if issue!="": _message=issue
	_refresh()

func load_material(ids:Array) -> void:
	var n:=mill.feed(self,ids)
	_message="Loaded %d piece%s into the bin." % [n,"" if n==1 else "s"] if n else "Place loose stock on the striped pad first."
	if n:
		FacilitySound.play(cradle,&"latch",.74)
		completed.emit()
	_refresh()

func _input(event: InputEvent) -> void:
	if not world or not world.world_ready: return
	if event.is_action_released("interact") and _consume:
		_consume = false
		get_viewport().set_input_as_handled()
		return
	if not docked:
		if event.is_action_pressed("interact") and dock():
			_consume = true
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.physical_keycode in [KEY_F6,KEY_F7]: return
	get_viewport().set_input_as_handled()
	if event is InputEventMouse:
		if not busy: _panel.pointer(event)
		return
	if not event.is_pressed() or event.is_echo(): return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		_consume = event.is_action_pressed("interact")
		release()
		return
	if busy: return
	_panel.cancel_drag()
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		select_slot(posmod(_selected+(-1 if event.is_action_pressed("ui_up") else 1),SLOTS.size()))
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_choice += -1 if event.is_action_pressed("ui_left") else 1
		_select_offer()
	elif event.is_action_pressed("ui_accept"):
		install_choice(SLOTS[_selected])
	else: return
	_refresh()

func _physics_process(delta: float) -> void:
	if not world or not world.world_ready: return
	if _changed():
		_read_motion()
		_fit()
	if docked:
		if not on_pad(): release()
		elif busy: _advance(delta)
		elif Engine.get_physics_frames()%15==0: _refresh()
	else:
		_hint.visible = _available()

func _changed() -> bool:
	if (condition[installed.ankle]=="rough")!=motion.noisy: return true
	for slot in SLOTS:
		if slot!="ankle" and (condition[installed[slot]]=="offline")!=(slot in motion.failed): return true
	return false
