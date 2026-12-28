extends "res://tests/fixtures/rd030b75/pedestal.gd"
## The same N workpiece, real fasteners and operator actions on the Sprint kit.
## Both orientations use the production jig assembler with catalog substitutions.
func trial() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await wait_ticks(12)
	var source: ScrapSupply = world.scrap_supply
	var plan := Bay.layout(source)
	var stock := {}
	for article in source.oem_catalog + source.vehicle_catalog:
		stock[article.recipe] = article
	plan[1].entry = stock.oem_leg_lw2h_left
	plan[3].entry = stock.oem_leg_lw2h_right
	plan[5].entry = stock.battery_sprint
	if reverse_hand:
		for i in 10:
			plan[i].pose = plan[i].pose.rotated(Vector3.UP,.14)
		for index in [15,Bay.GUN]: plan[index].pose.origin.x *= -1.
		plan[15].bolt.x *= -1.
	var kit := OemPlatform.assemble_plan(source,plan,Bay.bounds(),[PI/2,-PI/2])
	check(kit.ok,"Sprint order "+kit.error)
	if kit.ok:
		parts.assign(kit.parts)
		Bay.mark(parts[Bay.PANEL],0)
		Bay.mark(parts[Bay.BRACKET],1)
		var machine: Dictionary = world.machines.describe(parts[0])
		check(parts[5] in machine.batteries and parts[1] in machine.roles.leg and parts[3] in machine.roles.leg,"Connected Sprint kit")
		check(machine.available_w==7000. and is_equal_approx(machine.mass_kg,137.65),"Installed Sprint supply and machine mass")
		print("Sprint N ",machine.mass_kg," kg · ",machine.available_w," W · ",parts[1].definition.display_name," + ",parts[3].definition.display_name)
		await work()
		tap(KEY_ESCAPE)
	await preload("res://tests/fixtures/rd030x/retire.gd").unload(self, world)

func approach(to: float) -> void:
	# The heavier machine turns past center from the angled start.
	if reverse_hand and to>1.:
		press(KEY_LEFT,true)
		await wait_ticks(6)
		press(KEY_LEFT,false)
		await wait_ticks(45)
	await super.approach(to)
	for index in [1,3]:
		var rig: Dictionary = parts[index].get_meta(&"oem_rig")
		check(optic.precision_walk and rig.family=="LW-2H" and rig.get("precision_walk",false) and rig.joints[1].rate==3.4,"Sprint downshift on leg %d" % index)

func frame_tool() -> void:
	await super.frame_tool()
	var args := OS.get_cmdline_user_args()
	if "chase" in args and not "mate" in args:
		# Lower the shoulder view to see below the loose angle's lip.
		var orbit := InputEventMouseMotion.new()
		orbit.relative = Vector2(0,-.10)/optic.actor.mouse_sensitivity
		orbit.screen_relative = orbit.relative
		root.push_input(orbit,true)
		await wait_ticks(30)
