extends "res://tests/fixtures/world_restart.gd"
## The original checkpoint is produced by the released RD-021 Facility.
## Each phase runs from the main menu in a fresh process and private profile.
var observations := {}
var rng := RandomNumberGenerator.new()
var actor: OtisController
var crane: BridgeCrane
var observer: Camera3D

func view(subject: Vector3, offset: Vector3, title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not is_instance_valid(observer):
		observer = Camera3D.new()
		observer.fov = 55
		scene.add_child(observer)
	observer.global_position = subject + offset
	observer.look_at(subject)
	observer.make_current()
	var ui: CanvasLayer = scene.get_node("InteractionUI")
	ui.hide()
	RenderingServer.render_loop_enabled = true
	await photograph(stage+"-"+title)
	ui.show()
	actor.camera.make_current()

func photograph(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	await super.photograph(title)
	RenderingServer.render_loop_enabled = false

func save_manual() -> bool:
	var result := WorldPersistence.save(scene)
	if not check(result.ok, "Publish manual checkpoint: "+str(result.get("error",""))):
		return false
	return check(WorldPersistence.load_candidate().ok,"Published manual checkpoint reopens")

func old_witness() -> void:
	var eq := actor.equipment.workshop
	check(eq.belt != null and eq.bindings.get(8)==WorkshopEquipmentBench.WRENCH_HOLSTER and eq.bindings.get(9)==WorkshopEquipmentBench.UNI_HOLSTER,"Original custom equipment and both hotkeys")
	check(actor.equipment.held_item()==entity("RD-WRENCH-001") or (actor.equipment.held_item()!=null and actor.equipment.held_item().definition.condition=="Witness mark 019"),"Original marked active wrench")
	check(crane.maintenance.events.size()==1 and crane.maintenance.events[0].axis==&"bridge" and crane.maintenance.events[0].side==-1,"Original maintenance incident")
	check(crane.maintenance.component(&"bridge_drive_a").is_broken(),"Original broken drive")
	check(scene.plant[&"coolant"].commanded,"Original coolant run state")
	check(service().bend>0 and service().bolts[1].condition==ServiceFastener.Condition.BROKEN,"Damaged generator panel and broken stud")
	var rod := entity("RD-SCRAP-1")
	check(rod.fastened and entity("RD-SCRAP-2").assembly_root()==rod.assembly_root(),"Original rod and plate remain one assembly")

func run() -> void:
	rng.seed = int(OS.get_environment("RD_VEHICLE_SEED"))
	await frames(5)
	var menu := get_tree().current_scene
	var action := "Continue saved world"
	if stage=="recovery":
		action = "Recover development autosave"
	elif stage=="backup":
		action = "Recover previous world"
	await photograph(stage+"-menu")
	if not press(menu,action):
		finish(observations)
		return
	for tick in 300:
		await frames(1)
		if get_tree().current_scene is Node3D and get_tree().current_scene.world_ready:
			break
	scene = get_tree().current_scene as Node3D
	if not check(scene!=null and scene.world_ready,"Menu restored complete Facility"):
		finish(observations)
		return
	actor = scene.get_node("Otis")
	crane = scene.overhead_crane
	old_witness()
	await vehicle_phase()
	scene.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	# Let the audio server release playback objects before the next cold launch.
	var deadline := Time.get_ticks_msec()+300
	while Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)
		await get_tree().process_frame
	finish(observations)

func journal() -> Dictionary:
	var path := evidence.path_join("witness.json")
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}

