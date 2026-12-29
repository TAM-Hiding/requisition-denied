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
var _panel := ColorRect.new()
var _hint := Label.new()
var _rows := []
var _compare: Label
var _status: Label
var _fill: ColorRect
var _controls: Label
var _message := ""
var _interact := "E"
var _consume := false

func setup(owner_world: Node3D, player: OtisController, body_motion: Node) -> void:
	world = owner_world
	actor = player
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
	return "left_arm" if kind=="grip" else kind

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
	return {"version":1,"installed":installed.duplicate(),"tray":tray.duplicate(),
		"stock":stock.duplicate(),"condition":condition.duplicate()}

static func validate_manifest(doc: Dictionary, data: Dictionary) -> String:
	# Reconstruct every allowed serial and compatibility class from the
	# verified plan. No paths or serialized capability values are accepted.
	var kinds := {}
	for i in SLOTS.size(): kinds["ICF-01-%02d" % (i+1)] = SLOTS[i]
	for item: Dictionary in doc.items:
		if item.kind=="mount": kinds["M-"+item.id] = item.slot
		elif item.has("spare"): kinds["K-"+item.id] = item.spare
	if not WorldEntitySchema.integer(data.get("version"),1,1) or not data.get("installed") is Dictionary or not data.get("tray") is Array or not data.get("stock") is Array or not data.get("condition") is Dictionary:
		return "Invalid Wayfarer service record."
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
		if serial in data.stock and (serial.begins_with("ICF-01-") or status!="online"):
			return "Invalid stock ownership."
		if (status=="rough")!=(serial=="ICF-01-05") or (status=="offline" and kinds[serial]=="ankle"):
			return "Invalid ankle condition."
	if seen.size()!=kinds.size(): return "Missing Wayfarer cartridge."
	return ""

func restore(data: Dictionary) -> String:
	if busy or docked: return "Release the cradle before loading."
	var issue := validate_manifest(world.builder_doc,data)
	if not issue.is_empty(): return issue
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
		if kit==null or kit not in stock or not _reachable(kit): return false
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
	_message = "Pressure plate engaged. Select a drive."
	if actor.placement.is_grabbing():
		var kit = _carrier.find_key(actor.placement._grab)
		var slot := _slot(_kind[kit])
		_selected = SLOTS.find(slot)
		_choice = offers(slot).find(kit)
		_message = "Hand feed   /   "+kit
	_panel.show()
	_hint.hide()
	_refresh()
	FacilitySound.play(cradle,&"dock_in",.72)
	return true

func release() -> void:
	if busy: _reset_cycle()
	docked = false
	if actor.placement.is_grabbing(): actor.placement.set_input_suspended(false)
	actor.controls_enabled = true
	_panel.hide()
	FacilitySound.play(cradle,&"dock_out",.67)

func _park() -> void:
	_shuttle.position = Vector3(0,.533,.226)
	_ram.hide()

func _clear(slot: String, serial: String) -> String:
	if not docked or not on_pad(): return "Step onto the striped pad."
	if slot not in SLOTS or serial not in stock or _slot(_kind[serial])!=slot:
		return "Drive unavailable or wrong interface."
	if not _reachable(serial): return "Bring the kit onto the striped pad."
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

func request(slot: String, serial: String) -> String:
	if busy: return "Press in motion."
	var issue := _clear(slot,serial)
	if not issue.is_empty(): return issue
	_read_motion()
	busy = true
	_elapsed = 0.
	_stage = {"slot":slot,"in":serial}
	_drive = _display[serial]
	_stage.start = _drive.global_transform
	_stage.parent = _drive.get_parent()
	_stage.local = _drive.transform
	_drive.reparent(cradle)
	_old = Model.cartridge(_kind[installed[slot]],condition[installed[slot]])
	cradle.add_child(_old)
	_old.global_position = _joint(slot).global_position
	FacilitySound.play(cradle,&"motor_start",.54)
	_message = "Retracting drive     /     "+installed[slot]
	_refresh()
	return ""

func _reset_cycle() -> void:
	if not busy: return
	_drive.reparent(_stage.parent)
	_drive.transform = _stage.local
	_old.free()
	_park()
	_stage.clear()
	busy = false
	_elapsed = 0.
	_fill.size.x = 0.

func _advance(delta: float) -> void:
	_elapsed += delta
	var phase := minf(1.,_elapsed/CYCLE)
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
	_fill.size.x = 416.*phase
	if phase>=.55: _status.text = "Seating drive     /     "+serial
	if phase<1.: return
	var issue := _clear(slot,serial)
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
		stock.erase(serial)
		installed[slot] = serial
		_apply()
		_message = "Tray %02d   /   %s   ·   %s" % [tray.size(),removed,condition[removed]]
		_choice = 0
		if motion.failed.size()>0: _selected = SLOTS.find(motion.failed[0])
		FacilitySound.play(cradle,&"latch",.92)
		completed.emit()
	else:
		_message = issue
		FacilitySound.play(cradle,&"denied",.58)
	_refresh()

