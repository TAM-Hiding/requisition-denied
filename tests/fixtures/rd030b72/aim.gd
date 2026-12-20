extends "res://tests/fixtures/rd030b71/carrier.gd"
const Service := preload("res://scripts/scrap/service_carrier.gd")
var optics: OemOptics

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	optics = world.optics
	await settle(20)
	var order := Service.new().order(world.scrap_supply)
	check(order.ok,order.error)
	if order.ok:
		parts.assign(order.parts)
		await settle(95)
		await measure()
		await otis_trials()
	world.queue_free()
	await process_frame
	print("B.7.2 aim · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func settle(ticks: int) -> void:
	for t in ticks: await physics_frame

func sight(point: Vector3) -> void:
	for i in 6:
		var direction := optics.camera.to_local(point).normalized()
		var error := Vector2(atan2(direction.x,-direction.z),-asin(direction.y))
		if error.length()<.00015: break
		var motion := InputEventMouseMotion.new()
		motion.relative = error / (optics.actor.mouse_sensitivity * optics._aim_scale())
		motion.screen_relative = motion.relative
		root.push_input(motion,true)
		await settle(5+ceili(error.length()*16.))

func compare(tool: FasteningTool,index: int,label: String) -> void:
	var plate := parts[index]
	var mark := plate.to_global(Service.MARKS[[14,23,19].find(index)])
	await sight(mark)
	await settle(36)
	var pilot := optics.pilot
	var hit := optics.aim_hit(8.,[tool.get_rid()])
	var point: Vector3 = hit.get("position",Vector3.ZERO)
	check(point.distance_to(mark)<.03,"Reticle on marked pad %s %s %s %s" % [index,label,point,mark])
	if index==19 and label=="offset":
		var origin := tool.to_global(FasteningTool.MUZZLE)
		var wall: Node3D = world.box(world,"BoreBlocker",Vector3.ONE*.055,origin.lerp(point,.18),null,true)
		await settle(4)
		var count := tool.rounds.size()
		mouse(MOUSE_BUTTON_LEFT,true)
		mouse(MOUSE_BUTTON_LEFT,false)
		await settle(3)
		check(pilot.tool._hint=="Muzzle blocked" and count==tool.rounds.size(),"Clear reticle with intervening muzzle obstacle")
		wall.queue_free()
		await settle(4)
	var shot: InstalledFastener = tool.rounds.back()
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	await settle(5)
	var joint: FastenerConnection = world.fastening.between(plate,parts[index+1])
	check(joint!=null and shot in joint.bolts,"Install %s %s %s" % [index,label,pilot.readout()])
	if not joint or shot not in joint.bolts: return
	record(label,index,point,shot,tool.to_global(FasteningTool.MUZZLE))
	tap(KEY_R)
	await settle(22)
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	await settle(5)
	check(shot in tool.rounds and not world.fastening.between(plate,parts[index+1]),"Recover %s %s %s" % [index,label,pilot.readout()])
	tap(KEY_R)
	await settle(3)

func record(label: String,index: int,point: Vector3,shot: InstalledFastener,origin: Vector3) -> void:
	var cross: Control = world.get_node("InteractionUI").crosshair
	var px := cross.get_global_rect().get_center().distance_to(root.get_visible_rect().get_center())
	if label=="Otis" and optics.actor.equipment.presentation.sight_replaces_crosshair():
		var tip := optics.actor.equipped_tool().to_global(FasteningTool.REAR_SIGHT_TIP)
		px = optics.actor.camera.unproject_position(tip).distance_to(root.get_visible_rect().get_center())
	var mm := shot.head().distance_to(point)*1000.
	print("MEASURE %s,%s,%d,%.3f,%.3f,%.3f" % [label,root.get_visible_rect().size,index,point.distance_to(origin),px,mm])
	check(px<=1. and mm<=10.,"Reticle within 1 px and shot within 10 mm of intended surface")

func mount() -> VehicleModule:
	var supply: ScrapSupply = world.scrap_supply
	var graph: FasteningSystem = world.fastening
	var pose := parts[18].global_transform.translated_local(Vector3(-.18,.017,0))
	var entry: Dictionary = supply.oem_catalog.filter(func(e): return e.recipe=="oem_stalk").front()
	var optic := supply.create_article(entry,supply.next_id,pose) as VehicleModule
	graph.sync_body_transform(optic)
	var bolt := graph.create_round(FasteningTool.GRADES[1])
	var issue := graph.install(bolt,optic.to_global(Vector3(.044,.022,.044)),-optic.global_basis.y,.1)
	check(issue.is_empty(),"Offset optic installation "+issue)
	return optic

func measure() -> void:
	var second: VehicleModule
	await settle(30)
	var machine: Dictionary = world.machines.describe(parts[0])
	if not await pilot_from_menu(machine): return
	var pilot := optics.pilot
	var tool := parts[13] as FasteningTool
	tool.configure_removal("Toggle",5.)
	await settle(10)
	await sight(tool.global_position)
	tap(KEY_E)
	await settle(12)
	check(pilot.equipped==tool,"Equip loose gun "+pilot.readout())
	if pilot.equipped!=tool: return
	second = mount()
	await settle(15)
	for kind in ["onboard","chase","offset"]:
		if kind=="chase":
			var shoulder := InputEventKey.new()
			shoulder.physical_keycode = KEY_C
			shoulder.shift_pressed = true
			shoulder.pressed = true
			root.push_input(shoulder,true)
			shoulder.pressed = false
			root.push_input(shoulder,true)
			mouse(MOUSE_BUTTON_WHEEL_UP,true)
			mouse(MOUSE_BUTTON_WHEEL_UP,false)
			await settle(30)
			check(optics.external and optics.zoom<1.,"Zoom chase camera")
		elif kind=="offset":
			tap(KEY_C)
			var key_event := InputEventKey.new()
			key_event.physical_keycode = KEY_2
			key_event.ctrl_pressed = true
			key_event.pressed = true
			root.push_input(key_event,true)
			key_event.pressed = false
			root.push_input(key_event,true)
			check(optics.selected==second,"Select bolted rear optic")
		mouse(MOUSE_BUTTON_RIGHT,kind!="offset")
		root.size = Vector2i(1280,800 if kind!="onboard" else 720)
		await settle(6)
		for index in [14,19,23]:
			if kind=="chase" and index==23:
				await sight(parts[index].to_global(Service.MARKS[1]))
				await settle(16)
				var count := tool.rounds.size()
				mouse(MOUSE_BUTTON_LEFT,true)
				mouse(MOUSE_BUTTON_LEFT,false)
				await settle(4)
				check(tool.rounds.size()==count and pilot.tool._hint=="Operator blocks sight","Otis screens the pad")
				mouse(MOUSE_BUTTON_RIGHT,false)
				await settle(3)
				var orbit := InputEventMouseMotion.new()
				orbit.relative = Vector2(.35/optics.actor.mouse_sensitivity,0)
				orbit.screen_relative = orbit.relative
				root.push_input(orbit,true)
				await settle(38)
				mouse(MOUSE_BUTTON_RIGHT,true)
				await settle(3)
			await compare(tool,index,kind)
	# The gimbal can rotate beyond the wrist's mechanical stops.
	var rear := optics.camera.global_position+optics.camera.global_basis.z*1.4
	var backstop: Node3D = world.box(world,"BehindCart",Vector3.ONE*.28,rear,null,true)
	await sight(rear)
	await settle(24)
	var before := tool.rounds.size()
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	await settle(4)
	check(tool.rounds.size()==before and pilot.tool._hint=="Target out of reach","Impossible angle rejected "+pilot.tool._hint)
	backstop.queue_free()
	mouse(MOUSE_BUTTON_RIGHT,false)
	tap(KEY_1)
	await settle(8)
	tap(KEY_ESCAPE)
	await settle(6)

func otis_input(action: StringName,down := true) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = down
	check(world.get_node("InteractionUI").handle_fastening_input(event),"Otis routes "+action)

func otis_trials() -> void:
	var actor := optics.actor
	var tool: FasteningTool = world.bolt_tool
	check(actor.equipment.pick_up(tool).ok,"Otis equips original")
	tool.configure_removal("Toggle",5.)
	for exterior in [false,true]:
		root.size = Vector2i(1280,800 if exterior else 720)
		for index in [14,19,23]:
			var plate := parts[index]
			var slot := [14,23,19].find(index)
			var mark := plate.to_global(Service.MARKS[slot])
			var foot := plate.to_global([Vector3(0,1.05,-.84),Vector3(0,2.42,.48),Vector3(0,1.82,-.55)][slot])
			foot.y = .015
			actor.global_position = foot
			actor.velocity = Vector3.ZERO
			actor.global_rotation.y = atan2(foot.x-mark.x,foot.z-mark.z)
			world.fastening.sync_body_transform(actor)
			actor.camera.look_at(mark)
			actor.view_camera.third_person = exterior
			actor.view_camera.restore_view()
			otis_input(&"tool_secondary_aim",not exterior)
			await settle(15)
			var view := root.get_camera_3d()
			for step in 10:
				var ray := view.to_local(mark).normalized()
				if absf(ray.y)<.00005: break
				actor.camera.rotation.x += asin(ray.y)
				await settle(2)
			var hit := actor.target_hit(false,FasteningTool.RANGE)
			var point: Vector3 = hit.get("position",Vector3.ZERO)
			var shot: InstalledFastener = tool.rounds.back()
			otis_input(&"tool_primary")
			var mode := "shoulder" if exterior else "Otis"
			check(point.distance_to(mark)<.03 and shot.a==plate,"Otis pad %s %s %s %s" % [index,mode,point,mark])
			if shot.a!=plate: continue
			record(mode,index,point,shot,actor.camera.global_position)
			await settle(4)
			otis_input(&"tool_mode_toggle")
			otis_input(&"tool_primary")
			check(shot in tool.rounds,"Otis recovers %s" % index)
			otis_input(&"tool_mode_toggle")
			await settle(4)
