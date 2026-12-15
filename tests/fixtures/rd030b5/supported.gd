extends "res://tests/validate_strength_upgrade.gd"

var location := Vector3.ZERO

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.get("world_ready"): await physics_frame
	supply = facility.get("scrap_supply")
	actor = facility.get_node("Otis")
	actor.chassis = AndroidChassis.new()
	location = facility.get_node("EngineeringTestHall").to_global(Vector3(2,0,5))
	actor.global_position = location + Vector3.BACK*1.4 + Vector3.UP*.03
	actor.set_physics_process(false)
	# Headless has no captured pointer. Suppress the UI focus-loss reset.
	facility.get_node("InteractionUI").set_physics_process(false)
	await frames(12)
	await drag_trial()
	await losing_support()
	await turn_trial(Vector2(1,0),Vector3.BACK)
	await turn_trial(Vector2(0,1),Vector3.BACK)
	await turn_trial(Vector2(0,1),Vector3.RIGHT)
	facility.queue_free()
	await frames(3)
	print("B.5 supported · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func block(kg: float, size: Vector3, view: Vector3) -> InteractableObject:
	var stock := supply.catalog[16].duplicate(true)
	stock.mass = kg
	var box := BoxShape3D.new()
	box.size = size
	stock.shapes = [[box, null, Transform3D.IDENTITY]]
	var obj := supply.create_article(stock,supply.next_id,Transform3D(Basis.IDENTITY,location+Vector3.UP*(size.y*.5+.01)))
	await frames(18)
	actor.camera.global_transform = Transform3D(Basis.looking_at(-view),obj.global_position+view*1.3)
	var p := actor.placement
	check(p.begin_world(obj) and p.is_supported_grab(),"Start supported "+p.last_grab_feedback)
	return obj

func drag_trial() -> void:
	var obj := await block(125., Vector3(.5,.34,.45), Vector3.BACK)
	var p := actor.placement
	var start := obj.global_position
	actor.camera.global_position += Vector3(.52,.25,-.32)
	await frames(55)
	var push := obj.global_position - start
	actor.camera.global_position.z += .62
	await frames(65)
	var pull := obj.global_position - start - push
	print("125 kg push ",push," pull ",pull)
	check(push.z<-.15 and push.x>.25 and pull.z>.3,"Push, lateral and pull")
	check(absf(push.y)<.015 and absf(pull.y)<.015 and not obj.freeze,"Fully supported despite upward aim")
	p.cancel()
	check(not p.is_active() and obj.state==InteractableObject.State.WORLD and not obj.freeze,"Cancel drag")
	obj.queue_free()
	await frames(2)

func turn_trial(axis: Vector2,view: Vector3) -> void:
	var obj := await block(100.,Vector3(.46,.24,.38),view)
	var p := actor.placement
	p.set_rotating(true)
	check(p.rotating and not obj.lock_rotation,"Rotation available")
	var start := obj.global_basis
	var peak := 0.
	var rise := 0.
	for i in 180:
		p.rotate_from_mouse(axis*12.)
		await physics_frame
		var angle := start.get_rotation_quaternion().angle_to(obj.global_basis.get_rotation_quaternion())
		peak = maxf(peak,angle)
		rise = maxf(rise,obj.global_position.y-location.y-.12)
		if axis.y==0 and i>=59 or peak>=deg_to_rad(87.): break
	print("100 kg view ",view," mouse ",axis," angle ",rad_to_deg(peak)," rise ",rise)
	check(peak>.4,"Deliberate turn")
	if axis.y!=0:
		check(rise>.04 and peak>=deg_to_rad(87.),"Tip about floor contact to upright")
		p.cancel()
		await frames(65)
		print("After settling ",obj.global_basis.y, " ", obj.angular_velocity)
		check(absf(obj.global_basis.y.y)<.05,"Settles on new face")
	p.cancel()
	obj.queue_free()
	await frames(3)

func losing_support() -> void:
	var platform := supply.create_article(supply.catalog[16],supply.next_id,Transform3D(Basis.IDENTITY,location+Vector3.UP*.55))
	platform.freeze = true
	location.y += .559
	var obj := await block(125.,Vector3(.4,.24,.3),Vector3.BACK)
	location.y -= .559
	var p := actor.placement
	var start := obj.global_position
	actor.camera.global_position.y += .45
	await frames(10)
	check(absf(obj.global_position.y-start.y)<.01,"Upward effort cannot float the block")
	platform.queue_free()
	await frames(15)
	check(obj.global_position.y<start.y-.15 and obj.linear_velocity.y<-.8,"Removing the support restores free fall")
	var before := obj.linear_velocity
	p.cancel()
	check(obj.linear_velocity.is_equal_approx(before) and not obj.freeze,"Cancel preserves fall velocity")
	obj.queue_free()
	await frames(3)
