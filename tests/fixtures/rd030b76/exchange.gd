extends "res://tests/fixtures/rd030b71/carrier.gd"
## Actual Hall button, reticle, key routing and menu callbacks. Place only
## the operator beside the pad. The jig and every later contact use physics.
class Captured extends OtisLocomotion:
	func input_active() -> bool:
		return actor.controls_enabled

var operator: OtisController
var hud: Node
var vc: VehicleModule
var small: VehicleModule
var large: VehicleModule
var drive: VehicleDrive

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	operator = world.get_node("Otis")
	hud = world.get_node("InteractionUI")
	drive = world.vehicle_drive
	if DisplayServer.get_name()=="headless":
		operator.locomotion.free()
		operator.locomotion = Captured.new()
		operator.add_child(operator.locomotion)
	await ticks(12)
	var kiosk: ScrapPanel = world.robotics_session.scrap_panel
	world.scrap_supply.delivered.connect(func(item): parts.append(item))
	kiosk._tabs[3].pressed.emit()
	kiosk.select_stock(15)
	kiosk.dispense_button.pressed.emit()
	check(parts.size()==10,"Deliver P · "+kiosk.feedback.text)
	if parts.size()==10: await exchange()
	world.queue_free()
	await process_frame
	print("Hall P · %d checks · %d failures" % [checks,failures])
	quit(int(failures!=0))

func ticks(count: int) -> void:
	for i in count: await physics_frame

func operate(item: VehicleModule, action: StringName) -> bool:
	operator.camera.look_at(item.to_global(Vector3.UP*(.10 if item==vc else .032) + Vector3.FORWARD*(.035 if item!=vc else 0.)))
	await ticks(3)
	tap(KEY_E)
	await ticks(40 if item!=vc else 8)
	var index: int = hud.menu_actions.find(action)
	var allowed: bool = hud.menu_open and hud.menu_target==item and index>=0 and not hud.menu_items.get_child(index).disabled
	check(allowed,"Reticle E on %s → %s, actual %s %s" % [item.name,action,hud.target,hud.menu_actions])
	if not allowed: return false
	hud.menu_items.get_child(index).pressed.emit()
	print(action," · ",hud.status.text)
	await ticks(4)
	return true

func trace(label: String) -> float:
	var state := drive.configuration(vc)
	var speed: float = state.root.linear_velocity.slide(Vector3.UP).length()
	print(label," · ",state.status," · ",state.operating_state," · ",speed," m/s · ",state.power_w,
		" W / ",state.available_w," W · ",small.charge_wh," + ",large.charge_wh," Wh · ",state.mass_kg," kg")
	return speed

func exchange() -> void:
	vc = parts[5]
	small = parts[7]
	large = parts[9]
	var side := vc.global_basis.x
	var ahead := -vc.global_basis.z
	var stage := parts[0].global_position-side*.83+ahead*.31
	stage.y = .015
	operator.global_position = stage
	operator.global_rotation.y = atan2(-side.x,-side.z)
	world.fastening.sync_body_transform(operator)
	operator.camera.make_current()
	await ticks(70)
	var start := vc.global_position
	var operation: VehicleOperation = world.vehicle_operation
	trace("Parked")
	check(drive.configuration(vc).batteries==[small] and small.fastened and not large.fastened,"Only retained BP-02 supplies")
	check(world.fastening.between(parts[6],parts[0])!=null and world.fastening.between(parts[8],parts[0])!=null,"Both trays drilled into deck")
	if not await operate(vc,&"service_crawl"): return
	await ticks(62)
	var speed := trace("One")
	check(speed>.055 and speed<.25 and (vc.global_position-start).dot(ahead)>.05,"Crawl uses real wheel torque")
	check(small.charge_wh<small.capacity_wh and large.charge_wh==large.capacity_wh,"No standby drain from loose pack")
	check(operation.capture().assignments.is_empty(),"No full speed route after Continue")
	if not await operate(large,&"insert_module"): return
	await ticks(32)
	speed = trace("Both")
	check(drive.configuration(vc).batteries.size()==2 and large.charge_wh<large.capacity_wh and speed>.055,"Both contribute in motion")
	if not await operate(small,&"release_latch"): return
	var before := small.charge_wh
	var remaining := large.charge_wh
	var at := vc.global_position
	await ticks(35)
	speed = trace("Second")
	check(speed>.055 and speed<.25 and (vc.global_position-at).dot(ahead)>.035,"Carrier keeps moving under load")
	check(drive.configuration(vc).batteries==[large] and not small.fastened and large.charge_wh<remaining and small.charge_wh==before,"Released provider disconnected")
	await lift_clear()
	check(trace("First removed")>.055,"Still driving with the first pack off the carrier")
	if not await operate(large,&"release_latch"): return
	remaining = large.charge_wh
	await ticks(50)
	var coast := trace("No power")
	check(not drive.configuration(vc).powered and drive.configuration(vc).power_w==0. and large.charge_wh==remaining,"Final withdrawal cuts drive")
	check(operation.assignments[vc].paused and coast<speed+.01,"Loss cancels command without impulse")
	# Verify the passive brake with the last pack isolated. Take the whole
	# battery off the mating surface before returning it to the guides.
	if "coast" not in OS.get_cmdline_user_args():
		if not await operate(vc,&"park_vehicle"): return
		await ticks(65)
		check(trace("Unpowered brake")<.03 and vc.parking_brake,"Manual parking remains mechanical")
		await remove_last()
	if not await operate(large,&"insert_module"): return
	await ticks(25)
	speed = trace("Reconnected")
	check(drive.configuration(vc).powered and large.charge_wh<=remaining and large.charge_wh>remaining-.1,"Same pack recovers at real charge")
	check(operation.assignments[vc].paused and speed<coast+.03,"No automatic restart")
	if "coast" in OS.get_cmdline_user_args():
		check(not vc.parking_brake and drive.configuration(vc).operating_state=="Neutral","Reconnecting in neutral preserves coasting")
	if not await operate(vc,&"park_vehicle"): return
	await ticks(60)
	trace("Brake")
	check(vc.parking_brake and drive.configuration(vc).root.linear_velocity.length()<.03,"Explicit brake parks recovered carrier")

	if not await operate(vc,&"service_crawl"): return
	start = vc.global_position
	for i in 925:
		await physics_frame
		if operation.assignments[vc].paused: break
	await ticks(45)
	var distance := (vc.global_position-start).dot(ahead)
	print("Reissued travel ",distance," m · ",trace("Auto-stop")," m/s")
	check(distance>.94 and distance<1.06,"Second command drives one finite service length")
	check(operation.assignments[vc].paused and vc.parking_brake and drive.configuration(vc).root.linear_velocity.length()<.03,"Automatic stop and park")

