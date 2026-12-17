extends "res://tests/fixtures/rd030b71/carrier.gd"
## Park Otis as in the legacy carrier test. After entering the VC menu,
## operate entirely with viewport events. No joint or item transforms.
const Service := preload("res://scripts/scrap/service_carrier.gd")
var pilot: OemPilot
var gun: FasteningTool
var dock: ScrapSupply.EquipmentStock

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await wait_ticks(12)
	world.scrap_supply.delivered.connect(func(part): parts.append(part))
	var panel: ScrapPanel = world.robotics_session.scrap_panel
	panel._tabs[3].pressed.emit()
	panel.select_stock(12)
	panel.dispense_button.pressed.emit()
	check(parts.size()==28,"Order M through terminal · "+panel.feedback.text)
	if parts.size()==28: await service()
	tap(KEY_ESCAPE)
	world.queue_free()
	await process_frame
	print("B.7.2 service · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func wait_ticks(count: int) -> void:
	for i in count: await physics_frame

func service() -> void:
	await wait_ticks(100)
	pilot = world.optics.pilot
	gun = parts[13]
	dock = parts[11]
	var machine: Dictionary = world.machines.describe(parts[0])
	if not await pilot_from_menu(machine): return
	var ui: Node = world.get_node("InteractionUI")
	tap(KEY_T)
	await wait_ticks(6)
	check(ui.inventory.active and ui.inventory.construct_pilot==pilot,"Machine inventory")
	tap(KEY_ESCAPE)
	await wait_ticks(6)
	check(not ui.inventory.active and pilot.control==machine.cluster,"Esc closes inventory only")
	var start := parts[0].global_position
	press(KEY_W,true)
	await wait_ticks(18)
	press(KEY_W,false)
	press(KEY_SPACE,true)
	await wait_ticks(48)
	press(KEY_SPACE,false)
	await wait_ticks(15)
	var approach := start.distance_to(parts[0].global_position)
	print("Approach m ",approach)
	check(approach>.05 and pilot.control.parking_brake and dock.storage.items().is_empty() and not gun.storage_owner,"Drive up to loose tool")
	await point_at(gun.global_position)
	tap(KEY_E)
	await wait_ticks(20)
	check(pilot.equipped==gun and not pilot.engineering,"E equips from world · "+pilot.readout())
	if pilot.equipped!=gun: return
	var rack := parts[12] as ScrapSupply.EquipmentStock
	var serials := {}
	for i in [19,14,23]:
		if i==23:
			tap(KEY_C)
			mouse(MOUSE_BUTTON_WHEEL_UP,true)
			mouse(MOUSE_BUTTON_WHEEL_UP,false)
			await wait_ticks(40)
			# Orbit clear of Otis before taking the right-hand shot.
			var orbit := InputEventMouseMotion.new()
			orbit.relative.x = .35/world.optics.actor.mouse_sensitivity
			orbit.screen_relative = orbit.relative
			root.push_input(orbit,true)
			await wait_ticks(40)
			check(world.optics.external,"Chase")
		var round_used: InstalledFastener = gun.rounds.back()
		await fire_at(i)
		var connection: FastenerConnection = world.fastening.between(parts[i],parts[i+1])
		check(connection!=null and round_used in connection.bolts,"Install on pad %d · %s" % [i,pilot.readout()])
		if not connection: return
		serials[i] = round_used
		var error := round_used.head().distance_to(mark(i))
		print("Installed #",round_used.id," on ",i," mark error mm ",error*1000.)
		check(error<.04,"Head inside painted circle")
		if i==19:
			tap(KEY_B)
			await wait_ticks(8)
			check(rack.rounds.size()==59 and gun.rounds.size()==20,"Finite refill")
	tap(KEY_R)
	await wait_ticks(5)
	check(gun.removing and is_zero_approx(pilot.yaw),"R removal only")
	for i in [23,14,19]:
		if i==14:
			tap(KEY_C)
			await wait_ticks(25)
			check(not world.optics.external,"Onboard")
		await fire_at(i)
		check(not world.fastening.between(parts[i],parts[i+1]) and (serials[i] in gun.rounds or serials[i] in gun.recovered),"Recover same round on pad %d · %s" % [i,pilot.readout()])
	tap(KEY_V)
	await wait_ticks(8)
	check(gun.grade_index==1 and gun.rounds.size()==20 and rack.rounds.size()==39,"Change grade from finite reserve")
	for i in 2:
		tap(KEY_1)
		await wait_ticks(35)
		check(not pilot.held and dock.storage.items()==[gun] and is_instance_valid(dock._dock_preview) and dock._dock_preview.visible,"Same gun secured in socket")
		tap(KEY_C)
		await wait_ticks(20)
		tap(KEY_2)
		await wait_ticks(30)
		check(pilot.equipped==gun and not gun.storage_owner and gun.grade_index==1,"Draw same gun across views")
		if not pilot.equipped: return
	await brake_trial()
	tap(KEY_X)
	await wait_ticks(10)
	check(not pilot.held and gun.state==InteractableObject.State.WORLD and not gun.storage_owner and not gun.freeze,"X releases real body")

func mark(i: int) -> Vector3:
	return parts[i].to_global(Service.MARKS[parts[i].get_meta(&"service_mark")])

func fire_at(i: int) -> void:
	mouse(MOUSE_BUTTON_RIGHT,true)
	await wait_ticks(12)
	await point_at(mark(i))
	await wait_ticks(36)
	await point_at(mark(i))
	await wait_ticks(18)
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	await wait_ticks(25)
	mouse(MOUSE_BUTTON_RIGHT,false)
	await wait_ticks(4)

func brake_trial() -> void:
	var start := parts[0].global_transform
	var error := 0.
	var angle := 0.
	press(KEY_S,true)
	for frame in 115:
		if frame==10: press(KEY_LEFT,true)
		if frame==25: press(KEY_LEFT,false)
		if frame==40:
			press(KEY_S,false)
			press(KEY_SPACE,true)
		if frame==103: press(KEY_SPACE,false)
		await physics_frame
		var ideal: Transform3D = pilot.gun.grip_pose()
		error = maxf(error,ideal.origin.distance_to(gun.global_position))
		angle = maxf(angle,ideal.basis.get_rotation_quaternion().angle_to(gun.global_basis.get_rotation_quaternion()))
	print("Reverse m ",start.origin.distance_to(parts[0].global_position)," turn deg ",rad_to_deg(start.basis.z.angle_to(parts[0].global_basis.z))," maximum grip mm ",error*1000.," deg ",rad_to_deg(angle))
	check(pilot.equipped==gun and error<.01 and angle<.05,"Stable through turning and braking")
	check(pilot.control.parking_brake and start.origin.distance_to(parts[0].global_position)>.1 and start.basis.z.angle_to(parts[0].global_basis.z)>.03,"Drive, turn and park")
