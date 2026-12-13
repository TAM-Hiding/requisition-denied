extends "res://tests/validate_moving_platforms.gd"
## Deterministic workshop trial. Only fixture staging/camera are scripted; grip
## acquisition goes through the gameplay G action and native surface ray.
var grip: Variant
var ui: Node
var shot := ""
var caption: Label
var worst_palm_error := 0.0
var last_palm_error := 0.0
var camera_offset := Vector3(2.35,.9,2.45)
var observer: Camera3D
var report_rows := {}
var capture := false
var eye_view := false
var force_peak := 0.0
var current_test := ""
var box_color := Color("789093")

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--film="):
			shot=argument.trim_prefix("--film=")
			capture=true
	facility=preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed=42
	root.add_child(facility)
	current_scene=facility
	actor=facility.get_node("Otis")
	crane=facility.overhead_crane
	hall=facility.get_node("EngineeringTestHall")
	ui=facility.get_node("InteractionUI")
	grip=actor.get("physical_grip")
	if grip==null:
		push_error("This checkout lacks Grab V1")
		quit(1)
		return
	if DisplayServer.get_name()=="headless":
		actor.remove_child(actor.locomotion)
		actor.locomotion.free()
		actor.locomotion=HeadlessLocomotion.new()
		actor.add_child(actor.locomotion)
	if capture:
		prepare_camera()
	await frames(10)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	ui.application_focused=true
	if shot in ["","work"]: await grounded()
	if shot=="": await heavy_workpiece()
	if shot in ["","rail"]: await handrail()
	if shot in ["","obstruction"]: await obstruction()
	if shot in ["","vertical"]: await vertical()
	if shot in ["","zero"]: await zero_gravity()
	if shot in ["","beam"]: await suspended()
	if shot in ["","carrier"]: await carrier()
	if capture: RenderingServer.frame_pre_draw.disconnect(film_frame)
	print("RD-024 operator trials ",JSON.stringify(report_rows))
	print("RD-024 physical gameplay: %d checks, %d failures"%[checks,failures])
	facility.queue_free()
	await frames(3)
	quit(int(failures>0))

func prepare_camera() -> void:
	observer=Camera3D.new()
	observer.cull_mask=actor.view_camera.cull_mask
	observer.fov=46
	facility.add_child(observer)
	var overlay := CanvasLayer.new()
	overlay.layer=90
	facility.add_child(overlay)
	caption=Label.new()
	overlay.add_child(caption)
	caption.position=Vector2(26,40)
	caption.add_theme_font_size_override("font_size",25)
	caption.add_theme_constant_override("outline_size",6)
	actor.view_camera.third_person=true
	actor.view_camera.restore_view()
	RenderingServer.frame_pre_draw.connect(film_frame)

func film_frame() -> void:
	if not eye_view:
		var focus:=actor.global_position+Vector3.UP*1.0
		observer.global_position=focus+camera_offset
		observer.look_at(focus)
		observer.make_current()
		actor.get_node("ICF01_Wayfarer").visible=true

func title(message: String) -> void:
	if caption: caption.text=message

func event(code: Key, pressed: bool) -> void:
	var key:=InputEventKey.new()
	key.keycode=code
	key.physical_keycode=code
	key.pressed=pressed
	root.push_input(key,true)

func key_tap(code: Key) -> void:
	event(code,true)
	event(code,false)

func start_grip(point: Vector3) -> bool:
	# Acquisition uses the first-person sightline, including wall clearance.
	# During recording the exterior camera takes over after the grip latches.
	actor.view_camera.third_person=false
	actor.view_camera.restore_view()
	eye_view=true
	actor.camera.look_at(point)
	var hit:=actor.target_hit(false)
	current_test=hit.get("collider").name if hit.get("collider") else "no_target"
	event(KEY_G,true)
	grip.advance(Time.get_ticks_usec()+PrecisionPlacement.HOLD_THRESHOLD_USEC+1000)
	event(KEY_G,false)
	if capture:
		actor.view_camera.third_person=true
		actor.view_camera.restore_view()
	eye_view=false
	if not grip.active: print("Grip declined at ",point," hit ",hit.get("collider")," feedback ",actor.placement.last_grab_feedback)
	return grip.active

