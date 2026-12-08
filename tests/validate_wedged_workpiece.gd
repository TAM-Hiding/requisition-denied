extends SceneTree
## Both fixtures run identically for before/after measurements. The stacked
## plate load isolates the infinite support, then the wheel chassis exercises
## the player's operating space, real controls, obstruction and withdrawal.
var failures := 0
var checks := 0
var f: Node3D
var actor: OtisController
var p: PrecisionPlacement
var s: ScrapSupply
var system: FasteningSystem
var metrics := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	f = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(f)
	current_scene = f
	actor = f.get_node("Otis")
	p = actor.placement
	s = f.get("scrap_supply")
	system = f.get("fastening")
	if OS.get_cmdline_user_args().has("--capture"):
		RenderingServer.render_loop_enabled = false
	await frames(10)
	await falling_deck()
	await twin_support_release()
	await under_cart()
	print("WEDGE METRICS ", JSON.stringify(metrics))
	print("RD-022B held workpiece: %d checks, %d failures"%[checks,failures])
	f.queue_free()
	await frames(2)
	quit(1 if failures else 0)

func falling_deck() -> void:
	var here := Vector3(2,0.65,2)
	actor.global_position = Vector3(2,0.02,3.65)
	var battery := s.create_article(VehicleCatalog.by_recipe("veh_battery_1"),s.next_id,Transform3D(Basis.IDENTITY,here))
	battery.gravity_scale = 0
	await frames(5)
	actor.camera.look_at(battery.global_position+Vector3.UP*0.07)
	check(p.begin_world(battery), "Grab the actual Stage-I battery")
	p.pin_workpiece()
	var deck := s.create_article(s.catalog[16],s.next_id,Transform3D(Basis.IDENTITY,here+Vector3.UP*0.45))
	var cap := s.create_article(s.catalog[16],s.next_id,Transform3D(Basis.IDENTITY,deck.global_position+Vector3.UP*s.catalog[16].size.y))
	system.sync_body_transform(deck)
	system.sync_body_transform(cap)
	var bolt := system.create_round(FasteningTool.GRADES[1])
	check(system.install(bolt,cap.global_position+Vector3.UP*0.15,Vector3.DOWN,0.5).is_empty(),"Join both manufactured 45.57 kg plates")
	var body := deck.assembly_root() as InteractableObject
	var speed := 0.0
	var spin := 0.0
	var max_accel := 0.0
	var release_speed := 0.0
	var previous := body.linear_velocity
	var held := true
	p.set_input_suspended(true)
	for tick in 90:
		await physics_frame
		speed = maxf(speed,body.linear_velocity.length())
		spin = maxf(spin,body.angular_velocity.length())
		max_accel = maxf(max_accel,(body.linear_velocity-previous).length()*60.0)
		previous = body.linear_velocity
		if held and not p.is_grabbing(): release_speed = battery.linear_velocity.length()
		held = p.is_grabbing()
	p.set_input_suspended(false)
	metrics.falling = {"root_height_m":body.global_position.y,"still_held":held,"root_mass_kg":body.mass,
		"peak_speed_mps":speed,"peak_spin_radps":spin,"peak_accel_mps2":max_accel,
		"peak_translation_j":0.5*body.mass*speed*speed,"first_dynamic_speed_mps":release_speed}
	check(not held and body.global_position.y < 0.35 and battery.support_carrier == null and not battery.freeze,
		"Incoming overweight deck dislodges the battery and falls under gravity")
	check(battery.collision_layer == 1 and battery.collision_mask == 1 and deck.fastened and cap.fastened,
		"Release restores normal collisions while the load retains its joint")
	check(speed < 4.7 and spin < 0.55,"Free fall and natural floor impact remain bounded")
	if held: p.confirm()
	await frames(60)
	check(body.linear_velocity.length()<0.10,"Both original articles settle after release")
	system.remove(bolt)
	for part in [battery,deck,cap]: part.queue_free()
	await frames(4)

func twin_support_release() -> void:
	# Two real bars under opposite edges of a battery's mounting flange.
	# Freeze the jigs for these contact observations, then restore dynamics.
	var center:=Vector3(2.0,0.72,2.0)
	var stock: Dictionary=s.catalog[0]
	var supports: Array[InteractableObject]=[]
	for z: float in [-.1,.1]:
		var at:=center+Vector3(0,-float(stock.size.y)*.5,z)
		var bar:=s.create_article(stock,s.next_id,Transform3D(Basis.IDENTITY,at))
		bar.freeze=true
		supports.append(bar)
	var battery:=s.create_article(VehicleCatalog.by_recipe("veh_battery_2"),s.next_id,Transform3D(Basis.IDENTITY,center+Vector3.UP*.008))
	battery.gravity_scale=0
	actor.global_position=Vector3(2,.02,3.65)
	await frames(3)
	actor.camera.look_at(battery.global_position+Vector3.UP*.08)
	check(p.begin_world(battery),"Grab Stage-II pack resting on two distinct flange supports")
	if p.is_grabbing():
		var owners:={}
		for shape in p._clearance.shapes:
			for hit in p._clearance.space.intersect_shape(p._clearance.query(battery.global_transform,1,.001,shape),16):
				if hit.collider in supports: owners[hit.collider]=true
		check(owners.size()==2 and p.confirm(),"Release while the mounting flange contacts both distinct supports")
		if p.is_grabbing(): p.cancel()
		check(not battery.fastened and battery.linear_velocity.is_zero_approx(),"Two-face release adds no artificial velocity or connection")
	battery.queue_free()
	for bar in supports: bar.queue_free()
	await frames(3)

