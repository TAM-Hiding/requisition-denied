extends Node
## Scoped to one playable wake. Physics and animation share the same 60 Hz
## skeleton, including shoulder IK and the actual fitted service forearm.
const Survey = preload("res://scripts/awakening/contact_survey.gd")
const FAIL_LOAD := 6.25 # N·s per kg of supported chassis
const COUPLING := .004 # adjacent pads compress over four milliseconds
const SLOTS := ["left_arm","right_arm","left_leg","right_leg"]
var actor: OtisController
var rig: WayfarerRig
var zero_g := true:
	set(value):
		zero_g = value
		if actor: actor.gravity = 0. if value else _normal_gravity
var reduced_motion := false
var failed: Array = []
var noisy := true
var upgraded := false
var arms_out := 0
var legs_out := 0
var traces: Array = []
var _normal_gravity := 9.8
var _survey := Survey.new()
var _age := 0.
var _load_age := 0.
var _quiet := 0
var _committed := false
var _struck := INF
var _wave := 0.
var _effort := 0.
var _roll := 0.
var _roll_rate := 0.
var _fore := 0.
var _ready_stance := false
var _free := false
var _swim_phase := 0.
var _swim := 0.
var _launch_yaw := 0.
var _launched := false

func setup(_world: Node,body: OtisController) -> void:
	actor = body
	rig = body.get_node("ICF01_Wayfarer")
	actor.awakening = self
	_normal_gravity = body.gravity
	actor.gravity = 0. if zero_g else _normal_gravity
	set_condition([],true,false)

func set_condition(failures:Array,irregular:bool,strong:bool) -> void:
	failed = failures.duplicate()
	arms_out = int("left_arm" in failed) + int("right_arm" in failed)
	legs_out = int("left_leg" in failed) + int("right_leg" in failed)
	noisy = irregular
	if strong != upgraded:
		rig.replace_forearm(0,WayfarerRig.MODULES[&"forearm_service" if strong else &"forearm"])
	upgraded = strong
	var cap := actor.chassis
	var spec := AndroidChassis.Attribute
	var hand_gain := 250. if upgraded and "left_arm" not in failed else 0.
	var power := [1.,.44,0.]
	var drive := [1.,.33,.63] # two lost legs use the prone arm cycle below
	cap.set_contribution(&"icf01.service",{
		spec.MASS_KG:2. if upgraded else 0.,
		spec.MANIPULATION_NEWTONS:cap.base(spec.MANIPULATION_NEWTONS)*(power[arms_out]-1.)+hand_gain,
		spec.LIFT_KG:cap.base(spec.LIFT_KG)*(power[arms_out]-1.),
		spec.WALK_MPS:cap.base(spec.WALK_MPS)*(drive[legs_out]-1.)-(.35 if noisy and "left_leg" not in failed else 0.),
		spec.ACCELERATION_MPS2:cap.base(spec.ACCELERATION_MPS2)*([1.,.44,.26][legs_out]-1.)})
	if arms_out and gripping(): actor.physical_grip.release("Hand drive offline")
	if arms_out == 2:
		if actor.placement.is_active(): actor.placement.cancel()
		if actor.equipment.held_item():
			# Use the ordinary checked hand-to-world path. The satchel is
			# the fallback when a nearby surface blocks safe deployment.
			if not actor.equipment.drop().ok: actor.equipment.stow()
	_ready_stance = legs_out == 2

func in_incident() -> bool:
	return not _committed

func gripping() -> bool:
	return actor.physical_grip.active

func settled() -> bool:
	return not zero_g and not gripping() and _quiet >= 12

func posture_allowed(goal: int) -> bool:
	if legs_out == 2:
		return goal == OtisLocomotion.Posture.PRONE or (goal == OtisLocomotion.Posture.CROUCHING and _ready_stance)
	return _committed or actor.is_on_floor()

func propulsion(speed:float) -> float:
	if not legs_out: return speed
	if legs_out == 2:
		# The kneeling fallback is used if the horizontal hull can't fit,
		# e.g. directly behind the pipe. Recheck until it can unfold.
		var reach := absf(cos(rig.gait_phase))
		return minf(.83,speed)*(.52+.48*reach)
	return speed*(.74+.26*sin(rig.gait_phase)*(-1. if "left_leg" in failed else 1.))

