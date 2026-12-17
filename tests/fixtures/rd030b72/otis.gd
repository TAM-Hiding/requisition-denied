extends "res://tests/fixtures/rd030b/gait.gd"
var actor: OtisController
var rig: WayfarerRig
var camera: Camera3D

func stats(part: Node3D) -> void:
	var surfaces := 0
	var triangles := 0
	for m: MeshInstance3D in part.find_children("*","MeshInstance3D",true,false):
		if not m.mesh: continue
		surfaces += m.mesh.get_surface_count()
		triangles += m.mesh.get_faces().size()/3
	print(part.name," surfaces=",surfaces," triangles=",triangles)

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	actor = world.get_node("Otis")
	rig = actor.view_camera.rig
	camera = world.optics.camera
	var bench: WorkshopEquipmentBench = world.equipment_bench
	var shop := actor.equipment.workshop
	check(shop.wear(bench.packed_belt,true).is_empty(),"Wear belt")
	var kit := OemPlatform.assemble(world.scrap_supply,12)
	check(kit.ok,kit.error)
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	for i in 72: await physics_frame
	for part in [rig.satchel_visual,rig.thigh_visual,rig.belt_visual]: stats(part)
	# Stage one fall just ahead of an ordinary stock walking machine.
	var forward: Vector3 = machine.forward.slide(Vector3.UP).normalized()
	actor.global_position = machine.cluster.global_position + forward * 1.89 + Vector3.LEFT*.14
	actor.global_position.y = .28
	actor.velocity = Vector3.ZERO
	var id := actor.get_instance_id()
	var original := actor.global_position
	check(world.optics.pilot.start(machine.cluster).is_empty(),"Pilot")
	for i in 30: await physics_frame
	check(actor.is_on_floor() and actor.global_position.y<original.y-.2,"Gravity and floor support")
	var parked := actor.global_position
	for mode in [false,true]:
		if mode: tap(KEY_C)
		for front in [true,false]:
			# Present each side without moving the camera or replacing the actor.
			actor.global_rotation.y = PI if front else 0.
			for i in 9: await process_frame
			check(world.optics.external==mode and camera.is_current(),"View selection")
			check((camera.cull_mask & WayfarerRig.FIRST_PERSON_ITEM)==0,"No first person pass")
			for part in [rig.head,rig.core,rig.satchel_visual,rig.belt_visual,rig.thigh_visual]:
				check(visible_meshes(part)>0,"Visible "+str(part.name))
			var point := actor.global_position+Vector3.UP*1.33
			# The lens proxy extends behind the near plane. Trace from
			# the rendered frustum without excluding the rest of the machine.
			var delta := point-camera.global_position
			var origin := camera.global_position + delta*(camera.near / -camera.global_basis.z.dot(delta))
			var ray := PhysicsRayQueryParameters3D.create(origin,point)
			var hit := camera.get_world_3d().direct_space_state.intersect_ray(ray)
			print("chase=",mode," front=",front," meshes=",visible_meshes(rig)," pixel=",camera.unproject_position(point)," ray=",hit.get("collider"))
			check(camera.is_position_in_frustum(point) and hit.get("collider")==actor,"Torso in view with clear ray")
			if OS.has_environment("OTIS_CAPTURE") and DisplayServer.get_name()!="headless":
				await RenderingServer.frame_post_draw
				var path := OS.get_environment("OTIS_CAPTURE").path_join("otis-%s-%s.png" % ["chase" if mode else "onboard","front" if front else "rear"])
				check(root.get_texture().get_image().save_png(path)==OK,"Save native frame")
	tap(KEY_C)
	tap(KEY_T)
	for i in 4: await process_frame
	check(world.get_node("InteractionUI").inventory.active,"Inventory open")
	tap(KEY_ESCAPE)
	for i in 5: await process_frame
	check(not world.get_node("InteractionUI").inventory.active and camera.is_current() and rig.visible,"Close inventory only")
	var start: Vector3 = machine.cluster.global_position
	button(KEY_S,true)
	for i in 32: await physics_frame
	button(KEY_S,false)
	check(machine.cluster.global_position.distance_to(start)>.04,"Drive away")
	check(actor.global_position.distance_to(parked)<.02 and not actor.controls_enabled,"Parked at original location")
	button(KEY_W,true)
	for i in 420:
		await physics_frame
		if actor.global_position.distance_to(parked)>.12: break
	button(KEY_W,false)
	print("Bump displacement ",actor.global_position-parked)
	check(actor.global_position.distance_to(parked)>.1 and actor.is_on_floor(),"Physical bump")
	tap(KEY_ESCAPE)
	await returned(id,actor.global_position)
	await support(machine.cluster,id)
	var held: InteractableObject = bench.registry[bench.UNI]
	check(shop.choose(2).is_empty(),"Draw Otis tool")
	for reason in ["focus","broken","power"]:
		var issue: String = world.optics.pilot.start(machine.cluster)
		check(issue.is_empty(),"Re-enter "+reason+" "+issue)
		if not issue.is_empty(): break
		for i in 5: await process_frame
		check(rig.displayed_item==held and visible_meshes(rig.right_grip())>0,"Held mesh on original rig")
		check(not actor.equipment.presentation.first_person_hand.is_visible_in_tree(),"No overlay")
		var optic: VehicleModule = world.optics.selected
		var prior := optic.definition.condition
		button(KEY_W,true)
		match reason:
			"focus": world.optics.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
			"broken": optic.definition.condition = "broken"
			"power": machine.batteries[0].charge_wh = 0.
		await returned(id,actor.global_position)
		button(KEY_W,false)
		check(held==actor.equipment.held_item() and rig.display_meshes.is_empty(),"Original held tool restored")
		optic.definition.condition = prior
	world.queue_free()
	await process_frame
	print("Remote Otis · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

# Separate moving-support fixture, after the live walker contact.
func support(cluster: VehicleModule,id: int) -> void:
	var deck := AnimatableBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.4,.15,1.4)
	shape.shape = box
	deck.add_child(shape)
	deck.position = Vector3(0,.09,4)
	world.add_child(deck)
	# Settle the new support before placing the actor on it so that its
	# initial transform is never sampled as a launch velocity.
	for i in 6: await physics_frame
	actor.global_position = Vector3(0,.26,4)
	actor.velocity = Vector3.ZERO
	check(world.optics.pilot.start(cluster).is_empty(),"Start on deck")
	for i in 24: await physics_frame
	var start := actor.global_position
	for i in 36:
		deck.position.x += .008
		await physics_frame
	for i in 4: await physics_frame
	print("Deck displacement ",deck.global_position," Otis ",actor.global_position-start," grounded ",actor.is_on_floor())
	check(actor.is_on_floor() and absf(actor.global_position.x-start.x-.288)<.025,"Deck carries parked actor")
	tap(KEY_ESCAPE)
	await returned(id,actor.global_position)
	deck.queue_free()
	for i in 22: await physics_frame

func returned(id: int,at: Vector3) -> void:
	for i in 4: await process_frame
	check(not world.optics.active() and actor.controls_enabled and actor.camera.is_current() and not rig.visible,"First person restored")
	check(actor.get_instance_id()==id and world.get_node("Otis")==actor and actor.global_position.distance_to(at)<.12,"Identity and position after exit")
	check(world.optics.pilot.move.is_zero_approx() and not actor.tool_aiming,"No stale movement or aim")

func visible_meshes(part: Node3D) -> int:
	var count := 0
	for m: MeshInstance3D in part.find_children("*","MeshInstance3D",true,false):
		if m.is_visible_in_tree() and m.layers & camera.cull_mask: count += 1
	return count

func button(code: Key,pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	root.push_input(event,true)

func tap(code: Key) -> void:
	button(code,true)
	button(code,false)
