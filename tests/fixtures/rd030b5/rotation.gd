extends "res://tests/validate_placement_alignment.gd"

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.load_approved_layout = false
	root.add_child(world)
	current_scene = world
	actor = world.get_node("Otis")
	p = actor.placement
	ui = world.get_node("InteractionUI")
	await frames(5)
	actor.set_physics_process(false)
	p.set_physics_process(false)
	for recipe in ["angle_iron_320mm","square_tube_400mm","triangular_gusset_240mm","rectangular_gusset_320mm","flat_plate_280mm"]:
		await face_trial(recipe,recipe,true)
	await face_trial("vertical-angle", "angle_iron_320mm", true, true)
	await face_trial("vertical-tube", "square_tube_400mm", true, true)
	await near_contact()
	await partner_slide()
	print("RD-030B.5 mating · %d checks, %d failures" % [checks,failed])
	world.queue_free()
	await frames(3)
	quit(int(failed>0))

func near_contact() -> void:
	var at := Vector3(0.3,1.55,16.5)
	support = stock("flat_plate_750mm",Transform3D(Basis.IDENTITY,at))
	support.freeze = true
	var part := stock("flat_plate_280mm",Transform3D(Basis.IDENTITY,at+Vector3.UP*.0185))
	set_eye(at+Vector3(0,.14,1.),part.global_position)
	check(p.begin_world(part),"Grip plate near deck")
	p.pin_workpiece()
	p.set_rotating(true)
	p._pending_turns.append(Quaternion(Vector3.RIGHT,.03))
	p.update_preview(1./60)
	print("Tilt from plane ",rad_to_deg(part.global_basis.y.angle_to(Vector3.UP))," height ",part.global_position.y-at.y)
	check(part.global_basis.y.angle_to(Vector3.UP)>.02 and p.valid,"Tilt near contact")
	p.cancel()
	part.queue_free()
	support.queue_free()
	await frames(2)

func partner_slide() -> void:
	# Isolate the swept link: only the second island reaches the plate.
	var at := Vector3(0.3,1.55,16.5)
	support = stock("flat_plate_750mm",Transform3D(Basis.IDENTITY,at))
	var root_part := stock("flat_plate_280mm",Transform3D(Basis.IDENTITY,at+Vector3.UP*.5))
	var foot := stock("flat_plate_280mm",Transform3D(Basis.IDENTITY,at+Vector3.UP*.04))
	for body in [support, root_part, foot]:
		body.freeze = true
		world.fastening.sync_body_transform(body)
	var c := PlacementClearance.new()
	check(c.configure(root_part,[foot]),"Register both rigid islands")
	var start := root_part.global_transform
	var finish := c.slide(start,Vector3(.12,-.12,0))
	var travel := finish.origin-start.origin
	print("Partner slide ", travel)
	check(travel.x > .10 and travel.y > -.025 and travel.y < -.005 and c.release_clear(finish),
		"Foot stops on plate while the whole mechanism slides along it")
	for body in [support, root_part, foot]:
		body.queue_free()
	await frames(2)