func prepare(delta:float) -> void:
	_age += delta
	if not zero_g: _load_age += delta
	if not actor.is_on_floor() or not _ready_stance: return
	var walk := actor.locomotion
	if walk.posture == OtisLocomotion.Posture.PRONE:
		_ready_stance = false
	elif walk.profile_clear(OtisLocomotion.Posture.PRONE,actor.global_transform):
		walk.request_posture(OtisLocomotion.Posture.PRONE)
	elif walk.posture == OtisLocomotion.Posture.STANDING:
		walk.request_posture(OtisLocomotion.Posture.CROUCHING)

func push_off() -> bool:
	if not gripping() or arms_out: return false
	var grip := actor.physical_grip
	if not grip.attachment_valid(): return false
	var normal := grip.surface_normal()
	var kg := actor.supporting_load_kg()
	var impulse := .92*kg
	var other := grip._solver as RigidBody3D
	if other and not other.freeze:
		impulse = minf(impulse,other.mass*2.5)
		other.apply_impulse(-normal*impulse,grip.anchor()-other.global_position)
	actor.velocity += normal*impulse/kg
	grip.release("Pushed clear")
	FacilitySound.play(actor,&"servo",.63)
	return true

func articulate(axis:Vector2,delta:float) -> void:
	_free = in_incident() and not actor.is_on_floor() and not gripping()
	var effort := axis.length() if _free else 0.
	_effort = move_toward(_effort,effort,delta*4.)
	_wave += delta*(2.2+4.6*_effort)
	# Start already floating. Keep the hips up through a catch until the
	# load arrives. Pulling on an object is still owned by PhysicalGrip.
	if zero_g and not _launched:
		_launched = true
		_swim = 1.
		_launch_yaw = actor.rotation.y
	_swim = move_toward(_swim,1. if zero_g else 0.,delta/.55)
	_swim_phase += delta*(2.32+3.45*_effort+.24*sin(_wave*.59))
	var target := -axis.x*(.26 if zero_g else 1.46) if _free else 0.
	_roll_rate += ((target-_roll)*21.-5.6*_roll_rate)*delta
	_roll = clampf(_roll+_roll_rate*delta,-1.72,1.72)
	_fore = lerpf(_fore,axis.y if _free else 0.,delta*5.)
	rig.advance_pose(delta)
	if _load_age > 0. and _load_age<1. and gripping() and not reduced_motion:
		actor.camera.v_offset = -.043*sin(_load_age*15.)*exp(-_load_age*4.2)
	else: actor.camera.v_offset = 0.

## Pivot around the existing shoulder reference, not the feet. The view
## stays independent. A shoulder roll and a slightly delayed alternating kick
## follow the reach. Swimming never writes to the hull, velocity or camera.
func _float_pose(body:WayfarerRig,blend:float,holding:bool) -> void:
	var w := _swim_phase
	var look := angle_difference(_launch_yaw,actor.rotation.y)
	var twist := (-.16*sin(w)+.045*sin(2.1*w))*_effort+.04*sin(w)
	var pitch := -1.25+.035*sin(1.48*w)+.052*_fore
	var frame := Basis(Vector3.UP,-look*blend)
	if gripping():
		frame = Basis(Vector3.UP,body.core.rotation.y)
		twist = 0.
		look = 0.
	var pivot := Vector3.UP*1.465
	var motion := Basis(Vector3.RIGHT,pitch*blend)*Basis(Vector3.UP,twist*blend)
	var basis := frame*motion
	if gripping(): basis = basis*frame.inverse()
	body.transform = Transform3D(basis,pivot-basis*pivot)
	var gaze := Basis(Vector3.UP,clampf(look,-1.4,1.4))*Basis(Vector3.RIGHT,clampf(actor.camera.rotation.x,-.56,.44))
	var head_target := motion.inverse()*gaze
	body.head.basis = body.head.basis.orthonormalized().slerp(head_target.orthonormalized(),blend).orthonormalized()
	for limb in body.limbs:
		var side:float = limb.side
		var phase := w + (PI if side<0. else 0.) + side*.105*sin(w*.78)
		var kick := 2.*w+side*PI*.5+.33*sin(1.28*w)
		var force := .31+.69*_effort
		var thigh := Vector3(.115+.29*force*sin(kick),0.,side*(.115+.07*force*cos(phase)))
		var shin := Vector3(-.20-.50*force*(.5+.5*sin(kick-.78)),0.,0.)
		var foot := Vector3(-.54+.19*force*sin(kick-1.1),0.,0.)
		limb.thigh.rotation = limb.thigh.rotation.lerp(thigh,blend)
		limb.shin.rotation = limb.shin.rotation.lerp(shin,blend)
		limb.foot.rotation = limb.foot.rotation.lerp(foot,blend)
		if not gripping() and not holding and not actor.placement.is_active():
			_stroke(body,limb,frame,phase,blend)