func aim_motion(at: Vector3) -> void:
	actor.camera.look_at(at)
	p.distance = actor.camera.global_position.distance_to(at)

func under_cart() -> void:
	var builder: RefCounted = load("res://tests/fixtures/rd022b/custom_vehicle.gd").new()
	var hall: Node3D = f.get_node("EngineeringTestHall")
	var origin := hall.to_global(Vector3(2,0.015,6))
	var cart: Dictionary = await builder.build(f,origin)
	check(cart.ok,"Fabricate the wheel, crossmember, rail and deck chassis: "+cart.get("error",""))
	if not cart.ok: return
	var battery: InteractableObject = cart.batteries[0]
	for bolt: InstalledFastener in cart.bolts:
		if bolt.a == battery or bolt.b == battery:
			check(system.remove(bolt),"Remove the real underdeck battery bolt")
	await frames(80)
	var deck: InteractableObject = cart.plates[1]
	var body := deck.assembly_root() as InteractableObject
	var initial := body.global_transform
	var highest := initial.origin.y
	var top_spin := 0.0
	var top_speed := 0.0
	var top_accel := 0.0
	var previous := body.linear_velocity
	var impulse := 0.0
	var has_budget := "contact_impulse_ns" in p
	actor.global_position = origin+Vector3(0,0,1.55)
	battery.global_transform = Transform3D(Basis(Vector3.RIGHT,PI),origin+Vector3(0,.43,.86))
	system.sync_body_transform(battery)
	actor.camera.look_at(battery.global_position-Vector3.UP*0.04)
	check(p.begin_world(battery),"Re-grab detached Stage-II battery at opening: "+p.last_grab_feedback)
	if not p.is_grabbing(): return
	for phase in [Vector3(0,.43,.23),Vector3(0,.76,.23),Vector3(0,.76,.23),Vector3(0,.40,.27),Vector3(0,.40,1.0)]:
		aim_motion(origin+phase)
		for tick in 28:
			if phase.y>.7 and tick==10:
				p.set_rotating(true)
				p.rotate_from_mouse(Vector2(95,60))
			if tick==18: p.set_rotating(false)
			await physics_frame
			highest=maxf(highest,body.global_position.y)
			top_spin=maxf(top_spin,body.angular_velocity.length())
			top_speed=maxf(top_speed,body.linear_velocity.length())
			top_accel=maxf(top_accel,(body.linear_velocity-previous).length()*60)
			previous=body.linear_velocity
			if has_budget: impulse=maxf(impulse,p.get("contact_impulse_ns"))
		if phase.y>.7 and OS.get_cmdline_user_args().has("--capture"):
			await photograph(body,battery,origin,"pressure")
	if OS.get_cmdline_user_args().has("--capture"):
		await photograph(body,battery,origin,"withdrawal")
	var withdrawn := battery.global_position.z-origin.z
	var grip := p.is_grabbing()
	var release := p.confirm()
	metrics.cart = {"mass_kg":body.mass,"peak_rise_m":highest-initial.origin.y,"peak_speed_mps":top_speed,"peak_accel_mps2":top_accel,
		"peak_spin_radps":top_spin,"peak_applied_ns":impulse,"peak_translation_j":0.5*body.mass*top_speed*top_speed,
		"withdrawn_z":withdrawn,"release_speed_mps":battery.linear_velocity.length(),"released":release}
	check(grip and withdrawn>0.80 and release and not battery.fastened and battery.support_carrier==null,
		"Press, rotate, withdraw, release the original battery without joining it")
	check(highest-initial.origin.y<0.10 and top_spin<1.5 and impulse<12.5,"Live underdeck pressure cannot overturn this custom chassis")
	var pose := battery.global_transform
	actor.camera.look_at(battery.global_position-Vector3.UP*0.04)
	check(p.begin_world(battery) and battery.global_position.distance_to(pose.origin)<0.027,"Safe release allows an immediate second grab")
	p.cancel()

	await anchored_and_suspended(cart,battery)

