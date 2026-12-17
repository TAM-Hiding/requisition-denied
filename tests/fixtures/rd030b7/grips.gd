extends "res://tests/fixtures/shop_build/collection.gd"
## Distinct live cargo carried with a real two-arm wheel machine. The shop
## fixture's specimen() stages stock at each jaw. Pilot inputs do all work.
func run() -> void:
	var f := preload("res://scenes/facility.tscn").instantiate()
	f.chassis_seed = int(OS.get_environment("TRIAL"))
	root.add_child(f)
	current_scene = f
	while not f.world_ready: await physics_frame
	for i in 12: await physics_frame
	var kit := Collection.new().order_design(f.scrap_supply,0)
	check(kit.ok,"Build Mantis")
	if kit.ok:
		for i in 120: await physics_frame
		await carry(f,kit.parts[15])
	f.queue_free()
	await process_frame
	print("B.7 grips · %d checks · %d failures"%[checks,failures])
	quit(int(failures>0))

func carry(f: Node,vc: VehicleModule) -> void:
	var view: OemOptics = f.optics
	var pilot := view.pilot
	check(pilot.start(vc).is_empty(),"Pilot Mantis")
	preload("res://tests/fixtures/rd030b71/engineering.gd").enter(view)
	if not view.active(): return
	var arms: Array[VehicleModule] = []
	var cargo: Array[InteractableObject] = []
	for i in 2:
		var palm: Marker3D = pilot.arm.get_meta(&"oem_rig").datum
		arms.append(pilot.arm)
		cargo.append(specimen(f,palm.global_transform.translated_local(Vector3.UP*.068)))
		key(view,KEY_G)
		key(view,KEY_G,false)
		await physics_frame
		check(pilot.held==cargo[i],"Grasp %d"%i)
		key(view,KEY_TAB)
		check(pilot.grips[arms[i]].held==cargo[i],"Deselect without dropping %d"%i)
	key(view,KEY_C)
	key(view,KEY_J)
	for i in 6: await physics_frame
	key(view,KEY_TAB)
	key(view,KEY_J,false)
	check(arms[1].get_meta(&"oem_rig").targets.is_empty(),"A jog does not transfer on Tab")
	var config: Dictionary = f.machines.describe(vc)
	check(config.oem_demand >= arms[0].power_w + arms[1].power_w,"Both grips billed to one bank")
	var start := [cargo[0].global_position,cargo[1].global_position]
	key(view,KEY_W)
	for i in 75: await physics_frame
	key(view,KEY_W,false)
	key(view,KEY_C)
	print("Drive · ",config.oem_demand," W · ",pilot.readout())
	for i in 2:
		var state = pilot.grips[arms[i]]
		check(state.held==cargo[i] and not cargo[i].freeze,"Independent mobile hold %d"%i)
		check(state.load_n>0 and state.load_n<=state.limit_n+.001,"Bounded reaction %d"%i)
		check(config.forward.dot(cargo[i].global_position-start[i])>.08,"Cargo %d follows drive"%i)
	var snap := WorldPersistence.capture(f)
	check(snap.ok and WorldPersistence.validate(snap.data).is_empty(),"Grips do not serialize fake attachments")
	check(pilot.held==cargo[1],"Checkpoint keeps live hold")
	key(view,KEY_G)
	check(pilot.held==null and pilot.grips[arms[0]].held==cargo[0],"Release selected grip only")
	cargo[1].queue_free()
	await physics_frame
	var tip: Marker3D = pilot.arm.get_meta(&"oem_rig").datum
	cargo[1] = specimen(f,tip.global_transform.translated_local(Vector3.UP*.068))
	key(view,KEY_G)
	await physics_frame
	check(pilot.held==cargo[1],"Regrasp active cargo")
	var original := arms[1].definition
	arms[1].definition = original.duplicate()
	arms[1].definition.condition = "Broken"
	await physics_frame
	check(pilot.arm==arms[0] and pilot.held==cargo[0] and not pilot.grips.has(arms[1]),"Failed arm alone loses grip")
	arms[1].definition = original
	await physics_frame
	check(pilot.grips.has(arms[1]) and not pilot.grips[arms[1]].held,"No phantom grip on repair")
	var shift_g := InputEventKey.new()
	shift_g.keycode = KEY_G
	shift_g.shift_pressed = true
	shift_g.pressed = true
	view.route(shift_g)
	check(pilot.held==null and not pilot.working(arms[1]),"Explicit all-release")
	for item in cargo: item.queue_free()
	for i in 20: await physics_frame
	var palm: Marker3D = pilot.arm.get_meta(&"oem_rig").datum
	var lost := specimen(f,palm.global_transform.translated_local(Vector3.UP*.068))
	key(view,KEY_G)
	await physics_frame
	check(pilot.held==lost,"Grip before deletion")
	lost.queue_free()
	for i in 3: await physics_frame
	check(not pilot.held and not pilot.working(),"Deleted target clears grip")
	await limits(f,view)
	for i in 3: await physics_frame
	# Leave optics powered, restrict the bank to 5% of one cartridge.
	var watts := []
	var optics_w: float = config.oem_demand-arms[0].power_w-arms[1].power_w
	for cell in config.batteries:
		watts.append(cell.power_w)
		cell.power_w = (MachinePower.STANDBY_W+optics_w+.05*pilot.arm.power_w)/config.batteries.size()
	var excessive := specimen(f,palm.global_transform.translated_local(Vector3.UP*.068))
	key(view,KEY_G)
	await physics_frame
	var weak = pilot.grips[pilot.arm]
	check(weak.held==excessive and is_equal_approx(weak.power_w,.05*pilot.arm.power_w),"Shared bank limits grip power · "+pilot.readout())
	var bounded := true
	for i in 35:
		await physics_frame
		if not pilot.held: break
		bounded = bounded and weak.load_n<=.05*pilot.arm.rated_capacity_kg*9.81+.001
	check(bounded and pilot.status=="Grip slipped" and not pilot.held and view.active(),"Overload slips with optics live · "+pilot.status)
	for i in config.batteries.size(): config.batteries[i].power_w = watts[i]
	excessive.queue_free()
	key(view,KEY_J)
	for i in 145: await physics_frame
	key(view,KEY_J,false)
	var rig: Dictionary = pilot.arm.get_meta(&"oem_rig")
	check(is_equal_approx(rig.targets[0],OemLimbs.limits(pilot.arm.stage,true,0).x) and pilot.status.ends_with("limit"),"Jog stops at actual travel limit")
	var stock := specimen(f,palm.global_transform.translated_local(Vector3.UP*.068))
	key(view,KEY_G)
	await physics_frame
	check(pilot.held == stock,"Grip before power loss")
	for cell in config.batteries: cell.charge_wh=0.
	for i in 3: await physics_frame
	check(not view.active() and pilot.grips.is_empty() and not pilot.arm and not pilot.held,"Power loss clears all transient state")

