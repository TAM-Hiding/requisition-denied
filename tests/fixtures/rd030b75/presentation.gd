extends "res://tests/fixtures/rd030b74/draw.gd"
## Use the same mounted articles and physics clock in both views.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.enter_at_hall = true
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await wait_ticks(15)
	var actor: OtisController = world.get_node("Otis")
	actor.locomotion.free()
	actor.locomotion = TestInput.new()
	actor.add_child(actor.locomotion)
	eq = actor.equipment
	shop = eq.workshop
	rig = eq.rig()
	check(shop.wear(world.equipment_bench.packed_belt,true).is_empty(),"Wear loaded belt")
	await wait_ticks(5)
	for exterior in [false,true]:
		if exterior: tap(KEY_C)
		await wait_ticks(5)
		check(actor.camera.is_current()!=exterior,"Change camera")
		for key in [KEY_2,KEY_3,KEY_4]:
			var mount := shop.find_attachment(shop.bindings[key-KEY_0])
			var tool := mount.quick_draw_item()
			tap(key)
			var distance := 0.
			var rotation := 0.
			var prev := Transform3D.IDENTITY
			var samples := 0
			for i in 57:
				await physics_frame
				if i<19 or not tool.visible: continue
				var pose := actor.camera.global_transform.affine_inverse()*tool.global_transform
				if samples:
					distance += pose.origin.distance_to(prev.origin)
					rotation += prev.basis.get_rotation_quaternion().angle_to(pose.basis.get_rotation_quaternion())
				prev = pose
				samples += 1
			print("DRAW ",key-KEY_0," exterior ",exterior," travel mm ",distance*1000.," swept degrees ",rad_to_deg(rotation)," samples ",samples)
			check(samples>25 and eq.held_item()==tool and not eq.holster.active(),"Visible draw with unchanged ready tick")
			tap(KEY_1)
			await wait_ticks(58)
			check(mount.storage.contains(tool) and not eq.holster.active(),"Returned to live slot")
	world.queue_free()
	await process_frame
	print("Presentation · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))