func mesh_for(body: PhysicsBody3D, size: Vector3, tint: Color) -> void:
	var mesh:=BoxMesh.new()
	mesh.size=size
	var material:=StandardMaterial3D.new()
	material.albedo_color=tint
	material.metallic=.55
	material.roughness=.42
	mesh.material=material
	var visual:=MeshInstance3D.new()
	visual.mesh=mesh
	body.add_child(visual)

func fixed_beam(at: Vector3, size: Vector3) -> StaticBody3D:
	var body:=StaticBody3D.new()
	var profile:=BoxShape3D.new()
	profile.size=size
	var collider:=CollisionShape3D.new()
	collider.shape=profile
	body.add_child(collider)
	hall.add_child(body)
	body.position=at
	mesh_for(body,size,box_color)
	return body

func samples(ticks: int) -> void:
	for i in ticks:
		var was_active: bool=grip.active
		var previous_force: Vector3=grip.force_n
		await physics_frame
		if was_active and not grip.active:
			print("Dropped ",current_test," tick ",i," reason ",actor.placement.last_grab_feedback," prev N ",previous_force," feet ",actor.global_position," v ",actor.velocity)
		if "--trace" in OS.get_cmdline_user_args() and i%5==0 and grip.active:
			print("TRACE ",current_test," tick=",i," grounded=",actor.is_on_floor()," feet=",actor.global_position," anchor=",grip.anchor()," v=",actor.velocity," force=",grip.force_n)
		if grip.active:
			force_peak=maxf(force_peak,grip.force_n.length())
			last_palm_error=0.0
			for limb in actor.get_node("ICF01_Wayfarer").limbs:
				var palm:=limb.hand.get_node("PrimaryGrip") as Node3D
				last_palm_error=maxf(last_palm_error,palm.global_position.distance_to(grip.hand_point(limb.side)))
			worst_palm_error=maxf(worst_palm_error,last_palm_error)

func restore_camera() -> void:
	actor.camera.rotation=Vector3.ZERO
	if capture:
		actor.view_camera.third_person=true
		actor.view_camera.restore_view()

func grounded() -> void:
	var size:=Vector3(1.4,1.25,.32)
	var stock:=new_stock("Shop fixture",size,28.0,PAD+Vector3.UP*.63)
	mesh_for(stock,size,Color("987e58"))
	await frames(15)
	stand_over(stock.to_global(Vector3(0,-.625,.64)))
	await frames(8)
	title("Hold G  ·  grab the loose workpiece")
	if not start_grip(stock.to_global(Vector3(0,.595,.16))):
		check(false,"Empty-hand G grasps movable ground fixture")
		stock.queue_free()
		return
	var at:=stock.global_position
	Input.action_press("move_forward")
	title("W  ·  push")
	await samples(60)
	Input.action_release("move_forward")
	var pushed:=stock.global_position
	Input.action_press("move_back")
	title("S  ·  pull")
	await samples(60)
	Input.action_release("move_back")
	var pulled:=stock.global_position
	if capture:
		title("First-person contact  ·  both hands on the workpiece")
		actor.view_camera.third_person=false
		actor.view_camera.restore_view()
		eye_view=true
		actor.camera.look_at(grip.anchor())
		await samples(62)
		eye_view=false
		actor.view_camera.third_person=true
		actor.view_camera.restore_view()
	key_tap(KEY_ESCAPE)
	check(not grip.active and stock.state==InteractableObject.State.WORLD and not stock.freeze,"Escape restores normal dynamic workpiece and control")
	check(at.distance_to(pushed)>.08 and pulled.z>pushed.z+.04,"W/S physically push and then pull supported stock")
	report_rows.work={"mass_kg":stock.mass,"push_z_m":pushed.z-at.z,"pull_z_m":pulled.z-pushed.z,"peak_n":force_peak,"final_hand_distance_m":last_palm_error}
	title("Esc  ·  free hands, workpiece stays dynamic")
	await frames(25)
	stock.queue_free()
	await park_actor()

