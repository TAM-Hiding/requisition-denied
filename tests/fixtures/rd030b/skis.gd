extends "res://tests/fixtures/rd029/guided.gd"
## Inverted leg construction trial. Stage loose catalog parts at known mating
## faces. Use physical bolt rays, seam discovery and the precision grab path.
var graph: FasteningSystem
var legs: Array[VehicleModule] = []
var shoes: Array[Dictionary] = []

func stock(recipe: String, location: Vector3, axes := Basis.IDENTITY) -> InteractableObject:
	var supply: ScrapSupply = world.scrap_supply
	for row in supply.catalog + supply.vehicle_catalog + supply.oem_catalog:
		if row.recipe == recipe:
			var part := supply.create_article(row, supply.next_id, Transform3D(axes, location))
			part.lock_rotation = false
			graph.sync_body_transform(part)
			return part
	check(false, "Missing stock " + recipe)
	return null

func bolt(a: PhysicsBody3D, b: PhysicsBody3D, origin: Vector3) -> void:
	var round_item := graph.create_round(FasteningTool.GRADES[1])
	var issue := graph.install(round_item, origin, Vector3.DOWN, .12)
	check(issue.is_empty() and round_item.a == a and round_item.b == b,
		"Bolt %s to %s %s (%s to %s)" % [a.name, b.name, issue, round_item.a, round_item.b])

func invert(leg: VehicleModule, sole_y: float) -> void:
	var p := actor.placement
	var hip := leg.global_position
	actor.camera.global_transform = Transform3D(Basis.IDENTITY, hip + Vector3(0,.008,1.42))
	check(p.begin_world(leg), "Pick up cartridge " + p.last_grab_feedback)
	check(is_equal_approx(p.suspended_mass_kg(),world.machines.describe(leg).mass_kg), "Entire chain counts against lift capacity")
	if failures: return
	actor.camera.global_position.y = hip.y
	# Work from each measured orientation so changes in load response or
	# a clipped packet do not accumulate into a tilted foot.
	for packet in 60:
		var turn := -PI if packet == 0 else leg.global_basis.y.signed_angle_to(Vector3.DOWN,Vector3.RIGHT)
		if absf(turn) < .001: break
		p.set_rotating(true)
		var response := PrecisionPlacement.response_factor(p.suspended_mass_kg(), p.manipulation_capacity())
		p.rotate_from_mouse(Vector2(0,sin(clampf(turn,-.08,.08))/(p.rotation_sensitivity*response)))
		p.update_preview(1.0/60)
		await physics_frame
	p.set_rotating(false)
	# Leave 4 mm below the ski for release.
	actor.camera.global_position.y = center.y + sole_y - hip.y + .018 + .004
	for tick in 30:
		p.update_preview(1.0/60)
		await physics_frame
	check(p.confirm(), "Release ski assembly " + p.last_grab_feedback)
	check(leg.global_basis.y.dot(Vector3.DOWN) > .9999, "Complete half turn %s" % leg.global_transform)

func assemble_leg(side: int) -> void:
	var hip := center + Vector3(side*.19,1.14,0)
	var recipe := "oem_leg_2_left" if side < 0 else "oem_leg_2_right"
	var leg := stock(recipe, hip) as VehicleModule
	legs.append(leg)
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	var foot := rig.joints.back() as InteractableObject
	var sole: Vector3 = rig.datum.global_position
	var ski := stock("flat_bar_650mm", sole + Vector3.UP*.009, Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP))
	var loaded_mass := foot.mass + ski.mass
	bolt(ski, foot, sole + Vector3(0,.032,.07))
	if failures: return
	check(graph.physics_root(ski) == foot and graph.physics_root(leg) != foot, "Ski belongs to moving shoe")
	check(is_equal_approx(foot.mass, loaded_mass), "Ski increases foot mass")
	shoes.append({"foot":foot,"ski":ski,"offset":foot.global_transform.affine_inverse()*ski.global_transform})
	if failures: return
	await invert(leg,sole.y)
	print("LS-2 flipped ",leg.global_transform," ski ",ski.global_position-center)
	check(ski.global_position.y < center.y + .025 and ski.global_position.y > center.y + .006,
		"Ski below ankle just above floor")

