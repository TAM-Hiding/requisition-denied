extends "res://tests/validate_storage_cells.gd"
## Controlled physics fixtures. This is a separate, instrumented drop chamber.
## The full authored introduction and checkpoint paths run independently.
const Motion := preload("res://scripts/awakening/motion.gd")
const Survey := preload("res://scripts/awakening/contact_survey.gd")
const OTIS := preload("res://scenes/otis.tscn")
class Bed extends Node3D:
	var fastening := FasteningSystem.new()
	func _ready() -> void:
		add_child(fastening)

var motion: Motion
var conduit: StaticBody3D

func wall(title:String,at:Vector3,size:Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.position = at
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	facility.add_child(body)
	return body

func spawn(at:=Vector3(0,9.85,0)) -> void:
	if is_instance_valid(otis):
		otis.free()
		motion.free()
	otis = OTIS.instantiate()
	otis.position = at
	facility.add_child(otis)
	if DisplayServer.get_name()=="headless":
		otis.locomotion.free()
		otis.locomotion = HeadlessLocomotion.new()
		otis.add_child(otis.locomotion)
	else: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	motion = Motion.new()
	facility.add_child(motion)
	motion.setup(facility,otis)
	await frames(3)

func run() -> void:
	facility = Bed.new()
	root.add_child(facility)
	current_scene = facility
	facility.set_meta("design_id","Test bed")
	preload("res://scripts/builder/shell.gd")._slab(facility,PackedVector3Array([
		Vector3(-15,0,-15),Vector3(15,0,-15),Vector3(15,0,15),Vector3(-15,0,15)]),-.2,.2,false)
	conduit = wall("Rod",Vector3(0,6,-.49),Vector3(.115,12,.115))
	conduit.set_meta("wake_conduit",true)
	await spawn()
	await catch_and_slide()
	await releases()
	await falls()
	await strikes()
	await comparisons()
	await states()
	facility.queue_free()
	await frames(5)
	print("RD-031B.1 contacts · ",checks," checks · ",failures," failures")
	quit(1 if failures else 0)

func snapshot(label:String) -> void:
	var row := {}
	for pad in Survey.pads(motion.rig): row[pad.region+"."+pad.pad] = pad.point
	print(label,"  ",row)

func catch_and_slide() -> void:
	var start := otis.global_position
	Input.action_press("move_forward")
	await frames(40)
	snapshot("Flail")
	Input.action_release("move_forward")
	check(start.distance_to(otis.global_position)<.001,"No translation in free drift")
	await frames(15)
	var hit := otis.target_hit(false)
	check(hit.get("collider")==conduit and otis.physical_grip.begin(hit),"Real shoulder reach")
	await frames(70)
	check(motion.gripping(),"Held before restoration")
	var at := otis.position.y
	motion.zero_g = false
	await frames(24)
	snapshot("Load")
	print("Sag ",at-otis.position.y," force ",otis.physical_grip.force_n)
	check(motion.gripping() and at-otis.position.y>.02 and at-otis.position.y<.15,"Supported load")
	Input.action_press("move_back")
	Input.action_press("locomotion_sprint")
	await frames(170)
	Input.action_release("move_back")
	await frames(60)
	print("Brake ",otis.position," velocity ",otis.velocity)
	check(motion.gripping() and absf(otis.velocity.y)<.03 and otis.position.y<7.,"Brake")
	Input.action_press("move_back")
	var ticks := 170
	while not otis.is_on_floor() and ticks<620:
		await physics_frame
		ticks += 1
	Input.action_release("move_back")
	Input.action_release("locomotion_sprint")
	check(motion.gripping() and otis.is_on_floor(),"Hold to floor")
	otis.physical_grip.release()
	await frames(18)
	print("Slide active seconds ",ticks/60.," height ",otis.position.y," traces ",motion.traces)
	check(motion.settled() and motion.failed.is_empty(),"Safe landing")

func falls() -> void:
	for axis in ["","move_left","move_right"]:
		await spawn(Vector3(3,9.85,0))
		if axis!="": Input.action_press(axis)
		motion.zero_g = false
		await frames(82)
		snapshot("Fall "+axis)
		if axis!="": Input.action_release(axis)
		await frames(44)
		print("Freefall ",axis," ",motion.failed," ",motion.traces.filter(func(t): return t.has("lost")))
		check(motion.settled() and motion.failed.size() in [1,2],"Damaging descent "+axis)

func strikes() -> void:
	for region in ["head","torso","left_arm","right_arm","left_leg","right_leg"]:
		await spawn(Vector3(4,4,0))
		var pad:Dictionary
		for row in Survey.pads(motion.rig):
			if row.region==region:
				pad=row
				break
		var block := wall("Fixture",pad.point-Vector3.UP*(pad.radius+.21),Vector3(.09,.2,.09))
		await frames(1)
		var hits := Survey.new().survey(otis,[pad],Vector3.DOWN*14.,1./60.)
		motion.resolve(hits,.1,1./60.)
		print("Fixture ",region," ",hits)
		check(not hits.is_empty() and hits[0].region==region and motion.failed.size()==1,"Strike "+region)
		block.free()

func states() -> void:
	var failures_list := [[]]
	for i in 4:
		failures_list.append([Motion.SLOTS[i]])
		for j in range(i+1,4):
			failures_list.append([Motion.SLOTS[i],Motion.SLOTS[j]])
	for lost in failures_list:
		await spawn(Vector3(7,.03,0))
		motion.restore_settled()
		motion.set_condition(lost,true,false)
		await frames(20)
		Input.action_press("move_forward")
		Input.action_press("locomotion_sprint")
		await frames(60)
		var speed := -otis.position.z
		Input.action_release("move_forward")
		Input.action_release("locomotion_sprint")
		print("Fixture ",lost," 1 s movement ",speed," stance ",otis.locomotion.posture)
		check(speed>.28 and (not motion.legs_out or speed<1.5),"Available drive "+str(lost))

func releases() -> void:
	await spawn()
	check(otis.physical_grip.begin(otis.target_hit(false)),"Acquire conduit before releasing")
	motion.zero_g = false
	Input.action_press("move_back")
	Input.action_press("locomotion_sprint")
	await frames(230)
	Input.action_release("move_back")
	Input.action_release("locomotion_sprint")
	var at := otis.position.y
	check(motion.gripping() and at>4. and at<6.,"Reach midspan")
	otis.physical_grip.release()
	await frames(100)
	check(motion.settled() and not motion.failed.is_empty(),"Half drop damages loaded joint")
	print("Release height ",at," resulting drives ",motion.failed)
	await spawn()
	motion.zero_g = false
	await frames(6)
	check(otis.physical_grip.begin(otis.target_hit(false)),"Catch 100 ms after restoration")
	await frames(50)
	check(motion.gripping() and absf(otis.velocity.y)<.05,"Wrist arrests a recoverable slip")
	await spawn()
	motion.zero_g = false
	await frames(34)
	check(otis.physical_grip.begin(otis.target_hit(false)),"Grip a reachable face at speed")
	await frames(90)
	check(not motion.gripping() and not motion.failed.is_empty(),"Grip fails under excessive drop load")
	await spawn()
	check(otis.physical_grip.begin(otis.target_hit(false)) and motion.push_off(),"Contact permits push-off")
	await frames(15)
	check(not motion.gripping() and otis.position.z>.18,"Momentum persists")
	var tube := RigidBody3D.new()
	tube.mass = 7.
	tube.position = Vector3(4.,11.31,-.52)
	tube.gravity_scale = 0.
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.25,.09,.09)
	shape.shape = box
	tube.add_child(shape)
	facility.add_child(tube)
	await spawn(Vector3(4.,9.85,0))
	otis.camera.look_at(tube.position)
	check(otis.physical_grip.begin(otis.target_hit(false)),"Acquire mobile tube")
	motion.zero_g = false
	tube.gravity_scale = 1.
	await frames(32)
	print("Tube and actor drift ",tube.linear_velocity," ",otis.velocity)
	check(otis.position.y<9. and tube.position.y<10.4,"Loose stock is no support")
	await frames(86)
	otis.physical_grip.release()
	await frames(16)
	check(not motion.failed.is_empty(),"Mobile grip cannot prevent a hard landing")
	tube.free()

