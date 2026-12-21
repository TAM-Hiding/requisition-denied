extends "res://tests/validate_locomotion.gd"
## Use the actual unpacked Hall stations and Otis collision. The base adapter
## changes only the unavailable headless pointer capture predicate.
var rig: WayfarerRig
var hall: Node3D
var lab: Node3D

func station(x: float,z: float,pitch: float) -> void:
	actor.camera.rotation.x = pitch
	await reset(hall.to_global(Vector3(x,.035,z)))

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	configure_actor()
	rig = actor.get_node("ICF01_Wayfarer")
	hall = world.get_node("EngineeringTestHall")
	lab = hall.get_node("MotionLab")
	await frames(5)
	print(lab.deploy())
	await contacts()
	await passage()
	sample_rates()
	release_actions()
	world.queue_free()
	await frames(3)
	print("B.7.4 posture and contact · %d checks · %d failures" % [checks, failures])
	quit(int(failures>0))

func contacts() -> void:
	var hand: Node3D = rig.limbs[1].hand
	var other: Node3D = rig.limbs[0].hand
	var rest := rig.passive
	await station(-4.,21.94,-.82)
	check(rest.weight==0.,"Dwell rejects brief encounters")
	var start := actor.global_position
	var rays := rest.probes
	await frames(50)
	print("Bench ",rest.reason," ",rest.weight," wrist error ",hand.global_position.distance_to(rest.wrist.origin)," probes ",rest.probes-rays)
	check(rest.weight==1. and rest.reason=="bench","Bench selected")
	check(hand.global_position.distance_to(rest.wrist.origin)<.002,"Wrist arrives at surface")
	check(rig.owners.owner(hand)==&"contact" and rig.owners.owner(other)==&"idle","Only the contacting limb is claimed")
	check(rest.probes-rays<=40,"Bounded passive queries at rest")
	check(actor.global_position.distance_to(start)<.002 and not actor.physical_grip.active and actor.equipment.held_item()==null,"No grip or translation")
	actor.camera.rotation.x = -.39
	await frames(12)
	check(rest.weight==1.,"Gaze hysteresis retains warm contact")
	actor.camera.rotation.x = -.1
	await frames(20)
	check(rest.weight==0.,"Looking up releases the palm")
	var loose := RigidBody3D.new()
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(.14,.10,.15)
	hit.shape = shape
	loose.add_child(hit)
	hall.add_child(loose)
	loose.position = Vector3(-3.796,1.105,21.464)
	actor.camera.rotation.x = -.82
	await frames(43)
	check(rest.weight==0. and rest.reason=="moving surface" and not actor.physical_grip.active,
		"Stationary loose stock cannot become a rest")
	loose.queue_free()
	await frames(46)
	check(rest.weight==1. and actor.equipment.request_hotkey(2).is_empty(),"Draw starts at rest")
	var left: Node3D = rig.limbs[0].foot
	var right: Node3D = rig.limbs[1].foot
	var l := left.global_position
	var r := right.global_position
	var drift := 0.
	for i in 13:
		await physics_frame
		drift = maxf(drift,maxf(l.distance_to(left.global_position),r.distance_to(right.global_position)))
	print("Peak ankle shift through reach mm ",drift*1000.)
	check(drift<.004,"Waist twist preserves both ankle positions")
	check(rig.owners.owner(hand)==&"draw" and rest.weight==0.,"Draw displaces rest")
	await frames(58)
	check(actor.equipped_tool()!=null and rig.owners.owner(hand)==&"equipment","Transfer owns ready hand")
	print("Ready wrist ",hall.to_local(hand.global_position))
	check(hall.to_local(hand.global_position).y>1.18,"Ready wrist clears the worktop")
	check(actor.equipment.request_hotkey(1).is_empty(),"Stow request")
	await frames(65)
	check(actor.equipped_tool()==null,"Stow complete")
	await station(-2.,21.94,-.05)
	await frames(48)
	print("Wall ",rest.reason," ",rest.weight)
	check(rest.weight==1. and rest.reason=="wall","Wall selected")
	Input.action_press("move_back")
	await frames(12)
	check(rest.weight==0. and rig.owners.owner(hand)!=&"contact","Motion wins")
	Input.action_release("move_back")
	await station(-2.,21.94,0.)
	await frames(44)
	lab.stations.get_node("Wall").queue_free()
	await frames(16)
	check(rest.weight==0.,"Target removal releases contact")
	await station(-2.,23.,0.)

