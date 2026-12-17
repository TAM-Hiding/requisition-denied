extends "res://tests/fixtures/rd030b6/mobility.gd"
## Both rigs start with gravity and collisions on. After delivery every
## motion uses routed pilot commands and the world's ordinary physics.
const Frame := preload("res://scripts/scrap/climbing_jig.gd")
const Shop := preload("res://scripts/scrap/shop_collection.gd")

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = int(OS.get_environment("TRIAL"))
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 12: await physics_frame
	await pull_up()
	for i in 20: await physics_frame
	await mantis()
	world.queue_free()
	await process_frame
	print("B.7 two-arm transfer · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func command(code: Key, pressed: bool, linked := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = pressed
	event.shift_pressed = linked
	check(world.optics.route(event),"Pilot accepts "+OS.get_keycode_string(code))

func acquire(machine: Dictionary, support: PhysicsBody3D) -> void:
	var pilot: OemPilot = world.optics.pilot
	for side in 2:
		key(KEY_G)
		await physics_frame
		check(pilot.held == support,"Contact jaw %d on %s · %s" % [side,support,pilot.status])
		key(KEY_TAB)
		for wait_tick in 30: await physics_frame
	for part in machine.roles.arm:
		check(pilot.grips[part].held == support,"Both independent anchors survive selection")
	key(KEY_C)

func sole_height(frame: Frame) -> float:
	var height := INF
	for i in [1,2]:
		for x in [-.16,.16]:
			for y in [-.0375,.0375]:
				height = minf(height,frame.parts[i].to_global(Vector3(x,y,-.009)).y)
	return height

func pull_up() -> void:
	var frame := Frame.new()
	var kit := frame.order(world.scrap_supply)
	check(kit.ok,kit.get("error",""))
	if not kit.ok: return
	check(kit.parts.size()==Frame.TOTAL and kit.bolts.size()==7,"Production pull-up jig and seven fasteners")
	var body: InteractableObject = kit.parts[0]
	var portal: RigidBody3D = kit.parts[8].assembly_root()
	var c := PlacementClearance.new()
	check(c.configure(portal) and c.world_clear(portal.global_transform),"Portal starts clear of all machine parts")
	var machine: Dictionary = world.machines.describe(body)
	var pilot: OemPilot = world.optics.pilot
	check(pilot.start(machine.cluster).is_empty(),"Start VC")
	preload("res://tests/fixtures/rd030b71/engineering.gd").enter(world.optics)
	for i in 60 + 3 * (world.chassis_seed % 121): await physics_frame
	await acquire(machine,portal)
	var start := body.global_position
	var portal_start := portal.global_position
	var floor_y := sole_height(frame)
	var cell: VehicleModule = machine.batteries.front()
	var charge := cell.charge_wh
	var max_rise := 0.
	var max_clearance := 0.
	var free_ticks := 0
	var vertical := Vector2.ZERO
	var peak := 0.
	var breaks := 0
	var bounded := true
	var old_point: Vector3 = pilot.grips[pilot.arm]._anchor
	for t in 149:
		if t == 0 or t == 36: command(KEY_K,t==0)
		if t == 72 or t == 108: command(KEY_I,t==72)
		await physics_frame
		var load := Vector2.ZERO
		for i in 2:
			var grip = pilot.grips[machine.roles.arm[i]]
			if grip.held != portal: breaks += 1
			load[i] = grip.force.y
			peak = maxf(peak,grip.load_n)
			bounded = bounded and grip.load_n <= grip.limit_n + .01
		var rise := body.global_position.y-start.y
		var height := sole_height(frame)-floor_y
		max_rise = maxf(max_rise,rise)
		max_clearance = maxf(max_clearance,height)
		if height > .015:
			free_ticks += 1
			vertical += load
		if t%24 == 0:
			print(t," rise m ",rise," clear m ",height," wrist Y N ",load," portal delta ",portal.global_position-portal_start)
	var watts := (charge-cell.charge_wh)*3600.*60./149.
	vertical /= maxi(1,free_ticks)
	print("Lift kg ",machine.mass_kg," rise ",max_rise," clearance ",max_clearance," airborne ticks ",free_ticks,
		" mean airborne Y N ",vertical," peak N ",peak," watts ",watts," missed anchors ",breaks)
	check(breaks==0 and bounded and not portal.freeze,"Both real grips within rated reaction")
	check(max_rise>.04 and max_clearance>.025 and free_ticks>=12,"Whole sled clears floor")
	check(vertical.x>500 and vertical.y>500,"Both arms bear appreciable weight")
	check(watts>1050 and watts<1200,"Two arms, optics and standby debited once")
	check(sole_height(frame)-floor_y<.01,"Lower before changing grip")
	key(KEY_G)
	check(not pilot.held and pilot.grips[pilot._arms[1]].held==portal,"Only selected jaw released")
	await physics_frame
	for attempt in 6:
		command(KEY_I,true,false)
		for tick in 3: await physics_frame
		command(KEY_I,false,false)
		key(KEY_G)
		await physics_frame
		if pilot.held: break
	await physics_frame
	var shift := old_point.distance_to(pilot.grips[pilot.arm]._anchor)
	print("Replant m ",shift," body travel ",body.global_position-start," ",pilot.readout())
	check(pilot.held==portal and shift>.003,"Replant at a different point on steel")
	command(KEY_G,true)
	command(KEY_G,false)
	for part in machine.roles.arm: check(not pilot.grips[part].held,"Linked release")
	key(KEY_ESCAPE)
	for tick in 180: await physics_frame
	print("Portal at rest ",portal.global_position-portal_start," ",portal.linear_velocity)
	check(portal.global_position.y>portal_start.y-.03 and portal.linear_velocity.length()<.1,"Frame remains upright and settles")
	check(not body.freeze and body.global_position.y>start.y-.03 and body.linear_velocity.length()<.6,"Safe landing")
	for part in kit.parts: part.queue_free()

func mantis() -> void:
	var shop := Shop.new()
	var kit := shop.order_design(world.scrap_supply,0)
	check(kit.ok,kit.get("error",""))
	if not kit.ok: return
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	var pilot: OemPilot = world.optics.pilot
	check(pilot.start(machine.cluster).is_empty(),"Pilot Mantis")
	preload("res://tests/fixtures/rd030b71/engineering.gd").enter(world.optics)
	for i in 45: await physics_frame
	# Low steel ledge made of two central 650 mm flats welded to a
	# 750 mm plate. It is free to slide and tip under wrist reaction.
	var base := shop.make_part("flat_plate_750mm",Vector3(0,.009,-1.104))
	for side: float in [-1,1]:
		var post := shop.make_part("flat_bar_650mm",Vector3(side*.0375,.343,-1.104),shop.VERTICAL)
		for edge: float in [-1,1]:
			var p := Vector3(side*.0375-.028,.018,-1.104+.009*edge)
			var issue := shop.fillet(base,post,p,p+Vector3.RIGHT*.056,Vector3(0,1,edge))
			check(issue.is_empty(),"Weld rail "+issue)
	var ledge := base.assembly_root() as InteractableObject
	var c := PlacementClearance.new()
	check(c.configure(ledge) and c.world_clear(ledge.global_transform),"No staged rail penetration")
	for i in 10: await physics_frame
	await acquire(machine,ledge)
	var start: float = machine.cluster.global_position.y
	var cell: VehicleModule = machine.batteries.front()
	var charge := cell.charge_wh
	var missed := 0
	var peak := 0.
	var max_rise := 0.
	var bounded := true
	for t in 60:
		if t==0 or t==36: command(KEY_K,t==0)
		await physics_frame
		var sum := 0.
		for grip in pilot.grips.values():
			if grip.held != ledge: missed += 1
			sum += grip.load_n
		peak = maxf(sum,peak)
		bounded = bounded and sum <= 490.51
		max_rise = maxf(max_rise,machine.cluster.global_position.y-start)
	var watts := (charge-cell.charge_wh)*3600.
	print("Mantis kg ",machine.mass_kg," peak combined N ",peak," VC rise m ",max_rise,
		" watts ",watts," missed anchors ",missed)
	check(peak>50 and bounded and machine.mass_kg>300 and max_rise<.025,"MA-2 pair braces but cannot lift Mantis")
	key(KEY_ESCAPE)