func heavy_workpiece() -> void:
	var stock:=new_stock("Heavy shop fixture",Vector3(1.4,1.25,.32),400,PAD+Vector3.UP*.63)
	await frames(15)
	stand_over(stock.to_global(Vector3(0,-.625,.64)))
	await frames(8)
	if start_grip(stock.to_global(Vector3(0,.595,.16))):
		var before:=stock.global_position
		var stance:=actor.global_position
		force_peak=0
		Input.action_press("move_forward")
		await samples(60)
		Input.action_release("move_forward")
		var travel: float=absf(stock.global_position.z-before.z)
		check(grip.active and travel < absf(report_rows.work.push_z_m),"A matched 400 kg fixture moves less than a 28 kg fixture under forward effort")
		report_rows.heavy={"mass_kg":stock.mass,"push_m":travel,"body_travel_m":actor.global_position.distance_to(stance),"peak_n":force_peak}
		key_tap(KEY_G)
	else: check(false,"Heavy loose stock accepts a grip")
	stock.queue_free()
	await park_actor()

func obstruction() -> void:
	var rail:=fixed_beam(PAD+Vector3.UP*1.58,Vector3(2.8,.12,.12))
	stand_over(rail.global_position + Vector3(-.42,-1.58,.56))
	await frames(15)
	title("Hold G  ·  take the rail")
	if start_grip(rail.to_global(Vector3(-.42,0,.06))):
		var center: Vector3=grip.anchor()
		# The gate sits beside the right palm and blocks further travel along the rail.
		var gate:=fixed_beam(hall.to_local(center+Vector3(.43,-.03,.13)),Vector3(.12,.85,.24))
		title("Shift + D  ·  the gate blocks hand travel")
		Input.action_press("locomotion_sprint")
		Input.action_press("move_right")
		await samples(110)
		var blocked: Vector3=grip.anchor()
		await samples(30)
		Input.action_release("locomotion_sprint")
		Input.action_release("move_right")
		var drift: float=blocked.distance_to(grip.anchor())
		check(grip.active and drift<.003 and grip.status=="Grip travel blocked","Gate blocks continued hand travel on rail")
		title("Esc  ·  cancel the blocked grip")
		key_tap(KEY_ESCAPE)
		check(not grip.active and actor.controls_enabled,"Escape directly cancels an obstructed physical grip")
		report_rows.obstruction={"travel_before_gate_m":center.distance_to(blocked),"last_half_second_m":drift}
		await frames(30)
		gate.queue_free()
	else: check(false,"A reachable rail accepts empty-hand G")
	rail.queue_free()
	await park_actor()

func handrail() -> void:
	var rail:=fixed_beam(PAD+Vector3.UP*2.65,Vector3(2.8,.11,.12))
	var deck:=fixed_beam(PAD+Vector3(0,.47,.53),Vector3(2.8,.94,.90))
	stand_over(deck.to_global(Vector3(-.55,.47,-.06)))
	await frames(20)
	title("Hold G  ·  fixed rail")
	var start:=rail.to_global(Vector3(-.55,0,.06))
	if not start_grip(start):
		check(false,"Reachable fixed handrail latches through G")
		deck.queue_free()
		rail.queue_free()
		return
	deck.queue_free()
	title("Footing removed  ·  grip carries body weight")
	await samples(70)
	check(grip.active and not actor.is_on_floor(),"Grip survives loss of footing")
	if grip.active:
		var hanging_y:=actor.global_position.y
		var hanging_palm:=last_palm_error
		var anchor_before: Vector3=grip.anchor()
		var body_before:=actor.global_position
		Input.action_press("locomotion_sprint")
		Input.action_press("move_right")
		title("Shift + D  ·  traverse the member")
		await samples(100)
		Input.action_release("move_right")
		Input.action_release("locomotion_sprint")
		var anchor_after: Vector3=grip.anchor()
		check(grip.active and anchor_after.x>anchor_before.x+.12 and actor.global_position.x>body_before.x+.05,"Hands and body traverse together")
		var vel:=actor.velocity
		key_tap(KEY_G)
		check(not grip.active and actor.velocity.distance_to(vel)<.001,"Release retains instantaneous body velocity")
		await frames(48)
		check(actor.is_on_floor(),"Ordinary floor contact after release")
		report_rows.handrail={"feet_m":hanging_y,"anchor_travel_m":anchor_before.distance_to(anchor_after),"hanging_hand_distance_m":hanging_palm,
			"release_speed_m_s":vel.length(),"peak_n":force_peak,"final_hand_distance_m":last_palm_error}
	title("G  ·  release to gravity")
	await frames(22)
	rail.queue_free()
	await park_actor()

