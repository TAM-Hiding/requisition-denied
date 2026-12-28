extends "res://tests/fixtures/rd030b71/carrier.gd"
const Bay := preload("res://scripts/scrap/walking_bay.gd")

var reverse_hand := false
# Repeat the #52 right turn with a chosen diagonal correction (physics ticks).
var correction := 0
var delayed_contact := false
var pilot: OemPilot
var optic: OemOptics
var panel_face: InteractableObject
var bracket: InteractableObject
var gun: FasteningTool

func wait_ticks(count: int) -> void:
	for i in count: await physics_frame

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty(): correction = args[0].to_int()
	delayed_contact = args.has("delayed-contact")
	reverse_hand = correction>0 or OS.get_environment("OPPOSITE")=="1"
	await trial()
	print("B.7.3 bay · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func trial() -> void:
	parts.clear()
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await wait_ticks(12)
	if reverse_hand:
		await assemble_alternate()
	else:
		world.scrap_supply.delivered.connect(func(part): parts.append(part))
		var panel: ScrapPanel = world.robotics_session.scrap_panel
		panel._tabs[3].pressed.emit()
		panel.select_stock(13)
		panel.dispense_button.pressed.emit()
		check(parts.size()==18,"Order N through terminal · "+panel.feedback.text)
	if parts.size()==18: await work()
	tap(KEY_ESCAPE)
	await preload("res://tests/fixtures/rd030x/retire.gd").unload(self, world)

func assemble_alternate() -> void:
	# Dispense loose stock, drill each connection and retain the loose
	# angle and gun. Start with the frame turned away from the panel.
	var source: ScrapSupply = world.scrap_supply
	var search := source.search(true)
	var site := search.find_site(Bay.bounds(),.009,[PI/2,-PI/2])
	check(not site.is_empty(),"Alternate approach clearance")
	if site.is_empty(): return
	var graph: FasteningSystem = world.fastening
	var plan := Bay.layout(source)
	for i in plan.size():
		var row: Dictionary = plan[i]
		var pose: Transform3D = row.pose
		if i<10:
			pose = pose.rotated(Vector3.UP,.14) if not correction else pose.rotated(Vector3.UP,PI/2).translated(Vector3(5.,0,5.))
		if i in [15,Bay.GUN]: pose.origin.x *= -1.
		if i==15: row.bolt.x *= -1.
		var body := source.create_article(row.entry,source.next_id,site.pose*pose)
		body.lock_rotation = false
		graph.sync_body_transform(body)
		parts.append(body)
		if row.has("bolt"):
			var round_id := graph.create_round(FasteningTool.GRADES[1])
			var ray := Vector3.UP if row.get("reverse",false) else Vector3.DOWN
			var issue := graph.install(round_id,body.to_global(row.bolt),body.global_basis*row.get("drill",ray),.10)
			check(issue.is_empty() and graph.between(body,parts[row.get("backing",0)])!=null,"Stock bolt %s %s" % [i,issue])
		if i==Bay.PANEL or i==Bay.BRACKET: Bay.mark(body,int(i==Bay.BRACKET))

func approach(to: float) -> void:
	press(KEY_W,true)
	for i in 1250:
		await physics_frame
		if -parts[0].to_local(panel_face.global_position).z < to: break
	press(KEY_W,false)
	await wait_ticks(45)
	print("Stopped ",parts[0].to_local(panel_face.global_position)," feet ",parts[0].global_basis.y)

func shift_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.shift_pressed = true
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func work() -> void:
	optic = world.optics
	pilot = optic.pilot
	panel_face = parts[Bay.PANEL]
	bracket = parts[Bay.BRACKET]
	gun = parts[Bay.GUN]
	var machine: Dictionary = world.machines.describe(parts[0])
	print("kg ",machine.mass_kg)
	await wait_ticks(35)
	var launch: Vector3 = parts[0].global_position
	if not await pilot_from_menu(machine): return
	# Replay the original approach with a free gimbal and precision walk.
	check(optic.steering.label()=="Locked","Walker defaults to Locked")
	shift_key(KEY_Y)
	check(optic.precision_walk and optic.camera_relative,"Precision travel independent of heading frame")
	tap(KEY_Z)
	check(optic.steering.label()=="Independent","Select independent fabrication")
	if reverse_hand:
		if correction:
			press(KEY_W,true)
			for i in 900:
				await physics_frame
				if -parts[0].to_local(panel_face.global_position).z < .13: break
			press(KEY_W,false)
			await wait_ticks(45)
			print("Corner ",parts[0].global_position," local ",parts[0].to_local(panel_face.global_position))
		press(KEY_RIGHT,true)
		for i in 260:
			await physics_frame
			if parts[0].global_basis.z.dot(panel_face.global_basis.z) < (.125 if correction else .055): break
		press(KEY_RIGHT,false)
		await wait_ticks(45)
		if delayed_contact:
			await wait_ticks(45)
			await check_slab(machine)
			return
		print("After turn ",parts[0].to_local(panel_face.global_position))
	else: tap(KEY_TAB)
	await approach(1.012)
	await point_at(gun.global_position)
	check(optic.aim_hit(8.).get("collider")==gun,"Clear tool sightline")
	tap(KEY_E)
	await wait_ticks(16)
	print("Equip ",pilot.readout())
	check(pilot.equipped==gun,"Equip")
	if not pilot.equipped: return
	await mate_and_shoot(launch)

func mate_and_shoot(launch: Vector3) -> void:
	tap(KEY_1)
	await wait_ticks(50)
	tap(KEY_TAB)
	tap(KEY_Y)
	if correction:
		press(KEY_A,true)
		press(KEY_W,true)
		await wait_ticks(correction)
		press(KEY_A,false)
		await approach(.725)
		print("Correction ",correction," travel ",parts[0].global_position.distance_to(launch))
	else:
		await approach(.741 if reverse_hand else .728)
	check(parts[0].global_position.distance_to(launch)>.8,"Walk up to the panel")
	await grip_bar()
	if pilot.held!=bracket: return
	var support: Variant = pilot.grips[pilot.arm]
	# Lift just clear of the ledge before mating. Look through the empty
	# hand to avoid moving the bracket with the return mouse motion.
	var initial := panel_face.to_local(bracket.global_position)
	var lift := InputEventMouseMotion.new()
	lift.relative = Vector2(0,-.305/optic.actor.mouse_sensitivity)
	lift.screen_relative = lift.relative
	root.push_input(lift,true)
	await wait_ticks(38)
	var lifted := panel_face.to_local(bracket.global_position)
	print("Lift ",lifted-initial)
	check(lifted.x>initial.x+.002 and lifted.y<initial.y-.01,"Angle lifts and moves toward backing")
	tap(KEY_TAB)
	await point_at(panel_face.to_global(Vector3(.28,.009,0)))
	tap(KEY_TAB)
	check(not bracket.fastened,"Loose angle before placement")
	tap(KEY_J)
	await wait_ticks(75)
	print("Mate ",pilot.readout())
	tap(KEY_TAB)
	tap(KEY_2)
	await wait_ticks(15)
	await frame_tool()
	mouse(MOUSE_BUTTON_RIGHT,true)
	await point_at(bracket.to_global(Vector3(0,.012,-.048)))
	await wait_ticks(135)
	print("Aim shot ",pilot.readout())
	print("Mated bore ",gun.feedback_ray(gun.to_global(FasteningTool.MUZZLE),-gun.global_basis.z,gun))
	check(support.held==bracket and support.load_n>0.,"Independent grip until shot")
	var shot: InstalledFastener = gun.rounds.back()
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	await wait_ticks(5)
	print("Shot ",pilot.readout())
	var joint: FastenerConnection = world.fastening.between(panel_face,bracket)
	check(joint!=null and shot in joint.bolts and gun.rounds.size()==19 and shot.a==bracket and shot.b==panel_face,"Physical bolt")
	if not joint: return
	# Rebuilt collider and withdrawing wrist block the bore transiently.
	if "blocked" in pilot.readout():
		mouse(MOUSE_BUTTON_LEFT,true)
		mouse(MOUSE_BUTTON_LEFT,false)
		await wait_ticks(2)
		print("Obstruction ",pilot.readout())
		check(gun.rounds.size()==19 and joint.bolts.size()==1 and "blocked" in pilot.readout(),"Blocked shot conserves ammunition")
	else:
		check(false,"Expected obstructed view while clearing the wrist")
	mouse(MOUSE_BUTTON_RIGHT,false)
	if support.held:
		tap(KEY_TAB)
		tap(KEY_G)
		tap(KEY_TAB)
	var start: Vector3 = parts[0].global_position
	press(KEY_S,true)
	await wait_ticks(48)
	press(KEY_S,false)
	await wait_ticks(70)
	print("Reverse ",parts[0].global_position.distance_to(start)," ",pilot.readout())
	check(not support.held and parts[0].global_position.distance_to(start)>.10 and world.fastening.between(panel_face,bracket)==joint and shot in joint.bolts,"Retained after release and withdrawal")
	mouse(MOUSE_BUTTON_RIGHT,true)
	tap(KEY_R)
	await point_at(shot.head())
	await wait_ticks(125)
	print("Recover aim ",pilot.readout())
	mouse(MOUSE_BUTTON_LEFT,true)
	mouse(MOUSE_BUTTON_LEFT,false)
	await wait_ticks(8)
	print("Recover ",pilot.readout())
	check(shot in gun.rounds and not world.fastening.between(panel_face,bracket),"Recover original round and separate")
	mouse(MOUSE_BUTTON_RIGHT,false)

# Other sight fixtures may select a chase view before shouldering.
func frame_tool() -> void:
	pass

func grip_bar() -> void:
	var mark := bracket.to_global(Vector3(.118 if reverse_hand else -.118,.024,-.048))
	await point_at(mark)
	check(optic.aim_hit(8.).get("collider")==bracket,"Clear grip sightline")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_G
	event.shift_pressed = true
	event.pressed = true
	root.push_input(event,true)
	# The gameplay hold gate uses wall time even under --fixed-fps.
	OS.delay_msec(225)
	event.pressed = false
	root.push_input(event,true)
	for i in 220:
		await physics_frame
		if pilot.held: break
	check(pilot.held==bracket,"Hold the angle")

# Additional pause reproduces an underside contact at tick 130 on #52.
# The full no-pause fabrication replay remains a separate mandatory run.
func check_slab(machine: Dictionary) -> void:
	var peak := 0.
	var visible := 0.
	var inverted := 0
	var sampled := 0
	var burst := {}
	var longest := 0
	var slab := world.find_child("SlabCollider",true,false) as StaticBody3D
	var deck := (slab.get_child(0) as CollisionShape3D)
	var top: float = deck.global_position.y + deck.shape.size.y*.5
	press(KEY_W,true)
	for tick in 240:
		await physics_frame
		for leg in machine.roles.leg:
			var rig: Dictionary = leg.get_meta(&"oem_rig")
			var foot: RigidBody3D = rig.joints.back()
			var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
			for k in state.get_contact_count():
				if state.get_contact_collider_object(k)!=slab: continue
				sampled += 1
				if state.get_contact_local_normal(k).y<0.: inverted += 1
			var depth := 0.
			for corner in rig.rubber.lower:
				var point: Vector3 = state.transform*corner
				peak = maxf(peak,top-point.y)
				var tread: Vector3 = point-state.transform.basis.y*rig.rubber.pressed
				depth = maxf(depth,top-tread.y)
			visible = maxf(visible,depth)
			burst[foot] = burst.get(foot,0)+1 if depth>.003 else 0
			longest = maxi(longest,burst[foot])
	press(KEY_W,false)
	print("Delayed corner · contacts ",sampled," inverted ",inverted," free tread mm ",peak*1000.," loaded mm ",visible*1000.," burst ",longest)
	check(sampled>0 and inverted==0 and peak<.04,"No underside contact or deep dive")
	check(longest<6 and parts[0].global_basis.y.y>.95,"Loaded tread clears and walker stays upright")