## An elliptical wrist path drives the rigid upper arm and forearm. The
## elbow leads on recovery and bends under the chest during the pull.
func _stroke(body:WayfarerRig,limb:Dictionary,frame:Basis,phase:float,blend:float) -> void:
	var reach := cos(phase)
	var pull := sin(phase)
	var side:float = limb.side
	var power := .44+.56*_effort
	var offset := Vector3(side*(.032-.069*pull+.042*(1.-reach)),
		-.133+.132*reach-.247*power*pull,-.164-(.21+.185*_effort)*reach)
	var shoulder:Node3D = limb.shoulder
	var elbow:Node3D = limb.forearm
	var hand:Node3D = limb.hand
	var a := shoulder.basis
	var b := elbow.basis
	var c := hand.basis
	var space := actor.global_basis*frame
	var start := shoulder.global_position
	var axis := space*offset.normalized()
	var pole := (space*Vector3(side*.57,-.53-.38*pull,.41)).slide(axis).normalized()
	var first := start.distance_to(elbow.global_position)
	var second := elbow.global_position.distance_to(hand.global_position)
	var distance := clampf(offset.length(),absf(first-second)+.005,first+second-.003)
	var along := (first*first+distance*distance-second*second)/(2.*distance)
	body.aim_link(shoulder,elbow,start+axis*along+pole*sqrt(maxf(0.,first*first-along*along)))
	body.aim_link(elbow,hand,start+axis*distance)
	var y := hand.global_position.direction_to(elbow.global_position)
	var x := y.cross(space*Vector3(-side*.25,1.,-.35*pull)).normalized()
	hand.global_basis = Basis(x,y,x.cross(y))
	if blend<1.:
		shoulder.basis = a.orthonormalized().slerp(shoulder.basis.orthonormalized(),blend).orthonormalized()
		elbow.basis = b.orthonormalized().slerp(elbow.basis.orthonormalized(),blend).orthonormalized()
		hand.basis = c.orthonormalized().slerp(hand.basis.orthonormalized(),blend).orthonormalized()

## The final grip solve runs after the shoulder pivot, keeping both palms
## on the surface while the trailing legs swing under the hands.
func pose(body: WayfarerRig,holding:bool) -> bool:
	if actor.vehicle_seated: return false
	var weight := _effort
	var w := _wave
	var airborne := _free and actor.locomotion.posture == OtisLocomotion.Posture.STANDING
	var blend := smoothstep(0.,1.,_swim) if airborne or gripping() else 0.
	var shock := 0. if zero_g or not gripping() else sin(_load_age*13.)*exp(-_load_age*3.6)
	if airborne:
		body.core.rotation = Vector3(.13*_fore-.03*sin(w),-.09*weight*cos(w),_roll+.08*weight*sin(w+.8))*(1.-blend)
	for i in 2:
		var limb := body.limbs[i]
		var side: float = limb.side
		var stroke := side*sin(w+.28*sin(2.16*w+side))
		if airborne:
			if not holding and not actor.placement.is_active():
				limb.shoulder.rotation = Vector3(.66+.26*stroke+.51*weight*(1.+stroke),
					-.38*side*weight*cos(w),side*(.39+(.54-.38*stroke)*weight))
				limb.forearm.rotation = Vector3(.81+.47*side*cos(1.17*w),0,0)
				limb.hand.basis = Basis(Vector3.RIGHT,-.18+.28*stroke)*WayfarerRig.resting_wrist(side)
			var kick := smoothstep(-1.,1.,stroke)
			limb.thigh.rotation = Vector3(.045+(.18+.73*weight)*kick,0,side*(.04+.17*weight))
			limb.shin.rotation = Vector3(-.09-(.36+1.02*weight)*kick,0,0)
			limb.foot.rotation = Vector3(.08*stroke+.12*kick,0,0)
		if gripping() and not actor.is_on_floor():
			limb.thigh.rotation.x = .16+shock*(.39+side*.15)+.19*actor.physical_grip.swing_input
			limb.shin.rotation.x = -.32-.54*absf(shock)
		if SLOTS[i] in failed:
			limb.shoulder.rotation = Vector3(-.13,0,side*.18)
			limb.forearm.rotation = Vector3(.24,0,0)
			limb.hand.basis = WayfarerRig.resting_wrist(side)
		if SLOTS[i+2] in failed and actor.locomotion.posture != OtisLocomotion.Posture.CROUCHING:
			var down := actor.locomotion.posture == OtisLocomotion.Posture.PRONE
			limb.thigh.rotation = Vector3(.04 if down else .37,0,side*.07)
			limb.shin.rotation = Vector3(-.14 if down else -.86,0,0)
			limb.foot.rotation = Vector3(.18,0,0)
	if blend>0.: _float_pose(body,blend,holding)
	if legs_out == 2 and body.posture_path.phase == 1. and not holding:
		_kneel(body)
	# A mobile handhold can fall with Otis. Keep its load-bearing feet in
	# the sweep, even if the hands stay attached all the way to the floor.
	var riding := gripping() and actor.physical_grip._solver is RigidBody3D and not actor.is_on_floor()
	if airborne or riding:
		# Align the lowest posed pad with the base of the movement hull.
		# Rotation never changes the simulated centre's trajectory.
		var bottom := INF
		for pad in Survey.pads(body):
			bottom = minf(bottom,pad.point.y-pad.radius-actor.global_position.y)
		body.position.y -= bottom*(1.-blend)
	return airborne and not holding

