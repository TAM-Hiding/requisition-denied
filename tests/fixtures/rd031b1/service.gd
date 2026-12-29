extends "res://tests/validate_storage_cells.gd"
## Fixture injuries only. Every trial starts from a supported Builder point,
## moves through the room using OtisLocomotion, selects a drive with input
## events and leaves via the real shutter. No skip, warp or repair command.
const Runtime = preload("res://scripts/builder/runtime.gd")
const Files = preload("res://scripts/builder/files.gd")
const Controls = preload("res://scripts/builder/play_controls.gd")
const LIMBS := ["left_arm","right_arm","left_leg","right_leg"]
var service
var motion
var doc: Dictionary

func _tap(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await frames(2)

func _walk(action: String, axis: int, target: float, ticks: int) -> int:
	var direction := signf(target-otis.global_position[axis])
	Input.action_press(action)
	var spent := 0
	while spent<ticks and (target-otis.global_position[axis])*direction>.005:
		await physics_frame
		spent += 1
	Input.action_release(action)
	await frames(16)
	return spent

func _open() -> bool:
	facility = Runtime.create(doc,"@point",{},Vector3(15.2,4.8,-.71))
	root.add_child(facility)
	current_scene = facility
	var issue: String = await facility.world_restored
	check(issue=="","Fixture startup "+issue)
	if issue!="": return false
	otis = facility.get_node("Otis")
	if DisplayServer.get_name()=="headless":
		otis.locomotion.free()
		otis.locomotion=HeadlessLocomotion.new()
		otis.add_child(otis.locomotion)
	facility.add_child(Controls.new())
	service = facility.wake.service
	motion = facility.wake.motion
	await frames(22)
	return true

func _close() -> void:
	facility.queue_free()
	await frames(5)

func _trial(lost: Array) -> void:
	if not await _open(): return
	motion.set_condition(lost,true,false)
	await frames(4)
	var ticks := await _walk("move_forward",2,-2.42,510)
	var landed := otis.position
	if lost.size()==2 and "left_leg" in lost and "right_leg" in lost:
		check(otis.locomotion.posture==OtisLocomotion.Posture.PRONE,"No leg drives · arm crawl")
	await _tap(KEY_E)
	check(service.docked,"Reach service with %s at %s"%[lost,landed])
	if not service.docked:
		await _close()
		return
	var fit: Array = lost.duplicate()
	if fit.is_empty(): fit.append("ankle")
	for slot in fit:
		var before: String = service.installed[slot]
		check(service.SLOTS[service._selected]==slot,"Specific injured station")
		await _tap(KEY_ENTER)
		check(service.busy and service.installed[slot]==before and service.snapshot().has("error"),"No partial transaction")
		await frames(84)
		check(not service.busy and service.installed[slot]!=before,"Drive installed · "+service._message)
		check(before in service.tray and service.condition[before]==("rough" if slot=="ankle" else "offline"),"Return original drive")
		check(service._joint(slot).get_meta("drive_serial")==service.installed[slot],"Fitted serial")
	check(motion.failed.is_empty() and motion.noisy==not lost.is_empty(),"Independent capability restoration")
	var final: Dictionary = service.snapshot()
	await _tap(KEY_ESCAPE)
	check(not service.docked and otis.controls_enabled,"Contact release")
	if otis.locomotion.posture!=OtisLocomotion.Posture.STANDING:
		await _tap(KEY_ALT)
	if otis.locomotion.posture!=OtisLocomotion.Posture.STANDING:
		await _tap(KEY_ALT)
	check(otis.locomotion.posture==OtisLocomotion.Posture.STANDING,"Recovery to upright")
	var bad := final.duplicate(true)
	bad.tray.append(bad.installed.ankle)
	check(service.restore(bad)!="" and service.snapshot()==final,"Duplicate serial rejected atomically")
	check(service.restore(JSON.parse_string(JSON.stringify(final)))=="" and service.snapshot()==final,"Serialized ownership and condition")
	await _walk("move_left",0,13.80,80)
	await _walk("move_back",2,-.38,80)
	otis.locomotion.try_turn(PI/2)
	await _walk("move_forward",0,11.72,80)
	await _tap(KEY_E)
	await frames(68)
	check(facility.builder_doors.iris.opened,"Operate shutter at "+str(otis.position))
	await _walk("move_forward",0,9.72,80)
	check(facility.location_at(otis.position).room_id=="overlook","Cross into transfer bay at "+str(otis.position))
	print("Fixture ",lost," · pad ",landed," in ",ticks," ticks · fitted ",final.installed," · tray ",final.tray," · exit ",otis.position)
	await _close()

func _interlocks() -> void:
	if not await _open(): return
	await _walk("move_forward",2,-2.42,110)
	await _tap(KEY_E)
	var before: Dictionary = service.snapshot()
	var serial: String = service.offers("ankle")[0]
	check(service.request("left_arm",serial)!="" and service.snapshot()==before,"Reject mismatched drive")
	check(service.request("ankle",serial)=="","Start cancellable cycle")
	await frames(17)
	await _tap(KEY_ESCAPE)
	check(not service.busy and service.snapshot()==before,"Release during stroke rolls back")
	await _tap(KEY_E)
	var block := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(.1,.1,.1)
	block.add_child(shape)
	facility.add_child(block)
	block.global_position = service.cradle.to_global(Vector3(0,.53,.50))
	await frames(2)
	check(service.request("ankle",serial)!="" and service.snapshot()==before,"Aperture interlock")
	block.queue_free()
	await frames(3)
	check(service.request("ankle",serial)=="","Start interrupted stroke")
	var kit: RigidBody3D = facility.builder_items.drift_00
	kit.freeze = true
	kit.global_position = service.cradle.to_global(Vector3(0,.53,.50))
	await frames(90)
	check(service.snapshot()==before,"Late obstruction preserves every part")
	await _tap(KEY_ESCAPE)
	kit.global_position = otis.camera.to_global(Vector3(0,-.35,-.65))
	kit.linear_velocity = Vector3.ZERO
	kit.angular_velocity = Vector3.ZERO
	kit.freeze = false
	await frames(2)
	otis.camera.look_at(kit.global_position)
	check(otis.placement.begin_world(kit),"Hold real carrier with precision placement · "+otis.placement.last_grab_feedback)
	await frames(2)
	await _tap(KEY_E)
	check(service.docked and otis.placement.is_grabbing(),"Keep the hand-fed carrier in reach")
	await _tap(KEY_ENTER)
	await frames(90)
	check(not otis.placement.is_grabbing(),"Release empty carrier after the press stroke")
	check(service.installed.ankle=="K-drift_00" and not motion.noisy and is_instance_valid(kit) and not service._display["K-drift_00"].visible,"Carrier retained without duplicate drive")
	var kg := otis.body_mass_kg
	var force := otis.chassis.effective(AndroidChassis.Attribute.MANIPULATION_NEWTONS)
	check(service.request("left_arm","M-mount_grip")=="","Fit high-force forearm")
	await frames(90)
	check(motion.upgraded and is_equal_approx(otis.body_mass_kg,kg+2.) and is_equal_approx(otis.chassis.effective(AndroidChassis.Attribute.MANIPULATION_NEWTONS),force+250.),"Actual grip gain and mass cost")
	check(otis.equipment.rig().limbs[0].forearm.section==&"forearm_service","Actual Wayfarer forearm replaced")
	var final: Dictionary = service.snapshot()
	await _tap(KEY_ESCAPE)
	check(service.restore(JSON.parse_string(JSON.stringify(final)))=="" and service.snapshot()==final,"Fitted drives survive JSON round trip")
	var saved := Files.test(doc)
	check(not saved.has("error") and Files.revision(saved.state.wake.service)==Files.revision(final),"Last post-service checkpoint retains all serials · "+facility.last_world_report)
	await _close()
	if saved.has("error"): return
	facility = Runtime.create(doc,"",saved.state)
	root.add_child(facility)
	current_scene = facility
	var issue: String = await facility.world_restored
	check(issue=="","Rebuild after hand feed · "+issue)
	if issue=="":
		await frames(18)
		var fresh = facility.wake.service
		check(fresh.snapshot()==final and fresh._returns.get_child_count()==final.tray.size(),"Exact installed, stock and tray identities in rebuilt world")
		check(not fresh._display["K-drift_00"].visible and not fresh._display["M-mount_grip"].visible,"Empty carrier and stock fixture after Continue")
		var identities := {}
		for node in facility.find_children("*","Node3D",true,false):
			if node.has_meta("drive_serial"):
				var live_id: String = node.get_meta("drive_serial")
				identities[live_id] = identities.get(live_id,0)+1
		check(identities.size()==final.condition.size() and identities.values().max()==1,"Each physical cartridge has one owner after Continue")
		check(facility.wake.motion.upgraded and not facility.wake.motion.noisy and is_equal_approx(facility.get_node("Otis").body_mass_kg,kg+2.),"Rebuilt functional capabilities")
	await _close()

func run() -> void:
	doc = Files.read_plan("res://data/builder/RD-Stage01-First-Awakening-v02.rdplan")
	if doc.has("error"):
		push_error(doc.error)
		quit(1)
		return
	var states := [[]]
	for i in 4: states.append([LIMBS[i]])
	for i in 4:
		for j in range(i+1,4): states.append([LIMBS[i],LIMBS[j]])
	for state in states:
		await _trial(state)
		if failures: break
	if not failures: await _interlocks()
	print("RD-031B.1 service · ",checks," checks · ",failures," failures")
	quit(1 if failures else 0)
