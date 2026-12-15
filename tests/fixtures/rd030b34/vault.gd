extends "res://tests/fixtures/rd030b2/ledge.gd"

func run() -> void:
	if OS.has_environment("RD_CAPTURE"): RenderingServer.render_loop_enabled = false
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.get("world_ready"): await physics_frame
	configure_actor()
	var hall := world.get_node("EngineeringTestHall") as Node3D
	await fabricated(hall.to_global(Vector3(2,0,5)))
	var approach := hall.to_global(Vector3(5.75,.03,12.85))
	await reset(approach)
	actor.rotation.y = -PI/2
	check(movement.try_climb(),"Side approach over bottom stair guard")
	await frames(65)
	check(actor.is_on_floor() and actor.global_position.x > approach.x+.8,"Stair ramp supports landing")
	var lip := hall.to_global(Vector3(0,3.35,19))
	await reset(lip + Vector3(0,.03,.5))
	check(movement.ledge_candidate().is_empty(),"No vault into the void")
	var deck := shelf(lip + Vector3(0,-.06,-.7),Vector3(2,.12,1.38))
	await frames(2)
	var roof := shelf(lip + Vector3(0,2.65,0),Vector3(2,.1,2))
	await frames(2)
	check(movement.ledge_candidate().is_empty(),"Blocked overhead")
	roof.queue_free()
	await frames(2)
	var start := lip + Vector3(0,.03,-.52)
	await reset(start)
	actor.rotation.y = PI
	actor.view_camera.third_person = true
	actor.view_camera.restore_view()
	check(movement.try_climb(),"Approach from level staging")
	await frames(65)
	check(actor.is_on_floor() and actor.global_position.z>lip.z+.35,"Landing from staging")
	deck.queue_free()
	await frames(2)
	actor.global_position = lip + Vector3(.55,-.78,-.46)
	actor.velocity = Vector3.ZERO
	var target := lip + Vector3(.55,1.1,0)
	check(actor.physical_grip.begin(movement.ray(target-Vector3.BACK*.5,target)),"Hang outside")
	await frames(32)
	Input.action_press("locomotion_sprint")
	Input.action_press("move_right")
	await frames(60)
	release_actions()
	await frames(24)
	check(actor.physical_grip.active and actor.global_position.x < .48,"Traverse before vault")
	var obstruction := shelf(lip + Vector3(0,2.5,.48),Vector3(2,.1,.5))
	await frames(2)
	jump_event()
	await frames(3)
	check(not movement.climbing and actor.physical_grip.active,"Blocked vault retains grip")
	obstruction.queue_free()
	await frames(2)
	jump_event()
	await frames(3)
	check(movement.climbing,"Space starts vault")
	var high := 0.
	for i in 65:
		await physics_frame
		high = maxf(high, actor.global_position.y - lip.y)
		if i == 24 and OS.has_environment("RD_CAPTURE"):
			var cam := Camera3D.new()
			world.add_child(cam)
			cam.global_position = lip + Vector3(3.3,2.3,-.86)
			cam.look_at(lip + Vector3.UP*1.65)
			cam.current = true
			actor.get_node("ICF01_Wayfarer").visible = true
			cam.cull_mask = actor.view_camera.cull_mask
			cam.fov = 48
			cam.reset_physics_interpolation()
			var rig := actor.get_node("ICF01_Wayfarer")
			rig.process_mode = Node.PROCESS_MODE_DISABLED
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_webp("res://docs/rd030b34/vault.webp",true,.94)
			rig.process_mode = Node.PROCESS_MODE_INHERIT
			actor.view_camera.make_current()
			cam.queue_free()
			RenderingServer.render_loop_enabled = false
	check(high>1.13 and actor.is_on_floor() and actor.global_position.z>lip.z+.35,"Clears top and lands on actual mezzanine")
	print("Vault rise ",high," final ",actor.global_position-lip)
	world.queue_free()
	await frames(3)
	print("Rail vault · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func fabricated(at: Vector3) -> void:
	var graph: FasteningSystem = world.get("fastening")
	var supply: ScrapSupply = world.get("scrap_supply")
	var center := at + Vector3.UP * 1.94
	var post := shelf(center + Vector3(.54,-.97,0),Vector3(.10,1.85,.09))
	var landing := shelf(at + Vector3(0,.79,-.55),Vector3(1.4,.10,.90))
	await frames(2)
	var tube: InteractableObject
	for entry in supply.catalog:
		if entry.recipe == "square_tube_1250mm":
			tube = supply.create_article(entry,supply.next_id,Transform3D(Basis.IDENTITY,center))
	graph.sync_body_transform(tube)
	var issue := graph.install(graph.create_round(FasteningTool.GRADES[1]),center + Vector3(.54,-.02,0),Vector3.DOWN,.09)
	check(issue.is_empty(),"Bolt rail onto post " + issue)
	if not issue.is_empty(): return
	await reset(at + Vector3(0,.03,.43))
	actor.global_position.y += .10
	actor.camera.look_at(center)
	var hit := actor.target_hit(false)
	check(hit.get("collider")==tube and actor.physical_grip.begin(hit),"Grip bolted tube")
	await frames(12)
	Input.action_press("locomotion_sprint")
	Input.action_press("move_left")
	await frames(32)
	release_actions()
	await frames(18)
	check(actor.physical_grip.active and actor.physical_grip.anchor().x < center.x-.08,"Traverse bolted tube")
	var backstop := shelf(at + Vector3(0,1,.63),Vector3(2,2,.06))
	await frames(2)
	check(movement.ledge_candidate().is_empty(),"No pull-up through a blocked backswing")
	backstop.queue_free()
	await frames(2)
	jump_event()
	await frames(3)
	check(movement.climbing,"Climb from fabricated rail")
	await frames(72)
	check(actor.is_on_floor() and actor.global_position.z < at.z-.35,"Land behind bolted rail")
	actor.physical_grip.release()
	actor.camera.rotation = Vector3.ZERO
	graph.remove(graph.incident(tube)[0].bolts[0])
	tube.queue_free()
	post.queue_free()
	landing.queue_free()
	await frames(3)