func write_journal(data: Dictionary) -> void:
	var file := FileAccess.open(evidence.path_join("witness.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"\t"))
	file.close()

func ids(parts: Array) -> Array:
	var list := []
	for part in parts:
		list.append(WorldEntities.id_for(part))
	return list

func claimed(id: String) -> InteractableObject:
	return WorldEntities.resolve(scene,id) as InteractableObject

func charge(data: Dictionary) -> float:
	var available := 0.0
	for id in data.batteries:
		available += float(claimed(id).get("charge_wh"))
	return available

func verify_components(data: Dictionary) -> void:
	var cluster := claimed(data.cluster)
	if not check(cluster!=null and cluster.fastened,"Persistent cluster remains bolted"):
		return
	var chassis := cluster.assembly_root()
	var unique := {}
	for id in data.wheels + data.eyes + data.batteries + [data.seat]:
		var item := claimed(id)
		check(not unique.has(id) and item!=null and item.assembly_root()==chassis,"Unique bolted vehicle member "+id)
		unique[id] = true
	check(scene.fastening.installed_count()==int(data.bolt_count),"No duplicate or missing physical fastener")
	var expected_charge: float = data.get("seat_charge",data.charge) if stage in ["drive","backup"] else data.charge
	check(absf(charge(data)-expected_charge)<0.04,"Battery charge retained to 0.04 Wh")
	if data.has("cargo"):
		var cargo := claimed(data.cargo)
		check(cargo!=null and not cargo.fastened,"Loose cargo retains independent physical identity")
		if cargo:
			observations.cargo_mass_kg = cargo.mass
			observations.cargo_deck_offset_m = InventoryItem.vector_array(claimed(data.deck).to_local(cargo.global_position))
	var actual: Array = []
	for component in scene.get_tree().get_nodes_in_group(&"vehicle_modules"):
		if scene.is_ancestor_of(component):
			actual.append(WorldEntities.id_for(component))
	check(actual.size()==unique.size()+1,"No unexpected vehicle modules")
	observations["component_ids"] = unique.keys()
	observations["charge_wh"] = charge(data)

func operate_rack() -> Dictionary:
	var term: TerminalInteraction = scene.scrap_session
	var rack := scene.get_node("DevelopmentScrapRack") as Node3D
	actor.global_position = Vector3(rack.global_position.x,0.03,rack.global_position.z-1.25)
	actor.camera.look_at(rack.global_position)
	await frames(8)
	if not check(term.enter(),"Enter the actual development scrap terminal"):
		return {}
	await frames(26)
	var panel: Node = term.scrap_panel
	panel.show_vehicle_catalog(true)
	var result: Dictionary = panel.build_reference()
	term.leave()
	return result

func refasten_one(component: InteractableObject) -> void:
	var system: FasteningSystem = scene.fastening
	var connections := []
	for group in system.connections:
		if group.a==component or group.b==component:
			connections.append_array(group.bolts)
	if not check(connections.size()==1,"Selected module has one physical mounting bolt"):
		return
	var bolt: InstalledFastener = connections[0]
	var backing: PhysicsBody3D = bolt.b if bolt.a==component else bolt.a
	var hit := bolt.a.to_global(bolt.local_a)
	var normal := (bolt.a.global_basis*bolt.local_orientation.z).normalized()
	var pose := component.global_transform
	if not check(system.remove(bolt) and component.assembly_root()!=system.physics_root(backing),"Unbolt and electrically isolate module"):
		return
	# Verify the actual disconnected state can be published and opened.
	var vehicle: VehicleModule = null
	for node in scene.get_tree().get_nodes_in_group(&"vehicle_modules"):
		if node.module_kind == &"cluster" and scene.is_ancestor_of(node):
			vehicle = node
	if vehicle != null:
		check(not scene.vehicle_drive.configuration(vehicle).batteries.has(component), "Isolated battery is absent from the powered island")
	var result := WorldPersistence.save(scene,"user://detached-vehicle.json")
	check(result.ok and WorldPersistence.load_candidate("user://detached-vehicle.json").ok,"Publish detached-module state")
	var installed := system.install(bolt,hit+normal*0.15,-normal,0.45)
	check(installed.is_empty() and component.assembly_root()==system.physics_root(backing),"Reinstall original bolt through physical faces: "+installed)
	check(pose.origin.distance_to(component.global_position)<0.01,"Refastening retains local mounting site")
	observations["refastened_id"] = WorldEntities.id_for(component)
	observations["bolt_id"] = bolt.id

func position_hook_above(point: Vector3) -> void:
	# Place the O/C equipment at the job, then use its real payout, hoist and
	# constraint forces. The historical job left one horizontal drive broken.
	crane.clear_controls()
	var local := crane.to_local(point)
	crane.trolley.position = local.x
	crane.bridge.position = local.z
	crane.suspension.height = local.y
	crane.suspension.velocity = 0.0
	crane.suspension.request_height(local.y)
	var pose := Transform3D(crane.global_basis,point)
	crane.hook.global_transform = pose
	crane.hook.linear_velocity = Vector3.ZERO
	crane.hook.angular_velocity = Vector3.ZERO
	PhysicsServer3D.body_set_state(crane.hook.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,pose)
	await frames(25)

func attach_bridle(data: Dictionary) -> void:
	var a := claimed(data.eyes[0])
	var b := claimed(data.eyes[1])
	var pa := BridgeCrane.eye_marker(a).global_position
	var pb := BridgeCrane.eye_marker(b).global_position
	await position_hook_above((pa+pb)*0.5+Vector3.UP*2.7)
	var issue := crane.attach_load(a,pa,b,pb,0.025)
	if not check(issue.is_empty(),"Attach adjustable paired sling to installed lifting eyes: "+issue):
		return
	var body := crane.rigged_body()
	var at := body.global_position
	crane.adjust_hook_steps(11,false)
	await frames(240)
	var rise := body.global_position.y-at.y
	check(rise>0.30,"Physical hoist raises cart clear of the floor")
	observations.lift_m = rise
	observations.tension_n = [crane.rigging.first_tension_n,crane.rigging.second_tension_n]
	check(crane.rigging.first_tension_n>0 and crane.rigging.second_tension_n>0,"Both sling legs carry positive tension")
	data.sling_lengths = [crane.rigging.length_m,crane.rigging.second_length_m]
	data.suspended_root = WorldEntities.id_for(body)
	data.suspended_pose = InventoryItem.transform_array(body.global_transform)
	await view(body.global_position+Vector3.UP*0.55,Vector3(2.7,1.1,3.8),"lift")

func development_recovery() -> void:
	var settings := actor.placement.mechanical_settings
	var prefs := settings.values.duplicate(true)
	prefs.recovery = {"autosave_enabled":true,"autosave_minutes":1}
	settings.apply(prefs)
	scene.recovery._process(61)
	for i in 400:
		if not scene.recovery._writer.is_started():
			break
		await get_tree().create_timer(0.025).timeout
	check(WorldPersistence.load_candidate(WorldPersistence.PATH+WorldRecovery.SUFFIX).ok,"Independent background development recovery published")

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	actor.get_viewport().push_input(event,true)

func aim_at(part: InteractableObject, local_target: Vector3) -> bool:
	var target := part.to_global(local_target)
	for delta in [Vector3(1.25,0,0),Vector3(-1.25,0,0),Vector3(0,0,1.25),Vector3(0,0,-1.25)]:
		var point: Vector3 = target+delta
		actor.global_position = Vector3(point.x,0.02,point.z)
		actor.velocity = Vector3.ZERO
		actor.camera.look_at(target)
		await frames(4)
		if InteractionService.new().permitted(actor,actor.camera,part,actor.interaction_distance):
			return true
	return false

func begin_seat(data: Dictionary) -> void:
	var seat := claimed(data.seat)
	var operation: Node = scene.vehicle_operation
	if not check(await aim_at(seat,Vector3.UP*0.34),"Seat accessible via actual camera/interaction ray"):
		return
	var issue: String = operation.act(seat,&"mount_seat")
	check(issue.is_empty() and actor.vehicle_seated,"Enter bolted operator seat: "+issue)

func drive_input(data: Dictionary, movement_key: Key, ticks: int, tag: String) -> Dictionary:
	var cluster := claimed(data.cluster)
	var body := cluster.assembly_root() as RigidBody3D
	var initial := (cluster.global_basis.orthonormalized()).inverse()
	var at := body.global_position
	var orientation := body.global_basis.get_rotation_quaternion()
	var peak := 0.0
	var peak_watts := 0.0
	var peak_grounded := 0
	key(movement_key,true)
	for i in ticks:
		await frames(1)
		var config: Dictionary = scene.vehicle_drive.configuration(cluster)
		peak = maxf(peak,body.linear_velocity.length())
		peak_watts = maxf(peak_watts,config.power_w)
		peak_grounded = maxi(peak_grounded,config.grounded)
	await photograph("drive-"+tag)
	key(movement_key,false)
	key(KEY_SPACE,true)
	await frames(95)
	key(KEY_SPACE,false)
	var displacement := initial*(body.global_position-at)
	var turn := rad_to_deg(orientation.angle_to(body.global_basis.get_rotation_quaternion()))
	var sample := {"local_m":InventoryItem.vector_array(displacement),"angle_deg":turn,"peak_mps":peak,
		"peak_w":peak_watts,"wheel_contacts":peak_grounded,"braked_mps":body.linear_velocity.length()}
	observations[tag] = sample
	print(tag," ",sample)
	return sample

func restored_seat(data: Dictionary) -> void:
	check(actor.vehicle_seated and WorldEntities.id_for(scene.vehicle_operation.seat)==data.seat,"Same seated operator relationship restored")
	check(scene.vehicle_operation.exterior==false,"First-person seated camera restored")
	check(scene.vehicle_operation.keys.is_empty(),"No held control restored")
	var cluster := claimed(data.cluster)
	check(scene.vehicle_operation.assignments.has(cluster) and scene.vehicle_operation.assignments[cluster].paused,"Manual override retained paused follow assignment")

func verify_lift(data: Dictionary) -> void:
	var body := crane.rigged_body()
	if not check(body!=null and WorldEntities.id_for(body)==data.suspended_root,"Original physical rigged vehicle root"):
		return
	check(absf(crane.rigging.length_m-float(data.sling_lengths[0]))<0.001 and absf(crane.rigging.second_length_m-float(data.sling_lengths[1]))<0.001,"Individual sling lengths preserved to 1 mm")
	var pose: Transform3D = InventoryItem.parse_pose(data.suspended_pose)
	var peak := 0.0
	var delta_at := 0.0
	for i in 90:
		await frames(1)
		peak = maxf(peak,body.linear_velocity.length())
		delta_at = maxf(delta_at,body.global_position.distance_to(pose.origin))
	check(peak < 0.7 and delta_at < 0.22,"No substantial restore impulse on suspended cart")
	observations.suspended_peak_mps = peak
	observations.suspended_drift_m = delta_at

func vehicle_phase() -> void:
	var data := journal()
	match stage:
		"build":
			if not check(crane.rigged_body()!=null,"Legacy single strap still supports original joined stock"):
				return
			crane.adjust_hook_steps(-30,false)
			await frames(300)
			crane.detach_load()
			var build := await operate_rack()
			if not check(build.get("ok",false),"Build reference using scrap panel: "+str(build.get("error",""))):
				return
			data = {"cluster":WorldEntities.id_for(build.cluster),"seat":WorldEntities.id_for(build.seat),"wheels":ids(build.wheels),
				"batteries":ids(build.batteries),"eyes":ids(build.eyes),"deck":WorldEntities.id_for(build.plates.back())}
			await frames(120)
			refasten_one(build.batteries[rng.randi_range(0,build.batteries.size()-1)])
			var deck := claimed(data.deck)
			var cargo := stock("Small solid block",deck.to_global(Vector3(0,0.075,0)))
			if not check(cargo!=null,"Place loose solid stock on rear cargo deck"):
				return
			data.cargo = WorldEntities.id_for(cargo)
			await frames(75)
			data.cargo_rest = InventoryItem.vector_array(deck.to_local(cargo.global_position))
			check(deck.to_local(cargo.global_position).y>0.0,"Loose block physically rests above deck")
			data.bolt_count = scene.fastening.installed_count()
			data.charge = charge(data)
			verify_components(data)
			var cluster := claimed(data.cluster)
			await view(cluster.assembly_root().global_position+Vector3.UP*0.2,Vector3(2.6,1.45,3.3),"constructed")
			scene.vehicle_operation.assign(cluster,"follow")
			await begin_seat(data)
			if not actor.vehicle_seated:
				return
			scene.vehicle_operation.exterior = true
			await frames(12)
			await photograph("build-seated-exterior")
			key(KEY_C,true)
			key(KEY_C,false)
			await frames(4)
			check(not scene.vehicle_operation.exterior,"Player changes to first-person seated camera")
			await photograph("build-seat-first")
			data.charge = charge(data)
			data.seat_charge = data.charge
			if save_manual():
				write_journal(data)
		"drive":
			verify_components(data)
			restored_seat(data)
			key(KEY_C,true)
			key(KEY_C,false)
			var lateral := await drive_input(data,KEY_D,65,"lateral")
			check(lateral.local_m[0]>0.15 and lateral.wheel_contacts>=2,"Actual D input gives starboard displacement")
			var turn := await drive_input(data,KEY_E,50,"turn")
			check(turn.angle_deg>3,"Actual E input rotates chassis")
			var backwards := await drive_input(data,KEY_S,45,"reverse")
			check(backwards.local_m[2]>0.07 and charge(data)<data.charge,"Physical reverse travel consumes stored charge")
			check(backwards.braked_mps<0.3,"Operator brake settles chassis")
			var cargo_local := claimed(data.deck).to_local(claimed(data.cargo).global_position)
			var cargo_slip := cargo_local.distance_to(WorldEntities.vector(data.cargo_rest))
			observations.cargo_slip_m = cargo_slip
			check(cargo_slip < 0.42,"Loose load stays on deck through actual drive inputs")
			key(KEY_F,true)
			key(KEY_F,false)
			await frames(5)
			if not check(not actor.vehicle_seated,"Dismount in clear space"):
				return
			actor.global_position = TERMINAL_SPOT
			await attach_bridle(data)
			if not data.has("suspended_root"):
				return
			data.charge = charge(data)
			write_journal(data)
			await terminal_save()
			var published := WorldPersistence.load_candidate()
			if published.ok:
				data.suspended_pose = published.data.entities.records[data.suspended_root].pose
				write_journal(data)
		"suspended":
			verify_components(data)
			await verify_lift(data)
			crane.detach_load()
			await frames(180)
			scene.plant[&"extractor"].toggle_machine()
			var cluster := claimed(data.cluster)
			var target := cluster.global_position+Vector3(0,0,-1.1)
			scene.vehicle_operation.assign(cluster,"go",target)
			data.go_target = InventoryItem.vector_array(target)
			data.charge = charge(data)
			write_journal(data)
			await development_recovery()
		"recovery":
			verify_components(data)
			check(crane.rigged_body()==null and scene.plant[&"extractor"].commanded,"Recovery restores newer release and extractor command")
			var cluster := claimed(data.cluster)
			var assignment: Dictionary = scene.vehicle_operation.assignments.get(cluster,{})
			check(assignment.get("mode")=="go" and assignment.target.distance_to(WorldEntities.vector(data.go_target))<0.001,"Destination recovered")
			var before := cluster.global_position.distance_to(WorldEntities.vector(data.go_target))
			await frames(240)
			var after := cluster.global_position.distance_to(WorldEntities.vector(data.go_target))
			observations.destination_progress_m = before-after
			observations.route_state = assignment.get("status","")
			check(before-after>0.15,"Recovered waypoint physically approaches its destination")
		"backup":
			verify_components(data)
			restored_seat(data)
			check(crane.rigged_body()==null,"Previous manual generation retained seated, unslung vehicle")
