extends "res://tests/fixtures/rd031b1/replay.gd"
## Unmodified authored start, one free swim, an independent look, and the
## actual grip through the first gravity transition.
const Sweep = preload("res://scripts/awakening/contact_survey.gd")

func _look(radians:float) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(radians/otis.mouse_sensitivity,0.)
	event.screen_relative = event.relative
	root.push_input(event,true)

var bar_gap := INF

func _probe(rig:WayfarerRig) -> void:
	var bar:RigidBody3D = facility.builder_items.cue
	var item:Dictionary = wake.articles[bar][4]
	var size := Vector3(item.w,item.h,item.d)*.5
	for pad in Sweep.pads(rig):
		var excess:Vector3 = bar.to_local(pad.point).abs()-size
		var gap:float = excess.max(Vector3.ZERO).length()-pad.radius
		bar_gap = minf(bar_gap,gap)

func _mobile_grab() -> void:
	if not await open(false): return
	await step_to(wake.transition-30)
	var bar:RigidBody3D = facility.builder_items.cue
	otis.look_at(Vector3(bar.position.x,otis.position.y,bar.position.z))
	otis.camera.look_at(bar.global_position)
	var hit := otis.target_hit(false)
	check(hit.get("collider")==bar and otis.physical_grip.begin(hit),"Loose bar within reach")
	await step_to(wake.transition+16)
	check(wake.motion.gripping() and otis.velocity.y < -1. and bar.linear_velocity.y < -1.,"Loose bar falls with Otis")
	await frames(120)
	otis.physical_grip.release()
	await frames(60)
	var loads:Array = wake.motion.traces.filter(func(row): return row.has("lost"))
	print("Loose bar · ",loads)
	check(wake.motion.settled() and loads.size() in [1,2],"Feet still meet the floor when a movable grip falls")
	await stop()

func run() -> void:
	if not await open(false):
		quit(1)
		return
	await step_to(61)
	var rig:WayfarerRig = wake.motion.rig
	var start := otis.global_position
	var drift := otis.velocity
	var direction := -otis.global_basis.z
	var lead := [0.,0.]
	var pull := [0.,0.]
	var hip_roll := 0.
	var low := 1.
	var flutter := 0.
	var worst := 0.
	var alternating := 0
	var prior := 0
	var right:Node3D = rig.limbs[1].hand
	var left:Node3D = rig.limbs[0].hand
	Input.action_press("move_forward")
	for i in 180:
		await physics_frame
		_probe(rig)
		for j in 2:
			var link:Dictionary = rig.limbs[j]
			var arm:Vector3 = link.hand.global_position-link.shoulder.global_position
			lead[j] = maxf(lead[j],arm.dot(direction))
			pull[j] = maxf(pull[j],-arm.y)
			worst = maxf(worst,absf(link.shoulder.global_position.distance_to(link.forearm.global_position)-.275))
			worst = maxf(worst,absf(link.hand.global_position.distance_to(link.forearm.global_position)-.310))
		var change := (right.global_position-left.global_position).dot(direction)
		if absf(change)>.52 and signi(roundi(change))!=prior:
			alternating += 1
			prior = signi(roundi(change))
		var legs:Vector3 = rig.limbs[1].foot.global_position-rig.limbs[0].foot.global_position
		flutter = maxf(flutter,absf(legs.y))
		hip_roll = maxf(hip_roll,absf(rig.core.global_basis.x.y))
		low = minf(low,direction.dot(rig.core.global_basis.y))
	Input.action_release("move_forward")
	var deviation := otis.global_position.distance_to(start+drift*3.)
	print("Swim · forward ",lead," pull ",pull," alternating ",alternating," flutter ",flutter," roll ",hip_roll," alignment ",low," drift error ",deviation)
	check(low>.92,"Belly down with shoulders ahead of the hips")
	check(lead.min()>.50 and pull.min()>.31 and alternating>=4,"Each wrist extends and sweeps under the chest")
	check(flutter>.28 and hip_roll>.08,"Legs kick out of phase with torso roll")
	check(worst<.0002,"Rigid elbow and wrist links")
	check(deviation<.001 and otis.velocity.distance_to(drift)<.0005,"No propulsion by waving")
	_look(1.3)
	await frames(18)
	check(direction.dot(-otis.camera.global_basis.z)<.4 and direction.dot(rig.core.global_basis.y)>.92,"The eye can turn without swinging the legs through the pipe")
	_look(-1.3)
	await step_to(wake.transition-70)
	check(otis.physical_grip.begin(otis.target_hit(false)),"Riser inside unmodified reach")
	var hand_error := 0.
	var depart := 0.
	var last:Vector3 = rig.limbs[0].foot.global_position
	while wake.ticks<wake.transition+46:
		await physics_frame
		_probe(rig)
		for limb in rig.limbs:
			var actual:Vector3 = limb.hand.get_node("PrimaryGrip").global_position
			hand_error = maxf(hand_error,actual.distance_to(otis.physical_grip.hand_point(limb.side)))
		var foot:Vector3 = rig.limbs[0].foot.global_position
		depart = maxf(depart,last.distance_to(foot))
		last = foot
		if wake.ticks==wake.transition-2:
			check(direction.dot(rig.core.global_basis.y)>.91,"Catch remains belly-down until loading")
	print("Swing · palm error ",hand_error," largest foot step ",depart," final vertical ",rig.core.global_basis.y.y)
	check(hand_error<.003 and otis.physical_grip.active,"Both palms remain planted through the swing")
	check(depart<.17 and rig.core.global_basis.y.y>.97,"Hips swing below shoulders, bounded motion")
	check(wake.motion.failed.is_empty(),"No impact before descent")
	print("Minimum clearance to loose bar ",bar_gap)
	check(bar_gap>.01,"Stroke clears the nearby loose bar")
	await stop()
	await _mobile_grab()
	print("RD-031B.1 swimming · ",checks," checks · ",failures," failures")
	quit(1 if failures else 0)
