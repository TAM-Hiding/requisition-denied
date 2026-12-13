extends "res://tests/validate_moving_platforms.gd"
## Same test fixtures run against the predecessor and the candidate. Only the
## deliberate impulse is synthetic. The crane, contacts and actor tick normally.
var rows := {}

func run() -> void:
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
	await frames(15)
	for mass_kg: float in [15.0,400.0]:
		await loose_moment(mass_kg)
	await suspension_moment(false)
	await suspension_moment(true)
	await support_departure()
	print("RD-024 momentum ",JSON.stringify(rows))
	facility.queue_free()
	await frames(3)
	print("RD-024 collision and momentum audit: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func measured_impulse(body: InteractableObject, caption: String) -> void:
	var state := PhysicsServer3D.body_get_direct_state(body.get_rid())
	var r := body.global_basis.x * 1.2
	var applied := body.global_basis.z * 2.0
	var predicted := state.inverse_inertia_tensor * r.cross(applied)
	var before := body.angular_velocity
	var velocity := body.linear_velocity
	body.apply_impulse(applied,r)
	await frames(1)
	var omega := body.angular_velocity - before
	var dv := body.linear_velocity - velocity
	rows[caption] = {"mass_kg":body.mass,"impulse_ns":applied.length(),"offset_m":r.length(),
		"predicted_spin_rad_s":predicted.length(),"measured_spin_rad_s":omega.length(),
		"horizontal_dv_m_s":dv.slide(Vector3.UP).length(),"gravity_scale":body.gravity_scale}
	check(absf(omega.length()-predicted.length())<maxf(.004,0.13*predicted.length()),"Measured angular response follows finite inertia on "+caption)

func loose_moment(kg: float) -> void:
	var item := new_stock("Audit beam",Vector3(3,.12,.14),kg,PAD+Vector3.UP*2)
	item.gravity_scale=0
	await frames(5)
	await measured_impulse(item,"loose_%d"%kg)
	item.queue_free()
	await frames(3)

func suspension_moment(two_legs: bool) -> void:
	var a := new_stock("Suspended audit rail",Vector3(3,.15,.22),160,PAD+Vector3.UP*.15)
	await frames(35)
	if not await mount_hook(a,Vector3.UP*.075):
		a.queue_free()
		await frames(4)
		return
	if two_legs:
		crane.detach_load()
		var next := crane.attach_load(a,a.to_global(Vector3(-.5,.075,0)),a,a.to_global(Vector3(.5,.075,0)))
		check(next.is_empty(),"Two distinct support points seat: "+next)
		if not next.is_empty():
			a.queue_free()
			await frames(4)
			return
	crane.adjust_hook_steps(0.75/crane.hoist_step,false)
	await frames(220)
	var key := "two_leg" if two_legs else "one_leg"
	await measured_impulse(a,key)
	rows[key]["first_n"]=crane.rigging.first_tension_n
	rows[key]["second_n"]=crane.rigging.second_tension_n
	rows[key]["lift_height_m"]=hall.to_local(a.global_position).y
	crane.detach_load()
	a.queue_free()
	await frames(8)

func support_departure() -> void:
	var beam := new_stock("Audit rider deck",PLATFORM_SIZE,400,PAD+Vector3.UP*2)
	beam.gravity_scale=0
	await frames(8)
	stand_over(beam.to_global(Vector3(0,.06,0)))
	await frames(30)
	beam.linear_velocity=Vector3.RIGHT*1.2
	await frames(4)
	var departure:=actor.get_platform_velocity()
	check(actor.is_on_floor() and actor.locomotion.request_jump(),"Ordinary departure from translating support")
	await frames(1)
	var launch:=actor.velocity
	await frames(5)
	if "--expect-inertia" in OS.get_cmdline_user_args():
		check(absf(actor.velocity.x-launch.x)<.005 and absf(launch.x)>.8,"No-input departure retains inherited platform momentum")
	rows.moving_support={"platform_x_m_s":departure.x,"launch_x_m_s":launch.x,"after_five_ticks_x_m_s":actor.velocity.x}
	await park_actor()
	beam.queue_free()
	await frames(3)