func anchored_and_suspended(cart: Dictionary, battery: InteractableObject) -> void:
	var rear: InteractableObject = cart.plates.back()
	var mount := StaticBody3D.new()
	mount.name = "Deck service stand"
	var col := CollisionShape3D.new()
	var pad := BoxShape3D.new()
	pad.size = Vector3(.10,.08,.12)
	col.shape = pad
	mount.add_child(col)
	f.add_child(mount)
	mount.global_transform = rear.global_transform.translated_local(Vector3(.06,-.056,.097))
	await frames(2)
	var fixture_bolt := system.create_round(FasteningTool.GRADES[1])
	var ray := rear.to_global(Vector3(.06,.08,.097))
	var issue := system.install(fixture_bolt,ray,-rear.global_basis.y,.22)
	check(issue.is_empty() and rear.assembly_root()==mount,"Secure the actual custom frame to its service stand: "+issue)
	if not issue.is_empty(): return
	await press_under_support(rear,battery,"anchored")
	check(rear.assembly_root()==mount and fixture_bolt.state==InstalledFastener.State.INSTALLED,"Anchored press retains the intentional joint")
	system.remove(fixture_bolt)
	mount.queue_free()
	await frames(3)
	var crane: BridgeCrane=f.get("overhead_crane")
	var first: InteractableObject=cart.eyes[0]
	var second: InteractableObject=cart.eyes[1]
	var pa:=BridgeCrane.eye_marker(first).global_position
	var pb:=BridgeCrane.eye_marker(second).global_position
	var above:=(pa+pb)*.5+Vector3.UP*2.4
	var local:=crane.to_local(above)
	crane.trolley.position=local.x
	crane.bridge.position=local.z
	crane.suspension.height=local.y
	crane.suspension.velocity=0
	crane.suspension.request_height(local.y)
	crane.hook.global_position=above
	crane.hook.linear_velocity=Vector3.ZERO
	crane.hook.angular_velocity=Vector3.ZERO
	system.sync_body_transform(crane.hook)
	await frames(25)
	issue=crane.attach_load(first,pa,second,pb)
	check(issue.is_empty(),"Connect both installed lifting eyes: "+issue)
	if not issue.is_empty(): return
	var previous:=rear.global_position.y
	crane.adjust_hook_steps(9,false)
	await frames(260)
	check(rear.global_position.y>previous+.25,"Hoist raises the test frame clear of the floor")
	await press_under_support(rear,battery,"suspended")
	check(crane.rigged_body()==rear.assembly_root() and crane.rigging.second_length_m>0,
		"Both connected legs survive underdeck manipulation")
	crane.detach_load()

func press_under_support(rear: InteractableObject,battery: InteractableObject,label: String) -> void:
	var deck:=rear.global_position
	actor.global_position=Vector3(deck.x,.04,deck.z+1.4)
	battery.global_transform=Transform3D(Basis(Vector3.RIGHT,PI),deck+Vector3(0,-.14,.41))
	system.sync_body_transform(battery)
	actor.camera.look_at(battery.global_position-Vector3.UP*.055)
	if not p.begin_world(battery):
		check(false,label+" grip: "+p.last_grab_feedback)
		return
	aim_motion(deck+Vector3(0,-.13,.1))
	await frames(22)
	aim_motion(deck+Vector3(0,.09,.10))
	await frames(28)
	# A suspended chassis can swing into the battery during the press. In
	# that case Otis must actually recover the dropped article before the
	# withdrawal and intersection checks, just as in the custom build trial.
	if label == "suspended" and not p.is_grabbing():
		check(p.last_grab_feedback.begins_with("Moving load displaced"), "Only an incoming load can interrupt the press")
		await frames(90)
		actor.global_position = Vector3(battery.global_position.x, .04, battery.global_position.z+.9)
		actor.camera.look_at(battery.to_global(Vector3.UP*.055))
		check(p.begin_world(battery), "Recover displaced battery: "+p.last_grab_feedback)
		if not p.is_grabbing(): return
	aim_motion(deck+Vector3(0,-.25,.78))
	await frames(60)
	var free:=p.is_grabbing() and p.confirm()
	check(free and not battery.fastened,label+" battery withdraws and releases separately: "+p.last_grab_feedback)

	# Inject the overlap that can appear between two solver ticks as a deck
	# moves into the preview. The original real fixed/rigged assembly stays
	# intact while the operator confirms and abandons the trapped battery.
	actor.camera.look_at(battery.global_position - Vector3.UP * .055)
	check(p.begin_world(battery), label + " battery can be gripped again")
	if not p.is_grabbing(): return
	var clear_pose := battery.global_transform
	battery.global_position = rear.global_position
	check(not p.confirm(), label + " actual deck intersection blocks placement")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	check(not p.is_active() and not battery.freeze and battery.support_carrier == null
		and battery.linear_velocity.is_zero_approx(), label + " Escape releases trapped battery without a kick")
	# Return the injected fixture to its previous clear location before the next hoist.
	battery.global_transform = clear_pose
	system.sync_body_transform(battery)
	battery.sleeping = false

func photograph(body: InteractableObject, battery: InteractableObject, origin: Vector3, stage: String) -> void:
	if DisplayServer.get_name()=="headless" or metrics.has(stage): return
	var camera := Camera3D.new()
	f.add_child(camera)
	camera.fov=48
	camera.global_position=origin+(Vector3(1.65,0.49,1.85) if stage=="withdrawal" else Vector3(0.92,0.22,1.32))
	camera.look_at(0.5*(body.global_position+battery.global_position))
	camera.make_current()
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_webp("res://docs/rd022b/underdeck-%s.webp"%stage,0.92)==OK,"Capture the actual obstruction")
	camera.queue_free()
	actor.camera.make_current()
	metrics[stage]=true
	RenderingServer.render_loop_enabled = false
