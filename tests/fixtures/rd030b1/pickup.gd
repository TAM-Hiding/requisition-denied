extends "res://tests/fixtures/rd030b/skis.gd"
## Cast the actual Otis aim ray. The touched article need not be the
## cartridge or even the rigid solver carrying the visible surface.
func aim_member(item: InteractableObject, point: Vector3) -> bool:
	for axis in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
		actor.camera.global_transform = Transform3D(Basis.looking_at(-axis),point+axis*1.2)
		if actor.target_hit().get("collider") == item: return true
	return false

func exercise(row: Dictionary) -> void:
	var limb := stock(row.recipe,center)
	var chain: Array = [limb]+limb.get_meta(&"oem_rig").joints
	var p := actor.placement
	var hits := 0
	for body: InteractableObject in chain:
		graph.sync_body_transform(body)
	for body: InteractableObject in chain:
		var label := "%s / %s" % [row.recipe,body.name]
		var shape := graph.active_shapes(body).front() as CollisionShape3D
		if not aim_member(body,shape.global_position):
			check(false,"Aim "+label)
			continue
		var start := body.global_transform
		var offset := start.affine_inverse()*limb.global_transform
		var grabbed := p.begin_world(body)
		check(grabbed,label+" "+p.last_grab_feedback)
		if not grabbed: continue
		hits += 1
		check(is_equal_approx(p.suspended_mass_kg(),row.mass),label+" entire chain mass "+p.last_grab_feedback)
		check(p._clearance.collider.get_parent() == body,label+" primary shape on touched island")
		actor.camera.global_position.y += .15
		p.set_rotating(true)
		p.rotate_from_mouse(Vector2(5,10))
		p.update_preview(1.0/60)
		p.set_rotating(false)
		check(start.origin.distance_to(body.global_position)>.001 and start.basis.x.distance_to(body.global_basis.x)>.0001,label+" rotate and move")
		check(limb.global_transform.is_equal_approx(body.global_transform*offset),label+" preserve hinge transform")
		check(p.confirm(),label+" confirm release")
		for member in chain:
			check(not member.freeze and member.collision_layer!=0,label+" restore collision")
			graph.sync_body_transform(member)
	print(row.recipe," picked ",hits,"/",chain.size()," · ",row.mass," kg")
	limb.queue_free()
	await physics_frame

func stock_trial(overweight: bool) -> void:
	var limb := stock("oem_leg_3_right" if overweight else "oem_leg_2_right",
		center+Vector3.DOWN*1.999 if overweight else center)
	var rig: Dictionary = limb.get_meta(&"oem_rig")
	var foot: InteractableObject = rig.joints.back()
	for joint in rig.joints:
		graph.sync_body_transform(joint)
	var sole: Vector3 = rig.datum.global_position
	var bar := stock("flat_plate_750mm" if overweight else "flat_bar_650mm",
		sole+Vector3.UP*.009,Basis.IDENTITY if overweight else Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP))
	var kg := bar.mass + (69. if overweight else 20.)
	bolt(bar,foot,sole+Vector3(0,.032,.07))
	if graph.physics_root(bar)!=foot: return
	var p := actor.placement
	var target := rig.joints.front() as InteractableObject if overweight else bar
	check(aim_member(target,graph.active_shapes(target)[0].global_position),"Aim at attached stock or load-bearing link")
	check(p.begin_world(target),"Take connected load "+p.last_grab_feedback)
	print("Stock trial · ",p.last_grab_feedback)
	if not p.is_grabbing(): return
	check(is_equal_approx(world.machines.describe(target).mass_kg,kg),"Combined mass includes foot stock once")
	check(p.is_supported_grab()==overweight,"Heavy build stays on floor")
	if overweight:
		check(not foot.freeze and not target.freeze and p.suspended_mass_kg()==0,"Drag retains live joints")
		var start := target.global_position
		actor.camera.global_position.z += .18
		for tick in 10:
			p.update_preview(1./60)
			await physics_frame
		check(target.global_position.z > start.z+.001,"Horizontal drag responds to movement")
		check(target.global_position.y < start.y+.03,"No vertical lift")
		actor.chassis.set_contribution(&"reduced_grip",{AndroidChassis.Attribute.MANIPULATION_NEWTONS:-850.})
		p.update_preview(1./60)
		check(not p.is_grabbing(),"Reduced floor capacity releases the entire load")
		actor.chassis.set_contribution(&"reduced_grip",{})
	else:
		check(is_equal_approx(p.suspended_mass_kg(),kg),"Lift whole ski assembly from flat bar")
		var obstacle := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(.01,.04,.12)
		shape.shape = box
		obstacle.add_child(shape)
		world.add_child(obstacle)
		obstacle.global_position = limb.global_position+Vector3(.20,.025,0)
		graph.sync_body_transform(obstacle)
		var pose := foot.global_transform
		var motion := Vector3.RIGHT*.4
		check(p._clearance.clear(pose.translated(motion)),"Clear far side of thin barrier")
		var clipped := p._clearance.slide(pose,motion)
		var travel := clipped.origin.x-pose.origin.x
		check(travel>.05 and travel<.13,"Partner cartridge sweep clips displacement %.3f m" % travel)
		obstacle.global_position = limb.global_position+Vector3.UP*.025
		graph.sync_body_transform(obstacle)
		check(not p.confirm() and p.is_grabbing(),"Release blocked by obstacle at distant partner")
		obstacle.free()
		check(p.confirm(),"Release after clearance")
	check(not target.assembly_root().freeze and not limb.freeze and not foot.freeze,"All solvers released")
	check(graph.remove(graph.between(bar,foot).bolts.front()),"Remove stock")
	limb.queue_free()
	bar.queue_free()
	await physics_frame

