extends "res://tests/fixtures/rd030b/gait.gd"
## Run the identical script on both solver versions. Pose reference is the
## vertical VC crown, never the arbitrarily chosen assembly root basis.
const Loaded := preload("res://scripts/robotics/loaded_biped.gd")
var variant := 0
var machine: Dictionary
var body: RigidBody3D
var vc: VehicleModule
var shoe: RigidBody3D
var rig: Dictionary
var floor_y := 0.
var origin: Vector3
var heading: Vector3

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = int(OS.get_environment("TRIAL"))
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for id in [10,11,16]:
		if OS.get_cmdline_user_args().size() and not str(id) in OS.get_cmdline_user_args(): continue
		variant = id
		var kit := Loaded.assemble(world.scrap_supply) if id == 16 else OemPlatform.assemble(world.scrap_supply,id)
		check(kit.ok,kit.error)
		if not kit.ok: continue
		machine = world.machines.describe(kit.parts[0])
		body = machine.root
		vc = machine.cluster
		rig = machine.roles[&"leg"][0].get_meta(&"oem_rig")
		shoe = world.fastening.physics_root(rig.joints.back())
		origin = kit.parts[0].global_position
		heading = machine.forward.slide(Vector3.UP).normalized()
		floor_y = world.get_node("EngineeringTestHall").global_position.y
		print("SETUP ",variant," kg ",machine.mass_kg," origin ",origin," islands ",machine.roots.size()," bolts ",kit.bolts.size())
		for i in 120: await physics_frame
		check(world.optics.pilot.start(vc).is_empty(),"Pilot")
		preload("res://tests/fixtures/rd030b71/engineering.gd").enter(world.optics)
		await observe("idle",60)
		var wrist: Node3D
		var start_hand := Vector3.ZERO
		if id != 11:
			wrist = world.optics.pilot.arm.get_meta(&"oem_rig").datum
			start_hand = vc.to_local(wrist.global_position)
			key(KEY_L,true)
		await observe("arm",30)
		key(KEY_L,false)
		if wrist:
			var change := vc.to_local(wrist.global_position).distance_to(start_hand)
			print("Arm-tip travel ",variant," ",change)
			check(change>.05,"Actual arm displacement")
		for kick in [Vector3(.04,0,0),Vector3(0,0,-.08),Vector3(-.10,0,.04),Vector3(0,0,.11)]:
			body.apply_central_impulse(kick * machine.mass_kg)
			await observe("bump",24)
		body.apply_central_impulse(Vector3.FORWARD*machine.mass_kg*.18)
		body.apply_torque_impulse(Vector3.RIGHT*machine.mass_kg*.035)
		var early := await observe("early",300)
		var mid := await observe("middle",300)
		var late := await observe("late",300)
		check(mid.rms<.03 and late.rms<.03 and late.rms<=maxf(.003,early.rms) and mid.angle<1. and late.angle<1.,"Settles "+str(id))
		key(KEY_W,true)
		await observe("accel",60)
		var walk := await observe("walk",180)
		check(walk.speed>.15 and walk.stance>.1 and walk.stride>.2,"Real walking "+str(id))
		key(KEY_W,false)
		key(KEY_S,true)
		var reverse := await observe("reverse",150)
		check(reverse.speed<-.08,"Reverse "+str(id))
		key(KEY_S,false)
		await observe("brake",120)
		var rest := await observe("rest",180)
		check(rest.rms<.04 and rest.horizontal<.035,"Rest after reversal "+str(id))
		if variant == 16:
			var tail := await observe("stop5",300)
			var final := await observe("stop10",300)
			check(tail.rms<.03 and final.rms<.03 and tail.angle<1. and final.angle<1.,"Loaded post-walk decay")
		world.optics.finish()
		machine.batteries[0].charge_wh = 0.
		body.apply_central_impulse(Vector3.RIGHT*machine.mass_kg*.07)
		await observe("off",90)
		check(not world.robotics.balancing(vc),"Unpowered")
		rig = {}
		machine = {}
		for part in kit.parts: part.queue_free()
		await process_frame
		await physics_frame
	world.queue_free()
	await process_frame
	print("B.7 gait trace · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func com() -> Vector3:
	var sum := Vector3.ZERO
	var kg := 0.
	for island: RigidBody3D in machine.roots:
		var state := PhysicsServer3D.body_get_direct_state(island.get_rid())
		sum += island.to_global(state.center_of_mass_local)*island.mass
		kg += island.mass
	return sum / kg

func observe(label: String,n: int) -> Dictionary:
	var start := vc.global_position
	var energy := 0.
	var angles := Vector2.ZERO
	var servo := 0.
	var command := 0.
	var applied := 0.
	var lost := 0
	var last_bad := 0
	var slip := 0.
	var stance := 0
	var charge: float = machine.batteries[0].charge_wh
	var low := INF
	var high := -INF
	var lift := 0.
	var contacts := []
	for i in n:
		await physics_frame
		var up := vc.global_basis.y
		var tilt := Vector2(atan2(up.z,up.y),atan2(up.x,up.y)).abs()*180./PI
		angles = angles.max(tilt)
		var spin := body.angular_velocity.slide(Vector3.UP).length()
		if OS.has_environment("TRACE_DETAIL") and label in ["rest","stop5","stop10"]:
			print("DETAIL ",label," ",i," ",up," ",body.angular_velocity," ",world.robotics.gait.last_torque," ",world.robotics.gait.supported)
		energy += spin*spin
		if spin>.03 or tilt.x>1. or tilt.y>1.: last_bad = i+1
		var solver = world.robotics.gait
		if label != "off":
			command = maxf(command,solver.requested_torque.length())
			applied = maxf(applied,solver.last_torque.length())
		var grounded := false
		if i%30 == 0: contacts.clear()
		for leg in machine.roles[&"leg"]:
			var foot: RigidBody3D = leg.get_meta(&"oem_rig").joints.back()
			var physical := PhysicsServer3D.body_get_direct_state(foot.get_rid())
			for j in physical.get_contact_count():
				if physical.get_contact_local_normal(j).y<.75 or physical.get_contact_collider_object(j) in machine.roots: continue
				grounded = true
				if i%30 == 0: contacts.append(physical.get_contact_local_position(j)-origin)
				break
		if not grounded: lost += 1
		servo = maxf(servo,rig.error_deg)
		var state := PhysicsServer3D.body_get_direct_state(shoe.get_rid())
		for j in state.get_contact_count():
			if state.get_contact_local_normal(j).y < .75 or state.get_contact_collider_object(j) in machine.roots: continue
			stance += 1
			slip += (state.get_contact_local_velocity_at_position(j)-state.get_contact_collider_velocity_at_position(j)).slide(Vector3.UP).length()
			break
		var at: Vector3 = rig.datum.global_position
		var q := (at-vc.global_position).dot(heading)
		low = minf(low,q)
		high = maxf(high,q)
		var half := Vector2(.068,.1225) if variant==10 else (Vector2(.14,.215) if variant==16 else Vector2(.139,.205))
		var basis: Basis = rig.datum.global_basis
		lift = maxf(lift,at.y-floor_y-absf(basis.x.y)*half.x-absf(basis.z.y)*half.y-(.018 if variant==16 else 0.))
	var drift := vc.global_position-start
	var t := n/60.
	var watts: float = (charge-machine.batteries[0].charge_wh)*3600./t
	var rms := sqrt(energy/n)
	print("TRACE ",variant," ",label," ",angles," %.6f %.3f %d %.2f %.2f %.2f %.1f " % [rms,last_bad/60.,lost,servo,command,applied,watts],
		com()-origin," ",drift," %.4f %.4f %.4f %.4f %.4f " % [drift.dot(heading)/t,high-low,lift,float(stance)/n,slip/maxi(1,stance)],contacts)
	return {"horizontal":drift.slide(Vector3.UP).length()/t,"rms":rms,"angle":maxf(angles.x,angles.y),"speed":drift.dot(heading)/t,"stride":high-low,"stance":float(stance)/n}