func chassis() -> VehicleModule:
	var base := (legs[0].global_position + legs[1].global_position)*.5
	# The separate runners can settle at slightly different angles. Mate
	# against the uppermost flange before spanning the remaining gap.
	var axis := -(legs[0].global_basis.y+legs[1].global_basis.y).normalized()
	if axis.dot(legs[1].global_position-legs[0].global_position)>0: legs.reverse()
	var face := legs[0].global_basis
	var axes := Basis(face.x,-face.y,-face.z).orthonormalized()
	var raised := axes.y.dot(legs[0].global_position-base)
	var deck := stock("flat_plate_750mm", base+axes.y*(.009+raised),axes)
	for leg in legs:
		bolt(deck, leg, leg.global_position+Vector3(.062,.028,.062))
		if failures: return null
	var cart: WelderCart = world.welder
	var parked := cart.global_transform
	cart.freeze = true
	cart.global_position = center + Vector3(1.9,.01,1.5)
	cart.held = true
	for leg in legs:
		var edge := leg.to_global(Vector3(0,0,-.08))
		actor.camera.global_position = edge + Vector3(.10,-.38,.82)
		tool.route(action("tool_secondary_aim"),hud)
		tool.route(action("tool_primary"),hud)
		aim(edge-center)
		var joint := graph.between(leg,deck)
		check(tool.firing and joint != null and joint.welds.size()==1, "LF-01 on cartridge to deck " + tool.message)
		if failures: break
		for i in 15:
			aim(edge-center+Vector3.RIGHT*.02)
		var bead := lengths(joint)
		print("LS-2 cartridge weld mm ",bead)
		check(bead.x > 15. and bead.y < .1, "Deposit horizontal bead " + str(bead))
		tool.route(action("tool_primary",false),hud)
	tool.release()
	cart.global_transform = parked
	cart.freeze = false
	graph.sync_body_transform(cart)
	if failures: return null
	var top := deck.global_transform.translated_local(Vector3.UP*.009)
	var pack := stock("veh_battery_2", top*Vector3(-.085,.008,0),axes)
	bolt(pack,deck,pack.to_global(Vector3(-.174,.020,0)))
	var vc := stock("veh_cluster", top*Vector3(.242,.008,.073),axes)
	bolt(vc,deck,vc.to_global(Vector3(.108,.019,0)))
	var lens := stock("oem_stalk", top*Vector3(.249,0,-.118),axes) as VehicleModule
	bolt(lens,deck,lens.to_global(Vector3(.044,.022,-.044)))
	return lens

func operate(lens: VehicleModule) -> void:
	for tick in 120:
		await physics_frame
	var machine: Dictionary = world.machines.describe(lens)
	check(machine.controlled and machine.oem_powered and machine.roles.get(&"leg",[]).size() == 2, "Powered fabricated biped")
	check(lens.global_basis.y.y > .92 and lens.global_position.y > center.y+.90, "Stand under own power before walking")
	for shoe in shoes:
		check(shoe.ski in machine.members and shoe.foot in machine.roots, "Ski belongs to foot island and whole machine")
	var issue: String = world.robotics.act(lens,&"pilot_machine")
	check(issue.is_empty(), "Take optical control " + issue)
	if failures: return
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.pressed = true
	var start := lens.global_position
	check(world.machines.describe(lens).owner == "Remote pilot", "Remote takes sole control")
	print("Skis start ",start-center," up ",lens.global_basis.y," mass ",machine.mass_kg)
	check(world.optics.route(key), "Pilot forward input accepted")
	var supported := 0
	var lowest := 1.0
	for tick in 240:
		await physics_frame
		supported += int(world.robotics.gait.supported > 0)
		lowest = minf(lowest,lens.global_basis.y.y)
	key.pressed = false
	world.optics.route(key)
	world.optics.finish()
	var after: Dictionary = world.machines.describe(lens)
	var drain: float = machine.charge_wh-after.charge_wh
	print("Skis travel ",lens.global_position-start," lowest up ",lowest," support ticks ",supported," Wh used ",drain)
	check(lowest>.8 and supported>120, "Ground contact and balance through stride")
	check(drain>.2 and after.owner=="Idle", "Actuators draw power and release ownership")
	check(lens.global_basis.y.y > .8 and start.z - lens.global_position.z > .10, "Biped advances upright on structural skis")
	for unit in shoes:
		var expected: Transform3D = unit.foot.global_transform * unit.offset
		check(expected.origin.distance_to(unit.ski.global_position)<.002 and expected.basis.x.dot(unit.ski.global_basis.x)>.999,
			"Ski follows moving link under load")

	var save := WorldPersistence.capture(world)
	var error := WorldPersistence.validate(save.data) if save.ok else String(save.error)
	check(error.is_empty(), "Validate post-walk snapshot " + error)
	# Remove one temporary support after the trial. Retain the opposite
	# attachment and verify the machine loses only the detached stock.
	var removed := shoes[0]
	var fasteners := graph.between(removed.foot,removed.ski)
	check(fasteners != null and fasteners.bolts.size() == 1 and graph.remove(fasteners.bolts[0]), "Remove temporary ski")
	var split: Dictionary = world.machines.describe(lens)
	check(removed.ski not in split.members and removed.foot in split.members and shoes[1].ski in split.members and
		is_equal_approx(split.mass_kg+removed.ski.mass,after.mass_kg), "Recompute membership and mass after removal")

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready:
		await physics_frame
	center = world.get_node("EngineeringTestHall").to_global(Vector3(2,0,5))
	graph = world.fastening
	actor = world.get_node("Otis")
	tool = world.fusion
	hud = TestHUD.new()
	root.add_child(hud)
	for label in [hud.prompt,hud.tool_readout,hud.help]:
		hud.add_child(label)
	world.get_node("InteractionUI").set_physics_process(false)
	actor.set_physics_process(false)
	actor.placement.set_physics_process(false)
	await assemble_leg(-1)
	if not failures: await assemble_leg(1)
	for tick in 120: await physics_frame
	if not failures:
		var lens := chassis()
		if not failures: await operate(lens)
	hud.queue_free()
	world.queue_free()
	for tick in 3: await physics_frame
	print("RD-030B skis %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
