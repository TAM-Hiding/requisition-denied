extends SceneTree
## A small workpiece can mate flush to an OS-1 back plate. Its full width
## cannot pass a proud steel rail even when the player's eye still sees steel.
var failures := 0
var checks := 0
var facility: Node3D
var actor: OtisController
var placement: PrecisionPlacement
var stock: ScrapSupply
var fasteners: FasteningSystem
var capture := OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name()!="headless"

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func run() -> void:
	if capture: RenderingServer.render_loop_enabled=false
	for hull: String in ["reference","custom"]:
		var free_neutral := 0.0
		for use_face: bool in [false,true]:
			for park: bool in [false,true]:
				facility = preload("res://scenes/facility.tscn").instantiate()
				facility.set("chassis_seed",506)
				root.add_child(facility)
				current_scene = facility
				stock = facility.get("scrap_supply")
				fasteners = facility.get("fastening")
				actor = facility.get_node("Otis")
				placement = actor.placement
				await frames(4)
				var shift: float = await trial(hull,use_face,park)
				if not use_face and not park:
					free_neutral = shift
				elif not use_face:
					check(shift < free_neutral*0.25,"Grounded Park resists the same free-hand push on "+hull)
				facility.queue_free()
				await frames(4)
	print("RD-022C mating contact: %d checks, %d failures"%[checks,failures])
	quit(1 if failures else 0)

func recipe(key: String) -> Dictionary:
	for row in stock.catalog:
		if row.recipe == key:
			return row
	return {}

func trial(hull: String, use_face: bool, park: bool) -> float:
	var cart: Dictionary
	if hull=="custom":
		var hall: Node3D = facility.get_node("EngineeringTestHall")
		cart = await preload("res://tests/fixtures/rd022b/custom_vehicle.gd").new().build(facility,hall.to_global(Vector3(2,.015,6)))
	else:
		cart = VehicleReference.build(stock)
	if not check(cart.ok,"Build "+hull+" from real articles: "+cart.get("error","")):
		return INF
	var drive: VehicleDrive = facility.get("vehicle_drive")
	check(drive.set_parking_brake(cart.cluster,park),"Select wheel operating state")
	await frames(170)
	var state := drive.configuration(cart.cluster)
	check(state.operating_state==("Parked" if park else "Neutral") and state.grounded==4,"All four wheels are grounded in the selected state")
	var holster := actor.equipment.workshop.thigh_socket
	var tool: FasteningTool
	for item in holster.storage.items():
		if item is FasteningTool:
			tool = item
			check(actor.equipment.workshop.retrieve_to_hand(holster,item).is_empty(),"Equip the existing Uni-Bolt from its holster")
	var seat: VehicleModule = cart.seat
	var center := seat.to_global(Vector3(0,.52,.1935))
	var facial := seat.global_basis*Basis(Vector3.RIGHT,PI/2)
	var normal := seat.global_basis.z.normalized()
	var rail_row := recipe("flat_bar_320mm")
	var rail_at := center+seat.global_basis.x*.102+normal*(float(rail_row.size.y)*.5)
	var rail := stock.create_article(rail_row,stock.next_id,Transform3D(facial*Basis(Vector3.UP,PI*.5),rail_at))
	fasteners.sync_body_transform(rail)
	var rail_bolt := fasteners.create_round(FasteningTool.GRADES[1])
	var issue := fasteners.install(rail_bolt,rail_at+normal*.055,-normal,.20)
	if not check(issue.is_empty() and fasteners.between(rail,seat)!=null,"A real Uni-Bolt secures the proud reinforcement: "+issue):
		return INF

	var body := seat.assembly_root() as InteractableObject
	center -= seat.global_basis.x*.11
	var plate_row := recipe("flat_plate_280mm")
	var plate := stock.create_article(plate_row,stock.next_id,Transform3D(facial,center+normal*.13))
	plate.gravity_scale = 0
	fasteners.sync_body_transform(plate)
	# Stage only the eye, preserving ray, ownership, mass, contact and wheel dynamics.
	actor.set_physics_process(false)
	actor.global_position = center+seat.global_basis*Vector3(.05,.12,1.3)-actor.camera.position
	actor.camera.look_at(plate.global_position)
	fasteners.sync_body_transform(actor)
	if not check(placement.begin_world(plate),"Grab the actual 280 mm plate: "+placement.last_grab_feedback):
		return INF
	actor.camera.look_at(center)
	placement.distance = actor.camera.global_position.distance_to(center-normal*.11)
	if use_face:
		var key := InputEventKey.new()
		key.physical_keycode = KEY_J
		key.pressed = true
		facility.get_node("InteractionUI").handle_placement_controls(key)
		check(placement.alignment.mode==PlacementAlignment.Mode.FACE,"J selects the seat back")
	var start := body.global_transform
	var max_shift := 0.0
	var max_angle := 0.0
	var total_impulse := 0.0
	var peak_impulse := 0.0
	var face_ticks := 0
	for tick in 120:
		if tick==48:
			actor.camera.look_at(center+seat.global_basis.x*.12)
		await physics_frame
		total_impulse += placement.contact_impulse_ns
		peak_impulse = maxf(peak_impulse,placement.contact_impulse_ns)
		max_shift = maxf(max_shift,body.global_position.distance_to(start.origin))
		max_angle = maxf(max_angle,rad_to_deg(body.global_basis.get_rotation_quaternion().angle_to(start.basis.get_rotation_quaternion())))
		if placement.alignment.mode==PlacementAlignment.Mode.FACE:
			face_ticks += 1
	print("MATING  %s / %s / %s  %.3f mm, %.3f deg, peak %.3f N·s, total %.3f N·s" %
		[hull,"J" if use_face else "free",state.operating_state,1000*max_shift,max_angle,peak_impulse,total_impulse])
	if use_face:
		check(face_ticks==120 and max_shift<.004 and max_angle<.5 and peak_impulse<.25,"J keeps the selected backing stable while the plate encounters the seam")
		actor.camera.look_at(seat.to_global(Vector3(-.115,.52,.1935)))
		await frames(70)
		check(placement.valid and "FACE ALIGNED" in placement.alignment.feedback and not plate.fastened,"Withdraw from the rail to a collision-valid flush seat")
		if capture and park and hull=="custom":
			await photo("mating-face.webp",plate.global_position,seat.global_basis*Vector3(.54,.21,1.03),true)
		await fasten_plate(plate,seat,tool)
		if capture and park and hull=="custom":
			await photo("mating-fastened.webp",seat.global_position+Vector3.UP*.18,seat.global_basis*Vector3(.87,.45,1.35),false)
	else:
		check(peak_impulse>0.5,"Ordinary manual positioning still applies physical pressure")
	return max_shift