func passage() -> void:
	await station(0.,21.53,-.1)
	movement.press_posture(0)
	movement.release_posture(80000)
	print("Crouch ",movement.posture," msg ",movement.last_feedback)
	await frames(18)
	check(movement.posture==OtisLocomotion.Posture.CROUCHING and rig.core.rotation.x<-.1,"Crouch and lean")
	check(movement.request_posture(OtisLocomotion.Posture.PRONE),"Enter crawl")
	await frames(8)
	var midway := rig.posture_path.phase
	movement.request_posture(OtisLocomotion.Posture.CROUCHING)
	await frames(4)
	check(rig.posture_path.phase<midway and rig.posture_path.phase>1.,"Reverse through intermediate pose")
	movement.press_posture(0)
	movement.advance_posture(420000)
	movement.release_posture(450000)
	var low := INF
	var knee := INF
	for i in 32:
		await physics_frame
		for limb in rig.limbs:
			low = minf(low,mesh_clearance(limb.foot))
			knee = minf(knee,actor.to_local(limb.shin.global_position).y)
	print("Crawl lowest sole mm ",low*1000.," kneecap centre mm ",knee*1000.)
	check(knee<.1 and low>-.005,"Kneel and keep soles clear")
	check(actor.camera.position.y<.4 and movement.collider.shape is BoxShape3D,"Eye and prone shape")
	var peak := -INF
	var trough := INF
	var hand_low := INF
	Input.action_press("move_forward")
	for i in 210:
		await physics_frame
		var offset: float = rig.limbs[0].hand.global_position.y-rig.limbs[1].hand.global_position.y
		peak = maxf(peak,offset)
		trough = minf(trough,offset)
		for limb in rig.limbs:
			hand_low = minf(hand_low,visible_clearance(limb.hand))
		if hall.to_local(actor.global_position).z<19.2: break
	print("Crawl wrist split mm ",trough*1000.," to ",peak*1000.," hand clearance mm ",hand_low*1000.)
	check(hand_low>-.005,"Visible wrist pads stay clear of the deck")
	check(peak>.036 and trough<-.036,"Both support hands alternate")
	check(not movement.request_posture(OtisLocomotion.Posture.CROUCHING),"Reject recovery under duct")
	for i in 155:
		await physics_frame
		if hall.to_local(actor.global_position).z<17.3: break
	Input.action_release("move_forward")
	await frames(8)
	check(hall.to_local(actor.global_position).z<17.35 and movement.request_posture(OtisLocomotion.Posture.CROUCHING),"Exit low passage")
	await frames(24)
	check(rig.posture_path.phase==1. and movement.request_posture(OtisLocomotion.Posture.STANDING),"Through crouch to stand")
	await frames(25)
	check(rig.posture_path.phase==0. and actor.camera.position.y>1.60,"Standing camera")

func visible_clearance(joint: Node3D) -> float:
	# Grip knuckles retain their last closed pose when hidden.
	var minimum := INF
	for mesh: MeshInstance3D in joint.find_children("*","MeshInstance3D",true,false):
		if not mesh.visible: continue
		var bounds := mesh.mesh.get_aabb()
		for corner in 8:
			minimum = minf(minimum,actor.to_local(mesh.to_global(bounds.get_endpoint(corner))).y)
	return minimum

func sample_rates() -> void:
	# Sample only the presentation at different rates. Physics stays at
	# 60 Hz throughout the input trial. These are not GPU measurements.
	var reference: Array[Vector3] = []
	for hz in [30,60,120]:
		var elapsed := 0
		var samples := 0
		var highest := 0.
		for goal in [OtisLocomotion.Posture.PRONE,OtisLocomotion.Posture.STANDING]:
			check(movement.request_posture(goal),"Profile clear at "+str(hz))
			for i in range(1,int(hz*.6)+1):
				var before := Time.get_ticks_usec()
				rig.animate(1./hz,false,false)
				elapsed += Time.get_ticks_usec()-before
				if (10*i)%hz!=0: continue
				var pelvis := rig.core.global_position
				if hz==30:
					reference.append(pelvis)
				else:
					highest = maxf(highest,pelvis.distance_to(reference[samples]))
				samples += 1
		print("Pose samples ",hz," Hz · max pelvis delta mm ",highest*1000.,
			" · mean animate µs ",elapsed/(1.2*hz))
		check(samples==12 and highest<.001 and rig.posture_path.phase==0.,
			"Reversible key timing at "+str(hz))