func take(pack: VehicleModule) -> bool:
	operator.camera.look_at(pack.to_global(Vector3.UP*.03))
	await ticks(3)
	var event := InputEventKey.new()
	event.keycode = KEY_G
	event.physical_keycode = KEY_G
	event.pressed = true
	event.shift_pressed = true
	root.push_input(event,true)
	# Use the existing Hall N wall-clock hold. Fixed-fps hosts otherwise
	# produce a variable number of extra steps after the grip catches.
	OS.delay_msec(225)
	event.pressed = false
	root.push_input(event,true)
	var held := operator.placement.is_grabbing() and operator.placement._grab==pack
	check(held,"Shift+G takes "+str(pack.name)+" alone · "+operator.placement.last_grab_feedback)
	return held

func remove_last() -> void:
	var tray := parts[8]
	var remaining := large.charge_wh
	if not await take(large): return
	for i in 2:
		mouse(MOUSE_BUTTON_WHEEL_DOWN,true)
		mouse(MOUSE_BUTTON_WHEEL_DOWN,false)
	# Keep the reticle above the tray while lifting. With the brake set,
	# reversing the scroll and aim should return the body to its resting pose.
	var eye := operator.camera.global_position
	var aim := tray.to_global(Vector3.UP*.016)
	var span := (aim-eye).slide(Vector3.UP).length_squared()
	aim.y = eye.y-sqrt(maxf(.001,operator.placement.distance**2-span))
	operator.camera.look_at(aim)
	await ticks(36)
	var clearance := tray.to_local(large.global_position).y - .016
	print("BP-03 lift ",clearance," m · ",operator.placement.last_grab_feedback)
	check(clearance>.12 and drive.configuration(vc).power_w==0.,"Last cell leaves the insertion envelope with no power")
	for i in 2:
		mouse(MOUSE_BUTTON_WHEEL_UP,true)
		mouse(MOUSE_BUTTON_WHEEL_UP,false)
	operator.camera.look_at(tray.to_global(Vector3.UP*.016))
	await ticks(40)
	tap(KEY_G)
	await ticks(22)
	var offset := tray.to_local(large.global_position)
	print("Returned BP-03 ",offset," · ",operator.placement.last_grab_feedback)
	check(not operator.placement.is_grabbing() and offset.distance_to(Vector3.UP*.016)<.024,"Last cell rests loose in guides")
	check(not large.fastened and large.charge_wh==remaining and not drive.configuration(vc).powered,"No debit before latch")

func lift_clear() -> void:
	if not await take(small): return
	var start := small.global_position
	for i in 2:
		mouse(MOUSE_BUTTON_WHEEL_DOWN,true)
		mouse(MOUSE_BUTTON_WHEEL_DOWN,false)
	for i in 28:
		operator.camera.look_at(parts[6].to_global(Vector3.UP*.365))
		await physics_frame
	var lift := small.global_position.y-start.y
	print("BP-02 lift ",lift," m · ",operator.placement.last_grab_feedback," · ",parts[6].to_local(small.global_position)," goal ",parts[6].to_local(operator.placement.target_position()))
	check(lift>.08 and drive.configuration(vc).batteries==[large],"Physical pack clears both guides")
	# Look behind the advancing deck and leave the part on the open floor.
	operator.camera.look_at(operator.global_position + vc.global_basis.z*.95 + Vector3.UP*.45)
	await ticks(40)
	tap(KEY_G)
	await ticks(24)
	check(not operator.placement.is_grabbing() and not small.fastened and small.global_position.distance_to(parts[6].global_position)>.4,"Loose cell left clear of chassis")