func fasten_plate(plate: InteractableObject, seat: VehicleModule, tool: FasteningTool) -> void:
	actor.set_tool_aiming(true)
	actor.camera.look_at(plate.global_position)
	var pinned := plate.global_transform
	var ads_impulse := 0.0
	for tick in 6:
		await physics_frame
		ads_impulse += placement.contact_impulse_ns
	check(ads_impulse==0 and plate.global_transform.is_equal_approx(pinned),"Aiming pins the held article without a corrective shove")
	var original := seat.global_transform
	var magazine := tool.rounds.size()
	var result := tool.use(actor.camera,actor)
	if not check(result.begins_with("INSTALLED") and fasteners.between(plate,seat)!=null and not placement.is_grabbing(),"First trigger hands the seated workpiece to its intended backing: "+result):
		return
	check(fasteners.last_seating_mm>0 and fasteners.last_seating_mm<=FastenerSeating.DRAW_IN*1000 and seat.global_transform.is_equal_approx(original),"Draw-in seats the workpiece while retaining the target pose")
	await frames(4)
	var relative := seat.global_transform.affine_inverse()*plate.global_transform
	actor.camera.look_at(plate.global_position+plate.global_basis.x*.07)
	result = tool.use(actor.camera,actor)
	var link := fasteners.between(plate,seat)
	check(result.begins_with("INSTALLED") and link.bolts.size()==2 and tool.rounds.size()==magazine-2
		and (seat.global_transform.affine_inverse()*plate.global_transform).is_equal_approx(relative),
		"Second trigger reinforces the same island at its existing pose: "+result)

func photo(filename: String, point: Vector3, offset: Vector3, show_controls: bool) -> void:
	var ui: CanvasLayer=facility.get_node("InteractionUI")
	var camera:=Camera3D.new()
	facility.add_child(camera)
	camera.fov=48.0
	camera.global_position=point+offset
	camera.look_at(point)
	camera.make_current()
	ui.visible=show_controls
	RenderingServer.render_loop_enabled=true
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp("res://docs/rd022c/"+filename,false,.91)==OK,"Capture "+filename)
	RenderingServer.render_loop_enabled=false
	actor.camera.make_current()
	camera.queue_free()
	ui.show()