func vertical() -> void:
	var upright:=fixed_beam(PAD+Vector3.UP*2.25,Vector3(.14,3.8,.11))
	var actor_at:=upright.global_position+Vector3(0,-1.3,.48)
	stand_over(Vector3(actor_at.x,hall.global_position.y,actor_at.z))
	await frames(10)
	var near:=Vector3(upright.global_position.x,actor.global_position.y+1.56,upright.global_position.z+.055)
	title("Shift + W  ·  climb a fixed upright")
	if start_grip(near):
		var before: Vector3=grip.anchor()
		var feet:=actor.global_position.y
		Input.action_press("locomotion_sprint")
		Input.action_press("move_forward")
		await samples(185)
		Input.action_release("locomotion_sprint")
		Input.action_release("move_forward")
		var rise: float=grip.anchor().y-before.y
		check(grip.active and rise>.25 and actor.global_position.y>feet+.04,"Grip traverses vertically and moves Otis up a suitable upright")
		report_rows.vertical={"hand_rise_m":rise,"foot_rise_m":actor.global_position.y-feet,"final_hand_distance_m":last_palm_error}
		key_tap(KEY_ESCAPE)
	else: check(false,"Accessible vertical handhold grasps")
	upright.queue_free()
	await park_actor()

func zero_gravity() -> void:
	var original_gravity:=actor.gravity
	actor.gravity=0
	var rail:=fixed_beam(PAD+Vector3.UP*3.25,Vector3(2.2,.12,.12))
	stand_over(rail.global_position+Vector3(0,-1.55,.57))
	await frames(5)
	title("Zero gravity  ·  fixed handhold")
	if start_grip(rail.global_position+Vector3.BACK*.06):
		var free_before:=actor.global_position
		Input.action_press("move_forward")
		await samples(30)
		Input.action_release("move_forward")
		var body_travel:=free_before.distance_to(actor.global_position)
		check(body_travel>.01,"W produces motion relative to a fixed zero-gravity anchor")
		report_rows.zero_fixed={"body_travel_m":body_travel}
		actor.gravity=original_gravity
		title("Gravity restored  ·  retained rail supports Otis")
		await samples(60)
		check(grip.active and actor.global_position.y>0.60,"Restoring gravity leaves the fixed grip supporting Otis")
		key_tap(KEY_ESCAPE)
		await samples(52)
		check(not grip.active and actor.is_on_floor(),"Escape releases fixed grab into gravity")
	else: check(false,"Zero-gravity handhold established")
	rail.queue_free()
	actor.gravity=0
	var box:=new_stock("Floating section",Vector3(1.3,.15,.15),35,PAD+Vector3.UP*3.25)
	box.gravity_scale=0
	mesh_for(box,Vector3(1.3,.15,.15),box_color)
	stand_over(box.global_position+Vector3(0,-1.45,.57))
	await frames(6)
	title("Zero gravity  ·  free 35 kg workpiece")
	if start_grip(box.global_position+Vector3.BACK*.075):
		var at:=box.global_position
		var before:=actor.global_position
		Input.action_press("move_back")
		await samples(30)
		Input.action_release("move_back")
		var distance:=at.distance_to(box.global_position)
		var body_travel:=before.distance_to(actor.global_position)
		var v1:=actor.velocity
		actor.gravity=original_gravity
		box.gravity_scale=1
		title("Gravity restored  ·  both bodies fall")
		var b0:=box.global_position.y
		var a0:=actor.global_position.y
		await samples(14)
		check(distance>.015 and body_travel>.005,"Both free bodies respond in zero gravity")
		check(actor.global_position.y<a0-.035 and box.global_position.y<b0-.035,"Both bodies lose altitude with restored gravity")
		report_rows.free={"target_displacement_m":distance,"actor_displacement_m":body_travel,"body_speed_m_s":v1.length(),
			"fall_actor_m":a0-actor.global_position.y,"fall_stock_m":b0-box.global_position.y}
		key_tap(KEY_ESCAPE)
		await frames(45)
	else: check(false,"Floating stock can be grasped")
	actor.gravity=original_gravity
	box.queue_free()
	await park_actor()

