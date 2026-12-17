extends "res://tests/validate_locomotion.gd"
## Sample visible landmarks, independent of the animation phase or foot state.
const HEEL := Vector3(0,-.0895,.069)
const TOE := Vector3(0,-.0895,-.185)
const SOLE := (HEEL + TOE) * .5

func run() -> void:
	world = preload("res://scenes/locomotion_validation.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	configure_actor()
	for body in world.get_children():
		if body is StaticBody3D and body.name != "Floor": body.queue_free()
	actor.view_camera.third_person = true
	actor.view_camera.restore_view()
	await cycle("move_forward", Vector3(0,.03,3.8))
	await cycle("move_back", Vector3(0,.03,-3.8))
	await cycle("move_right", Vector3(-3.8,.03,0))
	await cycle("move_forward", Vector3(0,.03,4.5), true)
	release_actions()
	world.queue_free()
	await process_frame
	print("RD-030B.7 Otis · %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func cycle(action: String, at: Vector3, sprint := false) -> void:
	await reset(at)
	await frames(20)
	var rig := actor.view_camera.rig
	var shape: Shape3D = movement.collider.shape
	Input.action_press(action)
	if sprint: Input.action_press("locomotion_sprint")
	var previous := [Vector3.ZERO, Vector3.ZERO]
	var travel := 0.
	var samples := 0
	var clearance := [0.,0.]
	var lowest := INF
	var min_width := INF
	var motion := 0.
	var anti_phase := 0.
	var arm_energy := 0.
	var leg_energy := 0.
	for tick in (76 if sprint else 92):
		await physics_frame
		motion = maxf(motion, actor.velocity.length())
		var width := 0.
		for i in 2:
			var limb: Dictionary = rig.limbs[i]
			var foot: Node3D = limb.foot
			var center := foot.to_global(SOLE)
			var y := minf(foot.to_global(HEEL).y,foot.to_global(TOE).y)
			lowest = minf(lowest,y)
			width += center.x * float(limb.side)
			clearance[i] = maxf(clearance[i],y)
			var old: Vector3 = previous[i]
			if tick >= 24 and absf(old.y) < .008 and absf(center.y) < .008:
				travel += (center-old).slide(Vector3.UP).length()
				samples += 1
			previous[i] = center
			if tick >= 24:
				var leg := actor.to_local(center).z + .058
				var arm: float = limb.shoulder.rotation.x
				anti_phase += arm*leg
				arm_energy += arm*arm
				leg_energy += leg*leg
		min_width = minf(min_width,width)
	var slip := 1000.*travel/samples if samples else INF
	var opposition := anti_phase/sqrt(maxf(.0001,arm_energy*leg_energy))
	print(action," sprint=",sprint," speed=",motion," min_y=",lowest," max_clear=",clearance,
		" stance_pairs=",samples," mean_slip_mm=",slip," width=",min_width," arm_opposition=",opposition)
	check(samples>=12 and slip<7., "Grounded soles remain planted during "+action)
	check(lowest>-.003 and minf(clearance[0],clearance[1])>.045,"Both soles swing and clear floor")
	check(min_width>.134,"Feet stay apart during "+action)
	if action != "move_right": check(opposition>.45,"Opposing arm swing during "+action)
	check(absf(motion-actor.movement_speed*(1.6 if sprint else 1.0))<.02,"Movement speed preserved")
	release_actions()
	await frames(65)
	check(movement.collider.shape==shape and actor.is_on_floor(),"Same collider, stable stop")
	for limb in rig.limbs:
		check(absf(limb.foot.to_global(SOLE).y)<.006 and absf(limb.shin.rotation.x+.13)<.06
			and absf(limb.thigh.rotation.z)<.025,"Return to relaxed B.6 stance")
