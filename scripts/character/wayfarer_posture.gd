extends RefCounted
## Reversible stand -> squat -> kneel -> crawl. Index 1 is the squat.
## The controller checks and installs the destination collider before these poses.
var phase := 0.
var low := 0.
var knees := 0.
var prone := 0.

func advance(goal: int,delta: float) -> void:
	# Consume real time across a boundary even when both keys are crossed.
	var clock := minf(phase,1.)*.16 + maxf(0.,phase-1.)*.32
	var destination := minf(goal,1.)*.16 + maxf(0.,goal-1.)*.32
	clock = move_toward(clock,destination,delta)
	phase = clock/.16 if clock<=.16 else 1.+(clock-.16)/.32
	low = smoothstep(0.,1.,phase)
	knees = smoothstep(1.,1.58,phase)
	prone = smoothstep(1.58,2.,phase)

func pose(rig: Node3D,core: Node3D,stride: float,wave: float,aim: float) -> void:
	# Specify the hip path in actor space. Rotating the parent around the
	# standing origin alone makes the pelvis rise as the head goes down.
	var squat := Vector3(0,.475+.018*stride*absf(wave),.105)
	var kneel := Vector3(.036,.507,.036)
	var crawl := Vector3(wave*stride*.018,.239+aim*.018,-.085)
	var pelvis := Vector3(0,.94,0).lerp(squat,low).lerp(kneel,knees).lerp(crawl,prone)
	pelvis.y += .018*sin(PI*knees)
	rig.rotation.x = (-PI*.5+.1)*smoothstep(1.,2.,phase)
	core.position = Vector3(0,lerpf(.94,.475,low)+.465*knees,0)
	core.rotation = Vector3(lerpf(lerpf(-.245*low,-1.28,knees),-PI*.5+.1,prone)-rig.rotation.x,
		.028*stride*wave*prone,.021*(knees-prone))
	rig.position = pelvis - rig.basis*core.position

func leg(actor: OtisController,limb: Dictionary,wave: float,stride: float,direction: Vector3) -> void:
	# First articulate the ankle against a stationary sole. For the knee
	# transfer, let each trailing ankle sweep backwards as the thigh folds.
	var thigh: Node3D = limb.thigh
	var shin: Node3D = limb.shin
	var foot: Node3D = limb.foot
	var hip := actor.to_local(thigh.global_position)
	var first: float = shin.get_parent().position.length()
	var second: float = foot.get_parent().position.length()
	var sole := Vector3(.132*limb.side,.091,0.) + direction*wave*.158*stride
	sole.y += .064*stride*maxf(0.,wave)
	var delta := sole-hip
	var d := clampf(delta.length(),absf(first-second)+.001,first+second-.001)
	var knee := acos(clampf((d*d-first*first-second*second)/(2.*first*second),-1.,1.))
	var roll := atan2(delta.x,-delta.y)
	var pitch := atan2(-delta.z,Vector2(delta.x,delta.y).length()) + atan2(second*sin(knee),first+second*cos(knee))
	var shin_pitch := pitch-knee
	if knees>0.:
		# Delay the far knee until weight is over the leading side. The
		# opposite knee lifts as its diagonal palm leaves the ground.
		var fold := smoothstep(1.0 if limb.side>0 else 1.10,1.58,phase)
		var pad := .074 + .052*maxf(0.,wave)*stride*prone
		var floor_pitch := acos(clampf((hip.y-pad)/first,0.,1.))
		pitch = lerpf(pitch,-floor_pitch,fold)
		if absf(pitch)<floor_pitch: pitch = -floor_pitch
		roll = lerpf(roll,limb.side*(.12+.15*stride*maxf(0.,wave)),fold)
		var knee_height := hip.y-first*cos(pitch)*cos(roll)
		shin_pitch = -acos(clampf((knee_height-(.091+.055*knees))/second,-1.,1.))
	thigh.global_basis = actor.global_basis*Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,pitch)
	shin.rotation = Vector3(shin_pitch-pitch,0,0)
	foot.global_basis = actor.global_basis*Basis(Vector3.RIGHT,-.25*knees)
