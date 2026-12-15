extends "res://tests/validate_wedged_workpiece.gd"

var tool: FasteningTool
var pad: Vector3

func run() -> void:
	f = preload("res://scenes/facility.tscn").instantiate()
	f.set("chassis_seed",42)
	root.add_child(f)
	current_scene = f
	while not f.get("world_ready"): await physics_frame
	actor = f.get_node("Otis")
	p = actor.placement
	s = f.get("scrap_supply")
	system = f.get("fastening")
	pad = s.industrial_delivery_hall.to_global(ScrapSupply.INDUSTRIAL_PAD)
	tool = f.get("bolt_tool")
	check(actor.equipment.pick_up(tool).ok,"Equip Uni-Bolt")
	tool.load_grade(1)
	print("CAP ",p.manipulation_capacity(), " gear ",p.carried_gear_kg(), " available ",p.available_capacity())
	actor.global_position = pad + Vector3(1.5,.03,.7)
	actor.set_physics_process(false)
	f.get_node("InteractionUI").set_physics_process(false)
	await frames(8)
	for side in ["left","right"]:
		await build(side)
	f.queue_free()
	await frames(3)
	print("RD-030B.5 articulated · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func plate(point: Vector3, axes: Basis) -> InteractableObject:
	var entry := s.catalog[s.catalog.find_custom(func(row): return row.recipe=="flat_plate_750mm")]
	var part := s.create_article(entry,s.next_id,Transform3D(axes,point))
	system.sync_body_transform(part)
	return part

func aim(point: Vector3, view: Vector3) -> void:
	actor.camera.global_transform = Transform3D(Basis.looking_at(-view,Vector3.BACK if absf(view.y)>.9 else Vector3.UP),point+view*1.1)

func use_at(point: Vector3, normal: Vector3, remove: bool) -> void:
	aim(point,normal)
	tool.removing = remove
	var message := tool.use(actor.camera,actor)
	print("Uni-Bolt ",message)
	check(message.begins_with("RECOVERED" if remove else "INSTALLED"),message)

func build(side: String) -> void:
	var recipe := "oem_leg_3_"+side
	var leg := s.dispense_oem(s.oem_catalog.find_custom(func(row): return row.recipe==recipe))
	check(is_instance_valid(leg),"Dispense "+recipe)
	if not leg: return
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	var foot := rig.joints.back() as InteractableObject
	await frames(1)
	aim(leg.global_position + Vector3.UP*.01,Vector3.BACK)
	check(p.begin_world(leg) and not p.is_supported_grab(),"Take cartridge "+p.last_grab_feedback)
	var base := plate(pad+Vector3(.64,.009,0.),Basis.IDENTITY)
	actor.camera.global_position.y += .14
	await frames(15)
	p.set_rotating(true)
	p.rotate_from_mouse(Vector2(18,0))
	await frames(6)
	p.set_rotating(false)
	actor.camera.global_position.x += .64
	await frames(36)
	actor.camera.global_position.y = base.global_position.y+.008
	await frames(35)
	print("Land ",side," ",leg.global_position-base.global_position," ",leg.global_basis)
	check(p.confirm(),"Release over plate "+p.last_grab_feedback)
	var hole := leg.to_global(Vector3(.0858,.03,.0858))
	use_at(hole,leg.global_basis.y,false)
	check(system.physics_root(leg)==system.physics_root(base),"Cartridge bolted")
	use_at(hole,leg.global_basis.y,true)
	var normal := foot.global_basis.y
	var sole: Vector3 = rig.datum.global_position
	var shoe := plate(sole + normal*.009,foot.global_basis)
	use_at(sole + foot.global_basis.z*.07,normal,false)
	check(system.physics_root(shoe)==foot,"Foot plate bolted")
	await frames(180)
	for body: InteractableObject in rig.joints+[shoe,leg]:
		var point: Vector3 = body.get_node("CollisionShape3D").global_position if body==shoe else system.active_shapes(body)[0].global_position
		for view in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD,Vector3.UP]:
			aim(point,view)
			if actor.target_hit().get("collider")==body: break
		var taken := p.begin_world(body)
		check(taken and p.is_supported_grab(),"Drag "+str(body)+" "+p.last_grab_feedback)
		if taken:
			check(absf(p._load_kg(p._grab)-114.57)<.02,"Combined mass")
			var start := body.global_position
			var heading := body.global_basis.get_rotation_quaternion()
			actor.camera.global_position.x -= .2
			p.set_rotating(true)
			for tick in 25:
				p.rotate_from_mouse(Vector2(7,0))
				await physics_frame
			var angle := heading.angle_to(body.global_basis.get_rotation_quaternion())
			print(body.name, " travel ", body.global_position-start, " turn ",rad_to_deg(angle))
			check(body.global_position.x < start.x-.035,"Lateral movement from "+str(body))
			check(not leg.freeze and not foot.freeze and not p._grab.freeze,"Joints stay live")
			check(angle>.005,"Turn from "+str(body))
			if body==leg:
				# Remove stock from another live island while dragging
				# the cartridge. Direct removal from MOVING is forbidden.
				var group := system.between(shoe,foot)
				check(group != null and system.remove(group.bolts.front()),"Detach shoe during cartridge grip")
				p.update_preview(1./60.)
				check(not p.is_active() and not foot.freeze and not shoe.freeze and not leg.freeze,
					"Topology change cancels drag and restores independent bodies")
			p.cancel()
			await frames(4)
	for part in [leg,base,shoe]: part.queue_free()
	await frames(5)