func owner_checks() -> void:
	var limb := stock("oem_leg_radial",center)
	var clearance := PlacementClearance.new()
	var shapes := graph.active_shapes(limb)
	shapes[0].disabled = true
	check(clearance.configure(limb) and clearance.collider == shapes[1],"Skip disabled named collider")
	shapes[1].disabled = true
	check(not clearance.configure(limb),"Refuse empty collision geometry")
	shapes[1].shape = ConcavePolygonShape3D.new()
	shapes[1].disabled = false
	check(not clearance.configure(limb),"Refuse unsupported collision geometry")
	limb.queue_free()
	await physics_frame

func resting(recipe: String) -> void:
	var leg := stock(recipe,center + Vector3.DOWN*1.83,Basis(Vector3.BACK,PI*.5))
	for tick in 90: await physics_frame
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	var part := rig.joints.front() as InteractableObject
	var p := actor.placement
	check(aim_member(part,graph.active_shapes(part)[0].global_position),"Aim resting "+recipe)
	if not p.begin_world(part):
		check(false,"Floor pickup "+recipe+" "+p.last_grab_feedback)
	else:
		check(not p.is_supported_grab(),"Resting LD-3 within carry limit")
		var start := leg.global_position
		actor.camera.global_position.y += .35
		for tick in 30:
			p.update_preview(1./60)
			await physics_frame
		var rise := leg.global_position.y-start.y
		print(recipe," resting pickup rose ",rise," m")
		check(rise>.15,"Lift from floor by link "+recipe)
		check(p.confirm(),"Release after floor lift "+recipe)
	leg.queue_free()
	await physics_frame

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	graph = world.fastening
	actor = world.get_node("Otis")
	actor.chassis = AndroidChassis.new()
	actor.set_physics_process(false)
	actor.placement.set_physics_process(false)
	center = world.get_node("EngineeringTestHall").to_global(Vector3(2,2,5))
	for row in OemLimbs.entries():
		await exercise(row)
	await owner_checks()
	await resting("oem_leg_3_left")
	await resting("oem_leg_3_right")
	await stock_trial(false)
	await stock_trial(true)
	world.queue_free()
	for tick in 3: await physics_frame
	OS.delay_msec(100)
	await process_frame
	print("RD-030B.1 pickup · %d checks, %d failures" % [checks, failures])
	quit(int(failures>0))
