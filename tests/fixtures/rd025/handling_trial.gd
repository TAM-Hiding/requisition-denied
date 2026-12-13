extends "res://tests/fixtures/rd025/operator_trial.gd"
## Independent desktop handling trials. Staging ends before mark("begin").
## All subsequent motion comes from the normal pilot input and rigid body.
var caption: Label
var max_spin := 0.0

func run() -> void:
	record="--record" in OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled=record
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--case="): scenario=arg.trim_prefix("--case=")
	facility=preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed=42
	root.add_child(facility)
	current_scene=facility
	while not facility.world_ready: await physics_frame
	actor=facility.get_node("Otis")
	hall=facility.get_node("EngineeringTestHall")
	ui=facility.get_node("InteractionUI")
	remote=ui.probe_remote
	facility.get_node("FacilityAudio").cue_started.connect(on_sound)
	probe=facility.scrap_supply.dispense_probe()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	ui.application_focused=true
	await stage_carried_probe()
	if await enter_pilot():
		var layer:=CanvasLayer.new()
		layer.layer=90
		facility.add_child(layer)
		caption=Label.new()
		layer.add_child(caption)
		caption.position=Vector2(25,75)
		caption.add_theme_font_size_override("font_size",21)
		caption.add_theme_constant_override("outline_size",4)
		match scenario:
			"passage": await confined_passage()
			"loop": await looping()
			"wallroll": await wall_contact(false)
			"walk": await wall_walk(false)
			"jump": await wall_walk(true)
			"scramble": await wall_contact(true)
			_: check(false,"Unknown operator handling trial")
	release_keys()
	print("OP01 HANDLING ",scenario," ",JSON.stringify(marks)," checks=",checks," failures=",failures)
	facility.queue_free()
	await frames(3)
	quit(int(failures>0))

func stage_probe(local: Vector3) -> void:
	probe.global_transform=Transform3D(Basis.IDENTITY,hall.to_global(local))
	probe.linear_velocity=Vector3.ZERO
	probe.angular_velocity=Vector3.ZERO
	facility.fastening.sync_body_transform(probe)
	await frames(6)

func title(note: String) -> void:
	caption.text=note

func confined_passage() -> void:
	var entry:=ScrapCatalog.industrial_entries()[2]
	var supply: ScrapSupply=facility.scrap_supply
	for x: float in [-1.105,-.895]:
		var pose:=Transform3D(Basis(Vector3.UP,PI*.5),hall.to_global(Vector3(x,.157,12)))
		supply.create_article(entry,supply.next_id,pose)
	await frames(30)
	await stage_probe(Vector3(-1,.155,20))
	title("Shift + W  ·  two W12 beams, 201 mm between webs")
	mark("begin")
	await frames(22)
	set_key(KEY_SHIFT,true)
	set_key(KEY_W,true)
	var peak:=0.0
	var in_section:=0
	var top_speed_inside:=0.0
	var start:=probe.global_position
	for i in 94:
		await physics_frame
		var local:=hall.to_local(probe.global_position)
		peak=maxf(peak,probe.linear_velocity.length())
		if absf(local.z-12)<4.54 and absf(local.x+1)<.1 and absf(local.y-.155)<.13:
			in_section+=1
			top_speed_inside=maxf(top_speed_inside,probe.linear_velocity.length())
		if local.z<6.0: break
	set_key(KEY_W,false)
	set_key(KEY_SHIFT,false)
	var end_local:=hall.to_local(probe.global_position)
	title("Release  ·  bounded braking beyond the opening")
	await frames(34)
	check(in_section>24 and end_local.z<7.4 and top_speed_inside>12,"Boost passes the full industrial stock section")
	check(probe.linear_velocity.length()<.55 and probe.global_position.distance_to(start)>12,"Brake after clearing the far end")
	marks.passage={"inside_ticks":in_section,"peak_mps":peak,"inside_mps":top_speed_inside,"exit_z":end_local.z}
	mark("end")

func looping() -> void:
	await stage_probe(Vector3(0,3,14))
	title("FPV  ·  a complete pitch loop")
	mark("begin")
	await frames(20)
	var start:=remote.camera.global_basis
	var min_up:=1.0
	var max_step:=0.0
	var prior:=start
	var low:=probe.global_position.y
	var high:=low
	var inverted_speed:=0.0
	set_key(KEY_W,true)
	await frames(18)
	for i in 120:
		mouse(Vector2(0,-TAU/(120.0*actor.mouse_sensitivity)))
		await physics_frame
		var pose:=remote.camera.global_basis
		high=maxf(high,probe.global_position.y)
		if pose.y.dot(start.y)<-.95:
			inverted_speed=maxf(inverted_speed,probe.linear_velocity.dot(-pose.z))
		min_up=minf(min_up,pose.y.dot(start.y))
		max_step=maxf(max_step,pose.get_rotation_quaternion().angle_to(prior.get_rotation_quaternion()))
		prior=pose
	set_key(KEY_W,false)
	check(high-low>2.8 and inverted_speed>3.0,"Optical-forward thrust carries the rigid body up and across the inverted portion")
	# Runtime presentation updates once per rendered frame.
	await frames(4)
	var finish:=remote.camera.global_basis
	check(min_up<-.985 and finish.y.dot(start.y)>.98,"Full loop crosses inverted and returns upright")
	title("Wheel tilt  ·  intentional optical bank")
	for i in 6:
		mouse_button(MOUSE_BUTTON_WHEEL_RIGHT,true)
		mouse_button(MOUSE_BUTTON_WHEEL_RIGHT,false)
		await frames(5)
	await frames(20)
	var rolled:=remote.camera.global_basis
	check(absf(rolled.x.dot(start.y))>.08,"Wheel tilt banks the actual optical camera")
	var before:=probe.global_position
	title("RMB  ·  climb relative to gravity while banked")
	await altitude(MOUSE_BUTTON_RIGHT,15,true)
	await frames(20)
	check(probe.global_position.y>before.y+.1,"RMB climbs relative to gravity through bank")
	marks.orbit={"inverted_up_dot":min_up,"loop_end_dot":finish.y.dot(start.y),"height_gain_m":high-low,"inverted_forward_mps":inverted_speed,"max_step_deg":rad_to_deg(max_step),
		"roll_deg":rad_to_deg(acos(clampf(rolled.x.dot(start.x),-1,1))),"gravity_rise_m":probe.global_position.y-before.y}
	mark("end")