func limits(f: Node,view: OemOptics) -> void:
	# Aim rays at known real test surfaces. The wrist stays in the solver.
	var pilot := view.pilot
	view.set_physics_process(false)
	key(view,KEY_F)
	for off_plane in [false,true]:
		var part := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3.ONE*.06
		shape.shape = box
		part.add_child(shape)
		f.add_child(part)
		var direction := pilot.arm.global_basis.y if off_plane else pilot.arm.global_basis.z
		part.global_position = pilot.arm.to_global(OemLimbs.anchor(pilot.arm.stage,true,0).origin) + direction*1.4
		f.fastening.sync_body_transform(part)
		view.camera.global_position = part.global_position + pilot.arm.global_basis.x*.15 + pilot.arm.global_basis.z*.3
		view.camera.look_at(part.global_position)
		key(view,KEY_G)
		await physics_frame
		check(not pilot.held and pilot.status.begins_with("Out of plane" if off_plane else "Out of reach"),"Reject unreachable target · "+pilot.status)
		part.queue_free()
		await physics_frame
	# Camera sees the back plate, the jaw faces a different surface first.
	var palm: Marker3D = pilot.arm.get_meta(&"oem_rig").datum
	var surfaces: Array[StaticBody3D] = []
	for distance in [.010,.023]:
		var part := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(.065,.004,.045)
		shape.shape = box
		part.add_child(shape)
		f.add_child(part)
		part.global_transform = palm.global_transform.translated_local(Vector3.UP*distance)
		f.fastening.sync_body_transform(part)
		surfaces.append(part)
	view.camera.global_position = palm.global_position+palm.global_basis.y*.15
	view.camera.look_at(surfaces[1].global_position,palm.global_basis.z)
	key(view,KEY_G)
	await physics_frame
	check(pilot.grips[pilot.arm]._aim_body==surfaces[1] and not pilot.held,"Occluded jaw cannot grasp visible plate · "+pilot.status)
	key(view,KEY_G)
	for part in surfaces: part.queue_free()
	view.set_physics_process(true)
	key(view,KEY_F)
	await physics_frame
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(.6,.008,.6)
	collider.shape = slab
	wall.add_child(collider)
	f.add_child(wall)
	wall.global_transform = palm.global_transform.translated_local(Vector3.UP*.018)
	f.fastening.sync_body_transform(wall)
	key(view,KEY_G)
	await physics_frame
	check(not pilot.held and pilot.status=="No edge for jaw","Broad fixed surface offers no jaw purchase · "+pilot.status)
	wall.queue_free()
