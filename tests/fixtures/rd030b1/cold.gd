extends "res://tests/fixtures/rd030b/checkpoint.gd"
## Two processes share this fixture's dedicated slot. Reuse the actual
## administrative terminal driver and bolt comparison from RD-030B.
var checkpoint_path := "user://rd030b1-powered-idle.json"

var checkpoint_title := "RD-030B.1 powered checkpoint"

func run() -> void:
	if "--restore" in OS.get_cmdline_user_args():
		await resume_machine()
		if not failures:
			for suffix in ["",".bak"]:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint_path+suffix))
	else:
		var world := preload("res://scenes/facility.tscn").instantiate()
		world.world_save_path = checkpoint_path
		root.add_child(world)
		current_scene = world
		for tick in 120:
			await physics_frame
			if world.world_ready: break
		if check(world.world_ready,"Facility ready"): await walk_and_save(world)
	if current_scene != null: current_scene.queue_free()
	await process_frame
	await process_frame
	print(checkpoint_title+" · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func walk_and_save(world: Node) -> void:
	var kit := OemPlatform.assemble(world.scrap_supply,10)
	if not check(kit.ok,"Service biped "+kit.error): return
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	var vc: VehicleModule = machine.cluster
	var result: String = world.optics.pilot.start(vc)
	if not check(result.is_empty(),"Pilot service biped "+result): return
	for tick in 60: await physics_frame
	var start := vc.global_position
	var event := InputEventKey.new()
	event.physical_keycode = KEY_W
	event.pressed = true
	world.optics.route(event)
	for tick in 100: await physics_frame
	check((vc.global_position-start).dot(machine.forward)>.3,"Walk before checkpoint")
	# Exit during travel without first sending key-up.
	event = InputEventKey.new()
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	world.optics.route(event)
	await verify_idle(world,vc,"After exit")
	await publish(world)
	check(WorldPersistence.load_candidate(checkpoint_path).ok,"Reopen saved checkpoint")

func verify_idle(world: Node,vc: VehicleModule,phase: String) -> void:
	var pilot = world.optics.pilot
	check(not world.optics.active() and pilot.control==null and pilot.arm==null and pilot.held==null,phase+" clears pilot")
	check(pilot.move.is_zero_approx() and pilot.yaw==0 and not pilot.crouch and not pilot.boost and not pilot.jump,phase+" clears input")
	var machine: Dictionary = world.machines.describe(vc)
	check(machine.owner=="Idle" and machine.controlled and machine.roles.get(&"leg",[]).size()==2,phase+" autonomous authority")
	for tick in 90: await physics_frame
	var start := vc.global_position
	var cell: VehicleModule = machine.batteries[0]
	var charge := cell.charge_wh
	var optical_w := MachinePower.STANDBY_W
	for kind in OemCatalog.OPTICAL:
		for eye in machine.roles.get(kind,[]): optical_w += eye.power_w
	var minimum_up := 1.
	var supporting := 0
	var metered_w := 0.
	for tick in 180:
		await physics_frame
		minimum_up = minf(minimum_up,vc.global_basis.y.y)
		if world.robotics.balancing(vc): supporting += 1
		metered_w += world.vehicle_drive.configuration_cached(vc).power_w
	var watts := (charge-cell.charge_wh)*3600.*Engine.physics_ticks_per_second/180.
	var drift := start.distance_to(vc.global_position)
	print("%s · %d/180 active · %.4f minimum up · %.4f m drift · %.2f W (%.2f W standby and optics)" %
		[phase,supporting,minimum_up,drift,watts,optical_w])
	check(supporting>150 and minimum_up>.95,phase+" independently supported")
	check(drift<.08,phase+" stationary")
	check(watts>optical_w+1 and absf(watts-metered_w/180.)<.1,phase+" single metered balance debit")

func resume_machine() -> void:
	var original := WorldPersistence.load_candidate(checkpoint_path)
	if not check(original.ok,"Cold checkpoint "+original.get("error","")): return
	var digest := FileAccess.get_sha256(checkpoint_path)
	var menu := preload("res://scenes/main_menu.tscn").instantiate()
	menu.save_path = checkpoint_path
	root.add_child(menu)
	current_scene = menu
	for button in menu.find_children("*","Button",true,false):
		if button.text == "Continue saved world":
			button.pressed.emit()
			break
	for tick in 120:
		await physics_frame
		if current_scene!=null and current_scene!=menu and current_scene.world_ready: break
	var world := current_scene
	if not check(world!=null and world!=menu and world.world_ready,"Cold Continue"): return
	var vc: VehicleModule
	var links := 0
	for id in original.data.entities.records:
		var row: Dictionary = original.data.entities.records[id]
		if row.definition=="veh_cluster": vc = WorldEntities.resolve(world,id)
		if row.source=="link":
			var part: Node3D = WorldEntities.resolve(world,id)
			var pose: Transform3D = InventoryItem.parse_pose(row.pose)
			check(part and part.global_position.distance_to(pose.origin)<.01 and part.global_basis.get_rotation_quaternion().angle_to(pose.basis.get_rotation_quaternion())<.06,"Restored pose "+id)
			links += 1
	if not check(vc!=null and links==12,"VC and twelve arm and leg links restored"): return
	var cell: VehicleModule = world.machines.describe(vc).batteries[0]
	var charge: float = original.data.entities.records[WorldEntities.id_for(cell)].charge_wh
	check(absf(cell.charge_wh-charge)<.01,"Battery charge preserved")
	await verify_idle(world,vc,"Cold Continue")
	await publish(world)
	check(FileAccess.get_sha256(checkpoint_path+".bak")==digest,"Backup preserves initial generation")
	var second := WorldPersistence.load_candidate(checkpoint_path)
	if check(second.ok,"Read second generation"): compare_bolts(original.data,second.data)
	if not failures: await remove_control(world,vc)

func remove_control(world: Node,vc: VehicleModule) -> void:
	# After the cold re-save, unbolt and remove only the VC-1 during a step.
	# Losing the owner before the next tick must also restore sole friction.
	for tick in 2: await physics_frame
	var machine: Dictionary = world.machines.describe(vc)
	var soles := {}
	for leg in machine.roles[&"leg"]:
		var foot: RigidBody3D = leg.get_meta(&"oem_rig").joints.back()
		soles[foot] = foot.physics_material_override
	var reason: String = world.optics.pilot.start(vc)
	if not check(reason.is_empty(),"Re-enter after Continue "+reason): return
	var event := InputEventKey.new()
	event.physical_keycode = KEY_W
	event.pressed = true
	world.optics.route(event)
	for tick in 20: await physics_frame
	check(soles.keys().all(func(foot): return foot.physics_material_override!=soles[foot]),"Active tread during stride")
	var attachment: FastenerConnection = world.fastening.incident(vc).front()
	if not check(world.fastening.remove(attachment.bolts.front()),"Unbolt active controller"): return
	vc.queue_free()
	for tick in 6: await physics_frame
	check(not world.optics.active() and world.optics.pilot.move.is_zero_approx(),"Losing controller releases pilot")
	for foot in soles:
		check(foot.physics_material_override==soles[foot],"Restore passive foot friction")
	for leg in machine.roles[&"leg"]:
		check(leg.get_meta(&"oem_rig").targets.is_empty(),"Remove stale stride targets")