func wall_walk(jump: bool) -> void:
	await stage_probe(Vector3(9.01,.78,10.4))
	tap(KEY_C)
	tap(KEY_E)
	await frames(75)
	print("Wall approach ", probe.mode, " ", probe.status, " local ",hall.to_local(probe.global_position)," feet ",probe.shell.deploy)
	if not check(probe.mode=="surface" and probe.up_normal.x<-.9,"Physical feet attach to right Hall wall"): return
	# Aim into the wall. Forward becomes a climb in the surface tangent frame.
	mouse(Vector2(deg_to_rad(18.0)/actor.mouse_sensitivity,0))
	await frames(12)
	title("W  ·  climb the Hall wall")
	mark("begin")
	var start:=probe.global_position
	set_key(KEY_W,true)
	await frames(80)
	var foot_speed:=probe.linear_velocity.length()
	var elevation:=probe.global_position.y-start.y
	check(probe.mode=="surface" and elevation>.7 and foot_speed>.64,"Rapid wall traversal keeps the feet engaged")
	marks.wall={"rise_m":elevation,"speed_mps":foot_speed,"step_cues":emitted.get("probe_tick",0)}
	if jump:
		var outward:=probe.up_normal
		var origin:=probe.global_position
		var along:=probe.linear_velocity.dot(Vector3.UP)
		title("Space  ·  jump outward from the moving wall climb")
		tap(KEY_SPACE)
		await frames(1)
		var launch:=probe.linear_velocity
		set_key(KEY_W,false)
		await frames(9)
		var clearance: float=(probe.global_position-origin).dot(outward)
		check(probe.mode=="flight" and launch.dot(outward)>.8 and clearance>.07,"Space launches along the wall normal")
		check(launch.y>along-.4,"Jump preserves running velocity")
		title("RMB  ·  redirect into flight")
		await altitude(MOUSE_BUTTON_RIGHT,20,true)
		await frames(20)
		marks.jump={"outward_mps":launch.dot(outward),"up_mps":launch.y,"normal_clearance_m":clearance}
	else:
		set_key(KEY_W,false)
		await frames(20)
	mark("end")

func wall_contact(failed_nest: bool) -> void:
	await stage_probe(Vector3(8.96,1.35,11.2))
	tap(KEY_C)
	title("W + D  ·  drive tangentially against the wall")
	mark("begin")
	await frames(18)
	set_key(KEY_W,true)
	set_key(KEY_D,true)
	var contact_ticks:=0
	var before:=probe.global_position
	var peak:=0.0
	for i in 24:
		await physics_frame
		var wall_distance: float=9.144-hall.to_local(probe.global_position).x
		if wall_distance<.065: contact_ticks+=1
		if i==0: check(not probe.lock_rotation,"Ordinary dropped equipment retains physical shell rotation during flight")
		max_spin=maxf(max_spin,probe.angular_velocity.length())
		peak=maxf(peak,probe.linear_velocity.length())
	check(contact_ticks>3 and max_spin>3,"Shell rolls from actual Hall wall contact during flight")
	if failed_nest:
		var prior_speed:=probe.linear_velocity.length()
		var prior_spin:=probe.angular_velocity.length()
		title("N  ·  feet scramble against the moving wall contact")
		tap(KEY_N)
		var max_extension:=0.0
		for i in 11:
			await physics_frame
			max_extension=maxf(max_extension,probe.shell.deploy)
		check(remote.active() and probe.mode=="flight" and probe.support==null and max_extension>.18,"Refused Nest shows feet and retains remote ownership")
		check(probe.linear_velocity.length()>.6 and probe.angular_velocity.length()>2,"Failed attempt preserves tangible movement and rotation")
		set_key(KEY_W,false)
		set_key(KEY_D,false)
		title("Release input  ·  allow the probe to settle")
		await frames(100)
		title("E  ·  attach successfully after settling")
		mouse(Vector2(PI/(2.0*actor.mouse_sensitivity),0))
		await frames(3)
		tap(KEY_E)
		await frames(85)
		check(remote.active() and probe.mode=="surface" and probe.shell.deploy>.85,"Successful attachment after a failed Nest on the same body")
		marks.failed={"entry_mps":prior_speed,"entry_radps":prior_spin,"max_extension":max_extension,"recovered":probe.mode}
	else:
		await frames(35)
		set_key(KEY_W,false)
		set_key(KEY_D,false)
		await frames(22)
	marks.rolling={"peak_radps":max_spin,"contact_ticks":contact_ticks,"peak_mps":peak,"travel_m":probe.global_position.distance_to(before)}
	mark("end")