func comparisons() -> void:
	await spawn(Vector3(6.,5.,0))
	var pad:Dictionary = Survey.pads(motion.rig)[4]
	var face := wall("Graze",pad.point+Vector3.RIGHT*(pad.radius+.050),Vector3(.09,2.,2.))
	await frames(1)
	var graze := Survey.new().survey(otis,[pad],Vector3(.7,-14,0),1./60.)
	motion.resolve(graze,.1,1./60.)
	print("Side contact ",graze)
	check(graze.size()==1 and graze[0].speed<.8 and motion.failed.is_empty(),"Glancing contact rejects tangential speed")
	face.free()
	var moving := RigidBody3D.new()
	moving.name = "MovingArticle"
	moving.position = pad.point+Vector3.RIGHT*(pad.radius+.35)
	moving.mass = 180.
	moving.gravity_scale = 0.
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.1,.4,.4)
	cs.shape = box
	moving.add_child(cs)
	facility.add_child(moving)
	moving.linear_velocity = Vector3.LEFT*12.
	await frames(1)
	var impact := Survey.new().survey(otis,[pad],Vector3.ZERO,1./60.)
	motion.resolve(impact,.2,1./60.)
	print("Counter-moving article ",impact)
	check(impact.size()==1 and impact[0].speed>11. and motion.failed==[pad.region],"Moving surface transfer")
	moving.free()
	var bounce := wall("Bounce",pad.point-Vector3.UP*(pad.radius+.21),Vector3(.08,.2,.08))
	await frames(1)
	var other := pad.duplicate()
	other.region="right_arm"
	var hits := Survey.new().survey(otis,[other],Vector3.DOWN*14.,1./60.)
	motion.resolve(hits,.33,1./60.)
	check(not hits.is_empty() and motion.failed==[pad.region],"Bounce leaves incident isolated")
	print("Later load ",hits)
	bounce.free()