func suspended() -> void:
	var speeds: Array[float]=[]
	for held: bool in [false,true]:
		var bar:=new_stock("Crane crossmember",Vector3(3,.16,.18),160,PAD+Vector3.UP*.09)
		mesh_for(bar,Vector3(3,.16,.18),box_color)
		await frames(15)
		if not await mount_hook(bar,Vector3.UP*.08):
			bar.queue_free()
			break
		crane.adjust_hook_steps(1.15/crane.hoist_step,false)
		await frames(190)
		var point:=bar.to_global(Vector3(.91,.02,.09))
		stand_over(Vector3(point.x,hall.global_position.y,point.z+.52))
		await frames(8)
		force_peak=0
		if held:
			title("Two-hand grip  ·  steady a suspended 160 kg beam")
			check(start_grip(point),"Acquire actual single-strap suspended beam")
		bar.apply_torque_impulse(Vector3.UP*46.0)
		await samples(40)
		speeds.append(absf(bar.angular_velocity.y))
		if held:
			report_rows.beam={"mass_kg":bar.mass,"applied_yaw_ns_m":46.0,"free_yaw_rad_s":speeds[0],
				"gripped_yaw_rad_s":speeds[-1],"peak_force_n":force_peak,"final_hand_distance_m":last_palm_error}
			check(grip.active and speeds[-1]<speeds[0]*.9,"Idle grounded grip reduces residual beam rotation")
			crane.set_controls(.4,0,false)
			title("Crane travelling  ·  release the moving beam")
			await samples(35)
			var velocity:=actor.velocity
			key_tap(KEY_G)
			check(not grip.active and velocity.distance_to(actor.velocity)<.001,"Moving release preserves character velocity")
			await frames(20)
		crane.clear_controls()
		crane.detach_load()
		bar.queue_free()
		await park_actor()

func carrier() -> void:
	var data:=VehicleReference.build(facility.scrap_supply)
	check(data.ok,"Actual powered vehicle constructed with ordinary fasteners")
	if not data.ok: return
	await frames(40)
	var left: VehicleModule=data.eyes[0]
	var right: VehicleModule=data.eyes[1]
	var midpoint:=BridgeCrane.eye_marker(left).global_position.lerp(BridgeCrane.eye_marker(right).global_position,.5)
	var local:=hall.to_local(midpoint)+Vector3.UP*1.05
	crane.clear_controls()
	crane.trolley.position=local.x
	crane.bridge.position=local.z
	crane.suspension.height=local.y
	crane.suspension.request_height(local.y)
	crane.hook.global_transform=Transform3D(hall.global_basis,hall.to_global(local))
	crane.hook.linear_velocity=Vector3.ZERO
	crane.hook.angular_velocity=Vector3.ZERO
	facility.fastening.sync_body_transform(crane.hook)
	await frames(12)
	var issue:=crane.attach_load(left,left.global_position,right,right.global_position)
	check(issue.is_empty(),"Both lift eyes rigged on the vehicle: "+issue)
	if not issue.is_empty(): return
	crane.adjust_hook_steps(1.0/crane.hoist_step,false)
	await frames(220)
	var deck: InteractableObject=data.plates[2]
	var solver:=deck.assembly_root() as RigidBody3D
	var edge:=deck.to_global(Vector3(0,.014,.20))
	var front:=deck.global_basis.z
	var near:=edge+front*.52
	stand_over(Vector3(near.x,hall.global_position.y,near.z))
	if front.z<0: actor.rotation.y=PI
	await frames(8)
	title("Two lifting eyes  ·  grip the suspended bolted deck")
	if start_grip(edge):
		force_peak=0
		crane.adjust_hook_steps(1.80/crane.hoist_step,false)
		await samples(230)
		var relative:=actor.global_position.y
		check(grip.active and not actor.is_on_floor(),"Hoist can lift Otis through grasped vehicle deck")
		crane.set_controls(.65,0,false)
		await samples(60)
		var velocity:=actor.velocity
		var load_v:=solver.linear_velocity
		key_tap(KEY_G)
		var jump:=velocity.distance_to(actor.velocity)
		check(not grip.active and jump<.002,"No release velocity discontinuity on a moving two-leg carrier")
		await frames(8)
		report_rows.carrier={"mass_kg":solver.mass,"feet_elevation_m":relative,"body_release_m_s":velocity.length(),"load_release_m_s":load_v.length(),
			"release_delta_m_s":jump,"eight_tick_body_x_m_s":actor.velocity.x,"peak_n":force_peak,
			"leg1_n":crane.rigging.first_tension_n,"leg2_n":crane.rigging.second_tension_n}
	else: check(false,"Can grip commissioned vehicle through an accessible deck member")
	crane.clear_controls()
	await frames(35)
