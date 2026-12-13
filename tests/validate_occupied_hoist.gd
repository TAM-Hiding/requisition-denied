extends "res://tests/validate_moving_platforms.gd"
## Both fixtures use catalog stock, a real CraneRigging strap and OtisLocomotion.
## Pass -- --trace=/tmp/ride.csv for synchronous per-physics-tick telemetry.

var part: InteractableObject
var attachment: InteractableObject
var section_height := ScrapCatalog.W12_50_DEPTH_M * 0.5
var fixture: String
var trace: FileAccess
var render_camera: Camera3D
var elapsed := 0
var previous_speed := 0.0
var peak_strap_error := 0.0
var peak_vertical_speed := 0.0
var peak_rider_speed := 0.0

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--trace="):
			trace = FileAccess.open(arg.trim_prefix("--trace="),FileAccess.WRITE)
	if trace:
		trace.store_line("fixture,phase,tick,target_m,payout_m,drum_y,hook_y,load_y,vx,vy,vz,wx,wy,wz,tilt_deg,strap_n,length_m,error_m,chain_error_m,grounded,support_n,platform_vy,rider_y,rider_vy,ay,foot_x,foot_y,carried_kg")
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 42
	root.add_child(facility)
	current_scene = facility
	actor = facility.get_node("Otis")
	hall = facility.get_node("EngineeringTestHall")
	crane = facility.overhead_crane
	actor.remove_child(actor.locomotion)
	actor.locomotion.free()
	actor.locomotion = HeadlessLocomotion.new()
	actor.add_child(actor.locomotion)
	if "--film" in OS.get_cmdline_user_args():
		actor.view_camera.third_person = true
		actor.view_camera.restore_view()
		render_camera = actor.view_camera
		RenderingServer.frame_pre_draw.connect(frame_review)
		for ui in facility.find_children("*","CanvasLayer",true,false):
			ui.hide()
	await frames(12)
	for kind: String in ["stock","assembly"]:
		fixture = kind
		if await build_fixture():
			await ride()
		await park_actor()
		crane.detach_load()
		if is_instance_valid(attachment):
			attachment.queue_free()
		if is_instance_valid(part):
			part.queue_free()
		await frames(3)
		if render_camera:
			break
	if render_camera:
		RenderingServer.frame_pre_draw.disconnect(frame_review)
	if trace:
		trace.close()
	facility.queue_free()
	await frames(3)
	print("RD-021 occupied hoist: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func stock(title: String, at: Vector3) -> InteractableObject:
	var supply: ScrapSupply = facility.scrap_supply
	for row: Dictionary in supply.catalog:
		if row.title == title:
			return supply.create_article(row,supply.next_id+1,Transform3D(hall.global_basis,hall.to_global(at)))
	return null

func build_fixture() -> bool:
	part = stock("Wide-Flange Beam — 30 ft",PAD + Vector3.UP*(section_height+0.01))
	await frames(30)
	if fixture == "assembly":
		var local := hall.to_local(part.global_position) + Vector3(1.2,section_height+0.045,0)
		attachment = stock("Medium flat plate",local)
		await frames(40)
		var bolt: InstalledFastener = facility.fastening.create_round(FasteningTool.GRADES[0])
		var issue: String = facility.fastening.install(bolt,attachment.global_position+Vector3.UP*0.45,Vector3.DOWN,1.0)
		check(issue.is_empty() and attachment.fastened and part.fastened,"Two separate stock pieces become one player-built assembly: "+issue)
		if not issue.is_empty():
			return false
	# A long strap leaves enough clearance for a rider to jump under the central hook.
	var at := hall.to_local(part.global_position) + Vector3.UP*(3.50+section_height)
	crane.clear_controls()
	crane.trolley.position = at.x
	crane.bridge.position = at.z
	crane.suspension.height = at.y
	crane.suspension.velocity = 0
	crane.suspension.request_height(at.y)
	var pose := Transform3D(hall.global_basis,hall.to_global(at))
	crane.hook.global_transform = pose
	crane.hook.linear_velocity = Vector3.ZERO
	crane.hook.angular_velocity = Vector3.ZERO
	PhysicsServer3D.body_set_state(crane.hook.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,pose)
	await frames(20)
	var issue := crane.attach_load(part,part.to_global(Vector3.UP*section_height))
	check(issue.is_empty(),"Actual hook attaches to "+fixture+" "+issue)
	if not issue.is_empty():
		return false
	crane.adjust_hook_steps(1.35/crane.hoist_step,false)
	await frames(180)
	return true

func ride() -> void:
	var empty := await cycle("empty")
	stand_over(part.to_global(Vector3.UP*section_height))
	await frames(80)
	check(on_load(),"Otis stands on the center of "+fixture)
	var full := await cycle("occupied")
	check(not crane.rigged_body().continuous_cd,"Slow occupied load keeps its ordinary discrete contacts")
	check(absf(full-empty) < 0.08 and full > 0.86, "Occupied and unoccupied centered rises agree")
	await interval("stationary_prejump",24)
	check(actor.locomotion.request_jump(),"Stationary taut line permits normal jump")
	await interval("stationary_jump_land",3)
	check(not on_load() and crane.rigged_body().continuous_cd,"Leaving support restores CCD while the rider is airborne")
	await interval("stationary_jump_land",87)
	check(on_load(),"Otis lands back on the load after a stationary jump")
	crane.adjust_hook_steps(1.30/crane.hoist_step,false)
	await interval("active_prejump",30)
	check(actor.locomotion.request_jump(),"Hoisting permits normal jump")
	await interval("active_jump_land",125)
	check(peak_vertical_speed < 1.4 and peak_strap_error < 0.025 and peak_rider_speed < 5.1,
		"Active hoist jump leaves bounded beam speed, strap error and inherited takeoff velocity")
	check(on_load(),"Otis lands on moving load")
	for side: String in ["left","right"]:
		var action := StringName("move_"+side)
		Input.action_press(action)
		await interval("walk_"+side,13 if side == "left" else 28)
		Input.action_release(action)
		await interval("offcenter_"+side,30)
		check(part.angular_velocity.is_finite(),"Off-center support has finite angular motion")
	var added := new_stock("Carry fixture",Vector3.ONE*0.16,14.0,Vector3(0,0.12,7.5))
	var before := actor.supporting_load_kg()
	added.set_mobility(ObjectDefinition.Mobility.CARRYABLE)
	var picked := actor.equipment.pick_up(added)
	check(picked.ok and actor.supporting_load_kg() > before+13.9,"Carried physical item changes supporting mass")
	crane.adjust_hook_steps(-0.65/crane.hoist_step,false)
	await interval("equipment_lower",90)
	crane.adjust_hook_steps(0.85/crane.hoist_step,false)
	await interval("pre_stepoff",21)
	Input.action_press(&"move_back")
	await interval("step_off",33)
	Input.action_release(&"move_back")
	await interval("departed",50)
	check(not on_load() and crane.rigged_body().continuous_cd,"Rider steps off the moving "+fixture+" and CCD resumes")
	if actor.equipment.held_item() == added:
		actor.equipment.release_hand()
	added.queue_free()

func cycle(prefix: String) -> float:
	await interval(prefix+"_rest",30)
	var y := part.global_position.y
	crane.adjust_hook_steps(0.90/crane.hoist_step,false)
	await interval(prefix+"_up",125)
	var rise := part.global_position.y-y
	check(peak_strap_error < 0.012 and peak_vertical_speed < 1.05,"Commanded rise tracks strap geometry and rated speed: "+prefix)
	crane.adjust_hook_steps(-0.90/crane.hoist_step,false)
	await interval(prefix+"_down",125)
	return rise

func on_load() -> bool:
	if not actor.is_on_floor():
		return false
	var ray := PhysicsRayQueryParameters3D.create(actor.global_position+Vector3.UP*0.08,
		actor.global_position-Vector3.UP*(actor.floor_snap_length+0.05),actor.collision_mask,[actor.get_rid()])
	var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.normal.y >= cos(actor.floor_max_angle):
		return hit.collider == crane.rigged_body()
	for i in actor.get_slide_collision_count():
		var slide := actor.get_slide_collision(i)
		for j in slide.get_collision_count():
			if slide.get_collider(j) == crane.rigged_body() and slide.get_normal(j).y >= cos(actor.floor_max_angle):
				return true
	return false

func interval(label: String, count: int) -> void:
	peak_vertical_speed = 0.0
	peak_rider_speed = 0.0
	peak_strap_error = 0.0
	for i in count:
		await physics_frame
		var v := part.linear_velocity
		var strap := crane.rigging
		var error := strap.hook_point().distance_to(strap.load_point())-strap.length_m
		peak_vertical_speed = maxf(peak_vertical_speed,absf(v.y))
		peak_strap_error = maxf(peak_strap_error,error)
		peak_rider_speed = maxf(peak_rider_speed,actor.get_real_velocity().y)
		if trace:
			var w := part.angular_velocity
			var foot := part.to_local(actor.global_position)
			var transfer := actor.gravity*actor.supporting_load_kg() if on_load() else 0.0
			trace.store_csv_line(PackedStringArray([fixture,label,elapsed,crane.suspension.target,crane.suspension.length(),
				crane.suspension.height,crane.hook.global_position.y,part.global_position.y,v.x,v.y,v.z,w.x,w.y,w.z,
				rad_to_deg(asin(clampf(part.global_basis.x.y,-1,1))),strap.tension_newtons,strap.length_m,
				error,
				crane.hook.global_position.distance_to(crane.outlet_position())-crane.suspension.length(),
				int(actor.is_on_floor()),transfer,actor.get_platform_velocity().y,actor.global_position.y,
				actor.get_real_velocity().y,(v.y-previous_speed)*60,foot.x,foot.y,actor.carrying_loads().total]))
		elapsed += 1
		previous_speed = v.y


func frame_review() -> void:
	var focus := hall.to_global(PAD+Vector3.UP*2.35)
	render_camera.global_position = focus+Vector3(0.7,0.25,-6.55)
	render_camera.look_at(focus)