func _label(parent: Node, origin: Vector2, width: int, text: String, size: int, color: String) -> Label:
	var label := Label.new()
	label.position = origin
	label.size.x = width
	label.clip_text = true
	label.text = text
	label.add_theme_font_size_override("font_size",size)
	label.add_theme_color_override("font_color",Color(color))
	parent.add_child(label)
	return label

func _bar(parent: Node, position: Vector2, size: Vector2, tint: String) -> ColorRect:
	var bar := ColorRect.new()
	bar.position = position
	bar.size = size
	bar.color = Color(tint)
	parent.add_child(bar)
	return bar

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
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	_panel.offset_left = 32
	_panel.offset_right = 496
	_panel.offset_top = -252
	_panel.offset_bottom = 252
	_panel.color = Color("#0d1c1cf9")
	_bar(_panel,Vector2.ZERO,Vector2(464,4),"#a3d7ca")
	_label(_panel,Vector2(24,19),416,"ICF–01     /     WAYFARER                              SERVICE",16,"#a3d7ca")
	_label(_panel,Vector2(24,56),416,"Drive exchange",27,"#f0ebd8")
	_bar(_panel,Vector2(24,106),Vector2(416,1),"#385656")
	for i in SLOTS.size():
		var band := _bar(_panel,Vector2(16,116+32*i),Vector2(432,31),"#0d1c1c")
		var title := _label(band,Vector2(8,4),114,TITLES[SLOTS[i]],15,"#f0ebd8")
		var identity := _label(band,Vector2(127,4),202,"",15,"#b8ceca")
		var state := _label(band,Vector2(334,4),88,"",15,"#b8ceca")
		state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_rows.append([band,title,identity,state])
	_bar(_panel,Vector2(24,286),Vector2(416,1),"#385656")
	_compare = _label(_panel,Vector2(24,298),416,"",16,"#f0ebd8")
	_status = _label(_panel,Vector2(24,369),416,"",15,"#f6ce7a")
	_bar(_panel,Vector2(24,405),Vector2(416,3),"#385656")
	_fill = _bar(_panel,Vector2(24,405),Vector2(0,3),"#f6ce7a")
	_controls = _label(_panel,Vector2(24,426),416,"",16,"#a3d7ca")
	_panel.hide()

func _spec(kind: String) -> String:
	if kind=="grip": return "Power grip   ·   +250 N   /   +2 kg"
	if kind=="ankle": return "Quiet drive   ·   restores 0.35 m/s"
	if kind.ends_with("arm"): return "Standard grip   ·   base force and mass"
	return "Standard leg   ·   gait and sprint drive"

func _refresh() -> void:
	for i in SLOTS.size():
		var row: Array = _rows[i]
		var serial: String = installed[SLOTS[i]]
		var state: String = condition[serial]
		row[0].color = Color("#28524d") if i==_selected else Color("#0d1c1c")
		row[2].text = serial
		row[3].text = state.to_upper()
		row[3].add_theme_color_override("font_color",Color("#ff967c") if state=="offline" else Color("#f6ce7a") if state=="rough" else Color("#a3d7ca"))
	var slot: String = SLOTS[_selected]
	var available := offers(slot)
	if available.is_empty():
		_compare.text = "No compatible stock here.\nBring a matching yellow kit onto the pad."
	else:
		_choice = posmod(_choice,available.size())
		var next: String = available[_choice]
		var source := "Hand feed" if _carrier.has(next) else "Rack"
		var spec := _spec(_kind[next])
		if slot=="ankle" and not motion.noisy: spec = "Quiet drive   ·   identical rating"
		_compare.text = "%s   %d/%d    ·    %s\n%s" % [source,_choice+1,available.size(),next,spec]
	_status.text = _message
	_controls.text = "Esc    Abort and release" if busy else "↑  ↓    Drive          ←  →    Spare\nEnter    Exchange           %s / Esc    Release" % _interact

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
	if not event.is_pressed() or event.is_echo(): return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		_consume = event.is_action_pressed("interact")
		release()
		return
	if busy: return
	if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		_selected = posmod(_selected+(-1 if event.is_action_pressed("ui_up") else 1),SLOTS.size())
		_choice = 0
		var current: String = installed[SLOTS[_selected]]
		if condition[current]=="offline": _message = "Fitted   /   Drive offline. No joint authority."
		elif condition[current]=="rough": _message = "Fitted   /   Ankle chatter   ·   −0.35 m/s"
		elif SLOTS[_selected]=="ankle": _message = "Fitted   /   Quiet drive"
		else: _message = "Fitted   /   "+_spec(_kind[current])
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_choice += -1 if event.is_action_pressed("ui_left") else 1
	elif event.is_action_pressed("ui_accept"):
		var slot: String = SLOTS[_selected]
		var available := offers(slot)
		var issue := "Bring compatible stock."
		if not available.is_empty(): issue = request(slot,available[posmod(_choice,available.size())])
		if not issue.is_empty(): _message = issue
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
