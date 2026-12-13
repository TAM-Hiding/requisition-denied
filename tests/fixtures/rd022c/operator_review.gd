extends "res://tests/validate_industrial_lifts.gd"
## Cross-system operator review. Copy this script to /tmp to run --baseline
## against an older checkout; the same custom frame, camera and inputs are used.
var actor: OtisController
var cart: Dictionary
var chassis: RigidBody3D
var deck: InteractableObject
var cluster: VehicleModule
var home: Transform3D
var observations := {}
var baseline := false
var output := ""
var loose_plate: InteractableObject
var photographs := false

func run() -> void:
	baseline = "--baseline" in OS.get_cmdline_user_args()
	photographs = "--photos" in OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--out="):
			output = option.trim_prefix("--out=")
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready: await physics_frame
	hall = facility.get_node("EngineeringTestHall")
	actor = facility.get_node("Otis")
	crane = facility.overhead_crane
	supply = facility.scrap_supply
	var jig := preload("res://tests/fixtures/rd022b/custom_vehicle.gd").new()
	cart = await jig.build(facility,hall.to_global(Vector3(2,0.015,5.0)))
	check(cart.ok,"Separate ordinary stock assembles with live Uni-Bolt rays: "+cart.error)
	if cart.ok:
		chassis = cart.cluster.assembly_root()
		deck = cart.plates.back()
		cluster = cart.cluster
		await frames(90)
		home = chassis.global_transform
		observations.initial = {"components":facility.fastening.connected_members(chassis).size(),"bolts":cart.bolts.size(),"mass_kg":chassis.mass}
		loose_plate = order_plate()
		if baseline:
			observations.baseline_push = await push_with_gripped_plate("")
		else:
			observations.parked_push = await push_with_gripped_plate("park_vehicle")
			observations.neutral_push = await push_with_gripped_plate("select_neutral")
			check(observations.parked_push.max_displacement_m<observations.neutral_push.max_displacement_m*.7,
				"Physical W input with the same plate distinguishes parked and neutral custom cart")
			await exercise_assembly()
	print("OPERATOR REVIEW ",JSON.stringify(observations))
	if not output.is_empty():
		var file := FileAccess.open(output,FileAccess.WRITE)
		file.store_string(JSON.stringify(observations,"  ")+"\n")
	facility.queue_free()
	await frames(3)
	print("RD-022C operator review: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func order_plate() -> InteractableObject:
	var result := supply.request_delivery(14)
	check(result.ok,"Small flat plate arrives through the stock rack")
	return result.parts[0]

func grounded_actor(point: Vector3, yaw := 0.0) -> void:
	actor.controls_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	actor.global_transform = Transform3D(Basis(Vector3.UP,yaw),Vector3(point.x,0.012,point.z))
	actor.velocity = Vector3.ZERO
	facility.fastening.sync_body_transform(actor)
	actor.camera.make_current()

func place(body: RigidBody3D, pose: Transform3D) -> void:
	body.global_transform = pose
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	facility.fastening.sync_body_transform(body)
	PhysicsServer3D.body_set_state(body.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,Vector3.ZERO)
	PhysicsServer3D.body_set_state(body.get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,Vector3.ZERO)
	body.sleeping = false

func status() -> Dictionary:
	return facility.vehicle_drive.configuration(cluster)

func menu_action(action: StringName) -> String:
	grounded_actor(cluster.global_position+Vector3(0,0,-1.05),PI)
	actor.camera.look_at(cluster.global_position)
	return facility.vehicle_operation.act(cluster,action)

func push_with_gripped_plate(mode: String) -> Dictionary:
	grounded_actor(Vector3(-4,0,3))
	place(chassis,home)
	await frames(45)
	var response := menu_action(StringName(mode)) if mode!="" else "RD-022B idle"
	if mode!="":
		check(status().get("operating_state","") == ("Parked" if mode=="park_vehicle" else "Neutral"),"Cluster menu selected "+mode+": "+response)
	var center := deck.global_position
	grounded_actor(center+Vector3.BACK*1.92)
	var setup := Transform3D(Basis.IDENTITY,center+Vector3(0,0.005,0.95))
	place(loose_plate,setup)
	actor.camera.look_at(loose_plate.global_position)
	var acquired := actor.placement.begin_world(loose_plate)
	check(acquired,"Otis picks up the physical steel plate before walking")
	var initial := chassis.global_position
	var foot := actor.global_position
	var peak_force := 0.0
	var max_displacement := 0.0
	var work_contact := 0
	var peak_grip := 0.0
	Input.action_press("move_forward")

	for tick in 65:
		await physics_frame
		if photographs and mode=="park_vehicle" and tick==38:
			await photograph("held-plate",deck.global_position+Vector3(2.70,1.35,1.65),deck.global_position+Vector3(0,.51,.43))
		if actor.placement.contact_body!="":
			work_contact += 1
			peak_grip = maxf(peak_grip,actor.placement.contact_impulse_ns)
		max_displacement = maxf(max_displacement,chassis.global_position.distance_to(initial))
		peak_force = maxf(peak_force,status().get("parking_force_n",0))
	Input.action_release("move_forward")
	var stayed_held := actor.placement.is_grabbing()
	var walked := actor.global_position.distance_to(foot)
	grounded_actor(actor.global_position+Vector3.BACK*1.0)
	actor.camera.look_at(loose_plate.global_position+Vector3.BACK*.7)
	await frames(45)
	actor.placement.cancel()
	place(loose_plate,Transform3D(Basis.IDENTITY,deck.global_position+Vector3(1.4,.05,.85)))
	check(stayed_held and walked>.40 and work_contact>0,"Player walking and held-plate contact were both observed")
	return {"mode":response,"actor_travel_m":walked,"contact_ticks":work_contact,"peak_grip_ns":peak_grip,
		"max_displacement_m":max_displacement,"peak_hold_n":peak_force,"still_held":stayed_held}

func key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	facility.get_node("InteractionUI")._input(event)

func align_and_bolt() -> void:
	var face := deck.to_global(Vector3(0,.009,.145))
	grounded_actor(face+Vector3(.8,0,.75))
	place(loose_plate,Transform3D(deck.global_basis,face+Vector3.UP*.125))
	actor.camera.look_at(loose_plate.global_position)
	var grabbed := actor.placement.begin_world(loose_plate)
	actor.camera.look_at(face)
	key(KEY_J)
	check(grabbed and actor.placement.alignment.mode==PlacementAlignment.Mode.FACE,"J selects rear deck through actively held plate")
	var start := chassis.global_position
	for i in 110: await physics_frame
	var gap := deck.to_local(loose_plate.to_global(Vector3.DOWN*.009)).y-.009
	var drift := chassis.global_position.distance_to(start)
	var align_feedback := actor.placement.alignment.feedback
	var align_target := WorldEntities.id_for(actor.placement.alignment.target)
	var aligned_point := deck.to_local(loose_plate.global_position)
	var initial_count: int = facility.fastening.installed_count()
	var aim := Vector3(.080,.050,0)
	var fastener_round: InstalledFastener = facility.fastening.create_round(FasteningTool.GRADES[1])
	var first: String = facility.fastening.install(fastener_round,loose_plate.to_global(aim),-loose_plate.global_basis.y,.15,actor)
	check(first.is_empty() and not actor.placement.is_grabbing() and loose_plate.fastened,"Uni-Bolt seats and releases the J-aligned workpiece: "+first)
	var fitted := deck.global_transform.affine_inverse()*loose_plate.global_transform
	var second: String = facility.fastening.install(facility.fastening.create_round(FasteningTool.GRADES[1]),
		loose_plate.to_global(Vector3(-.080,.050,0)),-loose_plate.global_basis.y,.15,actor)
	var movement := fitted.origin.distance_to(deck.to_local(loose_plate.global_position))
	check(second.is_empty() and facility.fastening.installed_count()==initial_count+2 and movement<.0001,
		"Second bore reinforces parked chassis and preserves the first seating pose: "+second)
	check(drift<.035 and absf(gap)<.004,"J brings loose material to the unanchored deck with small target displacement")
	observations.mating={"alignment_feedback":align_feedback,"target":align_target,"workpiece_center":str(aligned_point),"seated_gap_mm":(fitted.origin.y-.018)*1000,"gap_mm":gap*1000,"drift_mm":drift*1000,"second_bolt_pose_change_mm":movement*1000,"first_issue":first,"second_issue":second}

func exercise_assembly() -> void:
	grounded_actor(Vector3(-4,0,3))
	place(chassis,home)
	await frames(60)
	menu_action(&"park_vehicle")
	await align_and_bolt()
	if actor.placement.is_grabbing():
		actor.placement.cancel()
	var cargo := WorldEntities.resolve(facility,"RD017-TOOLS") as PhysicalContainer
	place(cargo,deck.global_transform.translated_local(Vector3(0,.136,.035)))
	grounded_actor(cart.seat.global_position+Vector3(1.15,0,.0))
	actor.camera.look_at(cart.seat.to_global(Vector3(0,.34,0)))
	await frames(35)
	var operation: VehicleOperation = facility.vehicle_operation
	var issue := operation.act(cart.seat,&"mount_seat")
	check(actor.vehicle_seated,"Actual operator seat entered: "+issue)
	if not actor.vehicle_seated: return
	var local_cargo := deck.to_local(cargo.global_position)
	var launch := chassis.global_position
	key(KEY_W)
	await frames(42)
	var drive_state := String(status().get("operating_state",""))
	var velocity := chassis.linear_velocity.length()
	key(KEY_W,false)
	key(KEY_P)
	await frames(2)
	var during := String(status().get("operating_state",""))
	await frames(120)
	var stopped := String(status().get("operating_state",""))
	var travel := chassis.global_position.distance_to(launch)
	var slip := local_cargo.distance_to(deck.to_local(cargo.global_position))
	check(drive_state=="Drive" and velocity>0.5 and during=="Braking" and stopped=="Parked","Drive releases park and a moving Park command decelerates to rest")
	check(travel>.5 and slip<.12 and not cargo.fastened and cargo.storage.items().size()==1,"Loose, loaded service toolbox travels on the bolted deck")
	key(KEY_N)
	await frames(3)
	check(status().get("operating_state")=="Neutral","Seated N selects true neutral")
	key(KEY_F)
	await frames(6)
	check(not actor.vehicle_seated,"Stopped operator dismounts")
	grounded_actor(Vector3(-4,0,3))
	# Explicit neutral may differ from ordinary driving dismount; test the
	# cluster's Park command before rigging, then verify wheel release aloft.
	menu_action(&"park_vehicle")
	grounded_actor(Vector3(-4,0,3))
	await frames(12)
	var center: Vector3=BridgeCrane.eye_marker(cart.eyes[0]).global_position.lerp(BridgeCrane.eye_marker(cart.eyes[1]).global_position,.5)
	await stage_empty_hook(center)
	var floor_y := chassis.global_position.y
	issue = crane.attach_load(cart.eyes[0],cart.eyes[0].global_position,cart.eyes[1],cart.eyes[1].global_position)
	check(issue.is_empty(),"Parked 2-eye custom build attaches to the normal crane: "+issue)
	if not issue.is_empty(): return
	crane.adjust_hook_steps(16,false)
	await frames(280)
	var operating := status()
	var rise := chassis.global_position.y-floor_y
	var checkpoint := "user://operator-review-%d.json" % OS.get_process_id()
	var saved := WorldPersistence.save(facility,checkpoint)
	check(rise>.8 and operating.grounded==0 and operating.get("parking_force_n",INF)<.01 and not chassis.freeze,
		"Lifting a parked cart clears every wheel and its supporting force")
	check(crane.rigging.first_tension_n>50 and crane.rigging.second_tension_n>50 and saved.ok,
		"Both sling legs bear the assembled load and permit normal world capture")
	observations.driving={"launch_speed_mps":velocity,"travel_m":travel,"loose_toolbox_slip_mm":slip*1000,
		"drive":drive_state,"park_request_in_motion":during,"stopped":stopped}
	observations.lift={"rise_m":rise,"state":operating.get("operating_state",""),"ground_wheels":operating.grounded,
		"parking_force_n":operating.get("parking_force_n",-1),"first_leg_n":crane.rigging.first_tension_n,
		"second_leg_n":crane.rigging.second_tension_n,"save_ok":saved.ok}
	if photographs:
		await photograph("parked-lift",chassis.global_position+Vector3(2.95,1.0,2.1),chassis.global_position+Vector3(0,.25,0))

	if saved.ok:
		await restore_lift(checkpoint,cargo)

func restore_lift(checkpoint: String, cargo: PhysicalContainer) -> void:
	var saved := WorldPersistence.load_candidate(checkpoint)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint))
	check(saved.ok,"Read and validate the published suspended checkpoint")
	if not saved.ok: return
	var control_id := WorldEntities.id_for(cluster)
	var cargo_id := WorldEntities.id_for(cargo)
	var content_id := WorldEntities.id_for(cargo.storage.items()[0])
	var deck_id := WorldEntities.id_for(deck)
	var target_ids := [WorldEntities.id_for(cart.eyes[0]),WorldEntities.id_for(cart.eyes[1])]
	var bolt_count: int = facility.fastening.installed_count()
	facility.free()
	await process_frame
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.pending_world = saved.data
	root.add_child(facility)
	current_scene = facility
	var issue: String = await facility.world_restored
	check(issue.is_empty(),"Reload suspended custom cart in a fresh Facility: "+issue)
	if not issue.is_empty(): return
	crane = facility.overhead_crane
	cluster = WorldEntities.resolve(facility,control_id) as VehicleModule
	deck = WorldEntities.resolve(facility,deck_id) as InteractableObject
	cargo = WorldEntities.resolve(facility,cargo_id) as PhysicalContainer
	await frames(60)
	check(crane.rigging.is_attached() and WorldEntities.id_for(crane._rig_target.get_ref())==target_ids[0]
		and WorldEntities.id_for(crane._second_target.get_ref())==target_ids[1],"Restore both distinct live sling endpoints")
	check(status().operating_state=="Parked" and status().grounded==0 and facility.fastening.installed_count()==bolt_count,
		"Restore parked zero-contact chassis with every bolt")
	check(cargo.storage.items().size()==1 and WorldEntities.id_for(cargo.storage.items()[0])==content_id and not cargo.fastened,
		"Loose toolbox and stored shim retain original identities and ownership")
	observations.restore={"state":status().operating_state,"bolts":bolt_count,"cargo":cargo_id,"contents":content_id,"eyes":target_ids}

func photograph(filename: String, eye: Vector3, aim: Vector3) -> void:
	var ui := facility.get_node("InteractionUI") as CanvasLayer
	actor.set_physics_process(false)
	actor.view_camera.set_orbiting(true)
	var camera := actor.view_camera
	camera.fov=51
	camera.global_position=eye
	camera.look_at(aim)
	ui.hide()
	camera.make_current()
	RenderingServer.render_loop_enabled=true
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp("res://docs/rd022c/review/"+filename+".webp",false,.9)==OK,"Review photograph "+filename)
	RenderingServer.render_loop_enabled=false
	actor.view_camera.set_orbiting(false)
	actor.set_physics_process(true)
	ui.show()
