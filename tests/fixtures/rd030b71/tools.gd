extends "res://tests/fixtures/rd030b6/mobility.gd"
## Exercise the tool controller in isolation from docking. Stage the original
## Systems Chamber tool in Hall L. The carrier fixture covers the pickup route.

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = int(OS.get_environment("TRIAL"))
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 30: await physics_frame
	await bench()
	world.queue_free()
	await process_frame
	print("B.7.1 physical tools · %d checks, %d failures" % [checks, failures])
	quit(int(failures>0))

func click(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	check(world.optics.route(event),"Pilot receives mouse")

func press(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	check(world.optics.route(event),"Key captured")
	event.pressed = false
	world.optics.route(event)

func grip() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_G
	event.pressed = true
	world.optics.route(event)
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec()-start<210000: await physics_frame
	event.pressed = false
	world.optics.route(event)

func bench() -> void:
	var kit := preload("res://scripts/scrap/handling_jig.gd").new().order(world.scrap_supply,11)
	check(kit.ok,kit.error)
	if not kit.ok: return
	var tool: FasteningTool = world.bolt_tool
	for i in 180: await physics_frame
	var pilot: OemPilot = world.optics.pilot
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	check(pilot.start(machine.cluster).is_empty() and not pilot.engineering,"Start in ordinary controls")
	for i in 96: await physics_frame
	var graph: FasteningSystem = world.fastening
	var stop: InteractableObject = kit.parts[-3]
	var forward := -stop.global_basis.z.slide(Vector3.UP).normalized()
	var origin := stop.global_position - forward*.220
	origin.y = .111
	tool.global_transform = Transform3D(Basis.looking_at(forward),origin)
	tool.linear_velocity = Vector3.ZERO
	tool.angular_velocity = Vector3.ZERO
	tool.lock_rotation = false
	graph.sync_body_transform(tool)
	var plates: Array = kit.parts.slice(-2)
	for i in 20: await physics_frame
	await grip()
	for i in 8: await physics_frame
	check(pilot.held==tool,"Acquire live tool "+pilot.readout())
	if pilot.held!=tool: return
	var serial := tool.rounds.back() as InstalledFastener
	click(MOUSE_BUTTON_RIGHT,true)
	click(MOUSE_BUTTON_LEFT,true)
	click(MOUSE_BUTTON_LEFT,false)
	click(MOUSE_BUTTON_RIGHT,false)
	press(KEY_V)
	await physics_frame
	check(not pilot.tool.aiming and pilot.equipped==null and tool.grade_index==0 and tool.rounds.size()==20,"Loose cargo cannot operate")
	press(KEY_E)
	for i in 8: await physics_frame
	check(pilot.equipped==tool and not pilot.grips[pilot.arm].held,"E replaces cargo grip "+pilot.readout())
	if pilot.equipped!=tool: return
	click(MOUSE_BUTTON_RIGHT,true)
	await physics_frame
	check(pilot.tool.aiming,"RMB sights")
	for step in 4:
		var direction: Vector3 = world.optics.camera.to_local(plates[0].global_position).normalized()
		var motion := InputEventMouseMotion.new()
		motion.relative = Vector2(atan2(direction.x,-direction.z),-asin(direction.y))/(world.optics.actor.mouse_sensitivity*world.optics._aim_scale())
		world.optics.route(motion)
		for i in 20: await physics_frame
	check(pilot.tool._hint=="Ready to install","Reach through the active sight")
	click(MOUSE_BUTTON_LEFT,true)
	click(MOUSE_BUTTON_LEFT,false)
	for i in 3: await physics_frame
	var joint := graph.between(plates[0],plates[1])
	check(joint!=null and serial in joint.bolts and tool.rounds.size()==19,"LMB installs real bolt "+pilot.readout())
	press(KEY_B)
	await physics_frame
	check(tool.rounds.size()==19,"B cannot conjure rounds on bare bench")
	press(KEY_R)
	await physics_frame
	for i in 20: await physics_frame
	check(tool.removing and is_zero_approx(pilot.yaw),"R changes mode without turning")
	click(MOUSE_BUTTON_LEFT,true)
	click(MOUSE_BUTTON_LEFT,false)
	for i in 3: await physics_frame
	check(graph.between(plates[0],plates[1])==null and serial in tool.rounds and tool.rounds.size()==20,"R + LMB recovers same fastener "+pilot.readout())
	click(MOUSE_BUTTON_RIGHT,false)
	press(KEY_V)
	await physics_frame
	check(not pilot.tool.aiming and tool.rounds.is_empty() and tool.grade_index==1 and tool.recovered.size()==20,"V transfers grade to reserve")
	press(KEY_V)
	press(KEY_V)
	await physics_frame
	check(tool.grade_index==0 and tool.rounds.size()==20 and tool.recovered.is_empty() and serial in tool.rounds,"Return to original grade and serials")
	press(KEY_V)
	press(KEY_TAB)
	await physics_frame
	check(tool.grade_index==0 and not pilot.held,"Cancel pending actions on deselect")
	for i in 2: press(KEY_TAB)
	check(pilot.held==tool,"Re-select carrying arm")
	press(KEY_X)
	await physics_frame
	check(tool.state==InteractableObject.State.WORLD and not tool.freeze and not pilot.held,"X drops original tool")
	press(KEY_ESCAPE)