## Brace on the palms when the full horizontal hull cannot yet unfold.
## Keep the knees tucked inside the upright footprint until there is room.
func _kneel(body:WayfarerRig) -> void:
	body.core.position = Vector3(0,.39,.29)
	body.core.rotation = Vector3(-1.17,0,0)
	var travel := minf(1.,actor.velocity.length()/.65)
	for limb in body.limbs:
		var side:float = limb.side
		var stroke := side*sin(body.gait_phase)*travel
		limb.thigh.rotation = Vector3(1.98,0,side*.04)
		limb.shin.rotation = Vector3(-2.42,0,0)
		limb.foot.rotation = Vector3(1.26,0,0)
		var grip := Vector3(.263*side,.051+.06*maxf(0.,-stroke),-.137+.083*stroke)
		var wrist := Transform3D(Basis(Vector3.LEFT,Vector3.BACK,Vector3.UP),grip)
		body.reach_arm(limb,actor.global_transform*wrist,1.)

func sweep(delta:float) -> void:
	if _committed or zero_g: return
	var hits := _survey.trace(actor,rig,delta)
	resolve(hits,_age-delta,delta)

func resolve(hits:Array,step:float,delta:float) -> void:
	if _committed: return
	hits.sort_custom(Survey.before)
	for hit:Dictionary in hits:
		if hit.speed<.12: continue
		var stamp:float = step + hit.fraction*delta
		hit.time = stamp
		hit.result = "below break load"
		if hit.load >= FAIL_LOAD and stamp<=_struck+COUPLING and failed.size()<2:
			var slot:String = hit.region
			if slot in ["head","torso"]:
				# Transfer via the nearest measured shoulder/hip. The lever
				# and partition are evaluated at this instant of contact.
				var nearest := INF
				for i in 4:
					var limb := rig.limbs[i%2]
					var joint:Node3D = limb.shoulder if i<2 else limb.thigh
					var d := joint.global_position.distance_to(hit.point)
					if d < nearest:
						nearest = d
						slot = SLOTS[i]
				hit.load *= clampf(1.-nearest*.49,.48,.88)
			if slot in failed: hit.result = "existing failure"
			if hit.load>=FAIL_LOAD and slot not in failed:
				_struck = minf(_struck,stamp)
				set_condition(failed+[slot],noisy,upgraded)
				hit.result = "direct overload" if slot==hit.region else "transferred overload"
				hit.lost = slot
				FacilitySound.play(actor,&"wrench_snap",.9,hit.point)
				actor.locomotion.report("%s drive offline" % slot.replace("_"," ").capitalize())
		elif hit.load>=FAIL_LOAD: hit.result = "same incident · isolated"
		if traces.size()<48 or hit.has("lost"): traces.append(hit)

func after_slide(_delta:float) -> void:
	# The contact survey samples before sliding. After root movement re-seat
	# the wrists on the same anchors for the rendered frame.
	if gripping() and actor.physical_grip.attachment_valid():
		for limb in rig.limbs:
			rig.pose_grip_arm(limb,actor.physical_grip.hand_point(limb.side))
	if actor.is_on_floor() and absf(actor.velocity.y)<.05 and not zero_g:
		_quiet += 1
		if _quiet>=12: _committed = true
	else: _quiet = 0

## A settled checkpoint already consumed the incident. Do not classify the
## first floor snap during rehydration as another fall.
func restore_settled() -> void:
	_swim = 0.
	zero_g = false
	_committed = true
	_load_age = 2.
	_quiet = 12
