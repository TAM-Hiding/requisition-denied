extends SceneTree
## Exercise normal grabs, input handlers, contact geometry and swept previews.
var world: Node3D
var actor: OtisController
var p: PrecisionPlacement
var ui: CanvasLayer
var support: InteractableObject
var failed := 0
var checks := 0
var out_dir := OS.get_environment("RD022B_ALIGNMENT_FRAMES")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)

func frames(count: int) -> void:
	for tick in count: await physics_frame

func key(code: Key, pressed := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	ui.handle_placement_controls(event)

func stock(recipe: String, pose: Transform3D) -> InteractableObject:
	var supply: ScrapSupply = world.scrap_supply
	for entry: Dictionary in supply.catalog + supply.vehicle_catalog:
		if entry.recipe == recipe:
			var item := supply.create_article(entry,supply.next_id,pose)
			item.gravity_scale = 0
			item.linear_velocity = Vector3.ZERO
			world.fastening.sync_body_transform(item)
			return item
	return null

func set_eye(eye: Vector3, at: Vector3) -> void:
	actor.global_position = eye-actor.camera.position
	actor.camera.look_at(at, Vector3.UP if absf(eye.direction_to(at).y) < 0.97 else Vector3.BACK)
	world.fastening.sync_body_transform(actor)

func photo(label: String, subject: Vector3, offset: Vector3, controls := false) -> void:
	if out_dir.is_empty() or DisplayServer.get_name() == "headless": return
	var camera := Camera3D.new()
	camera.fov = 42
	world.add_child(camera)
	camera.global_position = subject + offset
	camera.look_at(subject)
	camera.make_current()
	ui.visible = controls
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_webp(out_dir.path_join(label+".webp"),false,0.91)
	actor.camera.make_current()
	ui.show()
	camera.queue_free()

func sample_update(label: String) -> void:
	if OS.get_environment("RD022B_ALIGNMENT_TIMING").is_empty(): return
	var elapsed: Array[int] = []
	for i in 420:
		var start := Time.get_ticks_usec()
		p.update_preview(1.0/60)
		if i >= 20: elapsed.append(Time.get_ticks_usec()-start)
	elapsed.sort()
	print("Complete preview / %s / 400 updates: median %d us, p95 %d us" % [label,elapsed[200],elapsed[380]])

func hud_photo() -> void:
	if out_dir.is_empty() or DisplayServer.get_name() == "headless": return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	RenderingServer.render_loop_enabled = false
	await frames(215)
	RenderingServer.render_loop_enabled = true
	ui._physics_process(1.0/60)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_webp(out_dir.path_join("controls.webp"),false,0.91)

func face_trial(label: String, recipe: String, face_up: bool, vertical := false) -> void:
	var frame := Basis(Vector3.UP,0.42)
	if vertical: frame *= Basis(Vector3.RIGHT,PI/2)
	var at := Vector3(0.3,1.55,16.5)
	support = stock("flat_plate_750mm",Transform3D(frame,at))
	support.freeze = true
	var normal := frame.y * (1.0 if face_up else -1.0)
	var aim := at + normal*0.009
	var eye := aim + normal*0.60 + frame.x*0.92
	var part := stock(recipe,Transform3D(Basis.IDENTITY,at+normal*0.42))
	var mate := p.alignment.mount_face(part,normal)
	check(not mate.is_empty(),label+" has a physical mounting interface.")
	var turn := Basis(Quaternion(Vector3(mate.normal),-normal)) if Vector3(mate.normal).dot(-normal)>-0.999 else Basis(Vector3.RIGHT,PI)
	var angled := Basis(frame.x,deg_to_rad(13))*turn
	part.global_transform = Transform3D(angled,aim+normal*0.17-angled*Vector3(mate.point))
	world.fastening.sync_body_transform(part)
	var first := part.get_node("CollisionShape3D") as CollisionShape3D
	set_eye(eye,first.global_position)
	check(p.begin_world(part),label+" can be selected through the real grab entry point: "+p.last_grab_feedback)
	if not p.is_active():
		part.queue_free()
		support.queue_free()
		await frames(1)
		return
	set_eye(eye,aim)
	key(KEY_J)
	check(p.alignment.mode == PlacementAlignment.Mode.FACE,label+" accepts a visible, reachable support face: "+p.last_grab_feedback)
	if label == "above-deck":
		# Oblique sight reaches the selected deck beside the narrow crossbar.
		# The wider battery must nevertheless stop on that intervening solid.
		var barrier := stock("flat_bar_320mm",Transform3D(frame*Basis(Vector3.UP,PI/2),aim+normal*0.085))
		barrier.freeze = true
		var clear_path := true
		for tick in 90:
			p.update_preview(1.0/60)
			clear_path = clear_path and p._clearance.release_clear(part.global_transform)
		var stopped_gap := (part.to_global(mate.point)-aim).dot(normal)
		check(clear_path and stopped_gap > 0.082 and p.alignment.mode == PlacementAlignment.Mode.FACE,
			"A visible, selected target cannot pull a battery through an intervening crossbar (%.1f mm)." % (stopped_gap*1000))
		barrier.queue_free()
		await frames(2)
	for tick in 90:
		p.update_preview(1.0/60)
	var angular := rad_to_deg((part.global_basis*Vector3(mate.normal)).angle_to(-normal))
	var gap := (part.to_global(mate.point)-aim).dot(normal)
	print(label," face error ",angular," deg; gap ",gap*1000," mm; ",p.alignment.feedback)
	check(angular < 0.3 and gap >= 0 and gap <= 0.001 and p.valid,label+" aligns against the correct side without penetration.")
	var old := part.global_position
	var slide := frame.x * -0.10
	set_eye(eye+slide,aim+slide)
	for tick in 45: p.update_preview(1.0/60)
	check((part.global_position-old).distance_to(slide)<0.01,label+" follows a chosen tangential slide.")
	var heading := part.global_basis.x
	p.set_rotating(true)
	p.rotate_from_mouse(Vector2(29,0))
	for tick in 40: p.update_preview(1.0/60)
	p.set_rotating(false)
	for tick in 35: p.update_preview(1.0/60)
	check(heading.angle_to(part.global_basis.x) > 0.08 and (part.global_basis*Vector3(mate.normal)).angle_to(-normal)<0.012,
		label+" changes twist around the selected normal with middle mouse.")
	if label == "above-deck":
		sample_update("mating face")
		await hud_photo()
	await photo(label,aim+slide+normal*0.07,normal*0.36+frame.x*0.78+frame.z*0.70)
	check(p.alignment.mode == PlacementAlignment.Mode.FACE and not part.fastened,label+" alignment never installs a bolt.")
	p.cancel()
	part.queue_free()
	support.queue_free()
	await frames(2)

func squaring_trial() -> void:
	var frame := Basis(Vector3.UP,deg_to_rad(31))
	var flat := Basis(Vector3.RIGHT,PI/2)
	var expected := frame * flat
	var at := Vector3(0.3,1.55,16.5)
	support = stock("flat_plate_750mm",Transform3D(frame,at))
	var backing := stock("flat_bar_320mm",Transform3D(expected,at+frame.x*0.18-Vector3.UP*0.018))
	var bolt := world.fastening.create_round(FasteningTool.GRADES[1]) as InstalledFastener
	var issue: String = world.fastening.install(bolt,at+frame.x*0.18+Vector3.UP*0.08,Vector3.DOWN,0.25)
	check(issue.is_empty() and support.assembly_root() == backing.assembly_root(),"The rotated reference is a real two-part bolted assembly: "+issue)
	support.assembly_root().freeze = true
	var part := stock("flat_bar_320mm",Transform3D(frame * Basis(Vector3.UP,deg_to_rad(3.7))*flat,at+Vector3.UP*0.17))
	var eye := at+Vector3(0.38,0.75,0.32)
	set_eye(eye,part.global_position)
	check(p.begin_world(part),"Physical flat stock can be held for local squaring.")
	set_eye(eye,at+Vector3.UP*0.009)
	var initial := part.global_basis
	for tick in 8: p.update_preview(1.0/60)
	check(p.alignment.mode == PlacementAlignment.Mode.FREE and part.global_basis.is_equal_approx(initial),"Unassisted orientation is the default for a fresh grab.")
	sample_update("free")
	key(KEY_B)
	for tick in 30: p.update_preview(1.0/60)
	check(part.global_basis.get_rotation_quaternion().angle_to(expected.get_rotation_quaternion()) < 0.005 and "SQUARE" in p.alignment.feedback,"Near-square stock captures the target's 31° assembly frame.")
	sample_update("squaring")
	key(KEY_CTRL)
	part.global_basis = frame * Basis(Vector3.UP,deg_to_rad(5.5)) * flat
	var deliberate := part.global_basis
	for tick in 10: p.update_preview(1.0/60)
	check(part.global_basis.is_equal_approx(deliberate) and p.alignment.feedback == "FREE","Held Ctrl bypasses the active correction.")
	key(KEY_CTRL,false)
	for tick in 20: p.update_preview(1.0/60)
	check(part.global_basis.get_rotation_quaternion().angle_to(expected.get_rotation_quaternion()) < 0.005,
		"A previously captured square holds through the 5.5° hysteresis band.")
	part.global_basis = frame * Basis(Vector3.UP,deg_to_rad(22)) * Basis(Vector3.RIGHT,deg_to_rad(3)) * flat
	for tick in 25: p.update_preview(1.0/60)
	check((-part.global_basis.z).angle_to(Vector3.UP)<0.004 and rad_to_deg(part.global_basis.x.angle_to(frame.x))>21 and "PARALLEL" in p.alignment.feedback,
		"A deliberately angled crossmember becomes parallel without losing its 22° yaw.")
	var legacy := p.mechanical_settings.values.duplicate(true)
	legacy.erase("alignment")
	check(p.mechanical_settings.apply(legacy).is_empty() and p.mechanical_settings.values.alignment.capture_degrees == 4.0,"Earlier settings acquire a four-degree capture band.")
	p.mechanical_settings.values.alignment.enabled = false
	part.global_basis = initial
	for tick in 12: p.update_preview(1.0/60)
	check(part.global_basis.is_equal_approx(initial),"The persistent setting disables correction even in a held gesture.")
	p.mechanical_settings.values.alignment.enabled = true
	key(KEY_B)
	# The underside is visible to the operator from here but the part is
	# still on top of the sheet. The opposite half-space must be rejected.
	set_eye(at+Vector3(0.45,-0.65,0.18),at-Vector3.UP*0.009)
	key(KEY_J)
	check(p.alignment.mode == PlacementAlignment.Mode.FREE,"A reachable underside cannot acquire a part through the deck.")
	var safe := true
	for tick in 45:
		p.update_preview(1.0/60)
		safe = safe and p._clearance.release_clear(part.global_transform)
	check(safe and part.global_position.y >= at.y,"Ordinary release and swept motion still respect the intervening plate.")
	p.cancel()
	world.fastening.remove(bolt)
	backing.queue_free()
	part.queue_free()
	support.queue_free()
	await frames(2)

func frame_trial() -> void:
	var frame := Basis(Vector3.UP,deg_to_rad(31))
	var across := frame * Basis(Vector3.UP,PI/2)
	var flat := Basis(Vector3.RIGHT,PI/2)
	actor.locomotion.request_posture(OtisLocomotion.Posture.CROUCHING)
	actor.camera.position = actor.locomotion.tuning.crouch_eye
	var at := Vector3(-0.8,1.175,16.2)
	var bench := Node3D.new()
	world.add_child(bench)
	bench.global_position = at-Vector3.UP*0.009
	world.box(bench,"Work surface",Vector3(2.15,0.06,1.80),Vector3.DOWN*0.03,FacilityPalette.get_surface("olive"),true)
	for x in [-0.91,0.91]:
		for z in [-0.74,0.74]:
			world.box(bench,"Bench leg",Vector3(0.05,1.106,0.05),Vector3(x,-0.613,z),FacilityPalette.get_surface("graphite"),true)
	var parts: Array[InteractableObject] = []
	var bolts: Array[InstalledFastener] = []
	for side in [-1.0,1.0]:
		parts.append(stock("flat_bar_1250mm",Transform3D(frame*flat,at + frame.z*side*0.24)))
	parts.append(stock("flat_bar_650mm",Transform3D(across*flat,at-frame.x*0.45+Vector3.UP*0.018)))
	for z in [-0.24,0.24]:
		var bolt: InstalledFastener = world.fastening.create_round(FasteningTool.GRADES[1])
		var issue: String = world.fastening.install(bolt,at-frame.x*0.45+frame.z*z+Vector3.UP*0.12,Vector3.DOWN,0.25)
		check(issue.is_empty(),"Fixture connection seats the existing frame: "+issue)
		if issue.is_empty(): bolts.append(bolt)
	var held_at := at+frame.x*0.45+Vector3.UP*0.025
	var crossmember := stock("flat_bar_650mm",Transform3D(across*Basis(Vector3.UP,deg_to_rad(3.7))*flat,held_at))
	parts.append(crossmember)
	var target_rail := at+frame.x*0.45+frame.z*0.24+Vector3.UP*0.009
	var eye := held_at + target_rail.direction_to(held_at)*1.18
	set_eye(eye,held_at)
	check(p.begin_world(crossmember),"Grab the front crossmember off the rotated frame: "+p.last_grab_feedback)
	if p.is_grabbing():
		set_eye(eye,target_rail)
		key(KEY_B)
		for tick in 60: p.update_preview(1.0/60)
		var error := absf(90.0-rad_to_deg(parts[0].global_basis.x.angle_to(crossmember.global_basis.x)))
		check(error < 0.05 and "SQUARE" in p.alignment.feedback,"Fourth member squares to the fabricated rails: "+p.alignment.feedback)
		print("Rotated frame member error before 3.7°, after %.4f°" % error)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		ui._physics_process(1.0/60)
		await photo("frame-square",at,Vector3(0.28,1.61,1.12),true)
		check(p.confirm(),"The square preview releases normally before fastening.")
		for z in [-0.24,0.24]:
			var bolt: InstalledFastener = world.fastening.create_round(FasteningTool.GRADES[1])
			var issue: String = world.fastening.install(bolt,at+frame.x*0.45+frame.z*z+Vector3.UP*0.12,Vector3.DOWN,0.25)
			check(issue.is_empty(),"Player fastening closes the square frame: "+issue)
			if issue.is_empty(): bolts.append(bolt)
		check(parts[0].assembly_root() == crossmember.assembly_root() and bolts.size()==4,"Four retained cross-joint bolts join the custom frame.")
		await photo("frame-bolted",at,Vector3(0.28,1.61,1.12))
	for idx in range(bolts.size()-1,-1,-1):
		world.fastening.remove(bolts[idx])
	for part in parts: part.queue_free()
	bench.queue_free()
	actor.locomotion.request_posture(OtisLocomotion.Posture.STANDING)
	actor.camera.position = actor.locomotion.tuning.standing_eye
	await frames(2)

func run() -> void:
	if not out_dir.is_empty(): DirAccess.make_dir_recursive_absolute(out_dir)
	world = preload("res://scenes/facility.tscn").instantiate()
	world.load_approved_layout = false
	root.add_child(world)
	current_scene = world
	actor = world.get_node("Otis")
	p = actor.placement
	ui = world.get_node("InteractionUI")
	await frames(4)
	actor.set_physics_process(false)
	p.set_physics_process(false)
	await frame_trial()
	await squaring_trial()
	await face_trial("above-deck","veh_battery_1",true)
	await face_trial("underside","veh_wheel_1_left",false)
	await face_trial("vertical","veh_eye",true,true)
	await face_trial("flat-stock","flat_bar_320mm",true)
	print("RD-022B placement alignment: %d checks, %d failures" % [checks,failed])
	world.queue_free()
	await frames(2)
	quit(1 if failed else 0)
