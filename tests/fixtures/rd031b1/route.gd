extends "res://tests/validate_storage_cells.gd"
## A supported floor start at the cradle. The test sends move_forward,
## controller turns and E events. No actor repositioning after world load.
const Plan = preload("res://scripts/builder/plan.gd")
const Runtime = preload("res://scripts/builder/runtime.gd")
const Files = preload("res://scripts/builder/files.gd")
const Controls = preload("res://scripts/builder/play_controls.gd")
const GUIDE := [
	[Vector3(13.9,4.8,-1.15),"recovery",""],
	[Vector3(11.4,4.8,0),"recovery","iris"],
	[Vector3(8.,4.8,0),"overlook",""],
	[Vector3(8.,4.8,-4.),"overlook",""],
	[Vector3(-3.6,0,-4.),"overlook",""],
	[Vector3(-7.5,0,0),"overlook",""],
	[Vector3(-16.2,0,0),"throat",""],
	[Vector3(-25.2,0,0),"lock","hall_in"],
	[Vector3(-28.4,0,0),"hall",""]]
var history := []
var controls
var stair_samples := 0
var unmapped := 0

func visit(goal:Vector3, expected:String) -> bool:
	var delta := (goal-otis.position).slide(Vector3.UP)
	otis.locomotion.try_turn(atan2(-delta.x,-delta.z)-otis.rotation.y)
	var heading := delta.normalized()
	Input.action_press("move_forward")
	for tick in 420:
		await physics_frame
		var room:FacilityRoom = facility.location_at(otis.position+Vector3.UP*.08)
		if not room: unmapped+=1
		elif history.is_empty() or history.back()!=room.room_id: history.append(room.room_id)
		if otis.position.y>.10 and otis.position.y<4.7 and absf(otis.position.z+4.)<1. and otis.is_on_floor():
			stair_samples+=1
		var speed := otis.velocity.dot(heading)
		if heading.dot(goal-otis.position)<=speed*speed/(2.*otis.acceleration): break
	Input.action_release("move_forward")
	await frames(20)
	var end:FacilityRoom = facility.location_at(otis.position+Vector3.UP*.08)
	var ok:bool = end and end.room_id==expected and otis.is_on_floor() and otis.position.distance_to(goal)<.35
	print("Route · ",expected," / ",otis.position)
	check(ok,"Expected %s at %s, reached %s" % [expected,goal,otis.position])
	return ok

func operate(id:String) -> bool:
	var door:Node = facility.builder_doors[id]
	check(controls.selected==door and not door.opened,"E targets "+id)
	for down in [true,false]:
		var e := InputEventKey.new()
		e.keycode=KEY_E
		e.physical_keycode=KEY_E
		e.pressed=down
		root.push_input(e,true)
		await frames(2)
	await frames(82)
	check(door.opened and not door.moving,"Door opened through player controls · "+id)
	return door.opened

func run() -> void:
	var doc := Files.read_plan("res://data/builder/RD-Stage01-First-Awakening-v02.rdplan")
	facility=Runtime.create(doc,"@point",{},Vector3(15.2,4.8,-2.42))
	root.add_child(facility)
	current_scene=facility
	var issue:String=await facility.world_restored
	check(issue=="","Supported start on the cradle · "+issue)
	if issue=="":
		otis=facility.get_node("Otis")
		if DisplayServer.get_name()=="headless":
			otis.locomotion.free()
			otis.locomotion=HeadlessLocomotion.new()
			otis.add_child(otis.locomotion)
		controls=Controls.new()
		facility.add_child(controls)
		await frames(12)
		check(facility.wake.service.on_pad(),"Fixture starts on the service strip")
		for target in GUIDE:
			if not await visit(target[0],target[1]): break
			if target[2]!="" and not await operate(target[2]): break
		check(history==["recovery","overlook","throat","lock","hall"] and unmapped==0,"No unmapped passage or skipped chamber")
		check(stair_samples>40,"Supported descent on the right stair")
		check(facility.wake.motion.noisy and facility.wake.motion.failed.is_empty(),"A working ankle can be left alone")
		print("Route · ",history," · grounded stair ticks ",stair_samples," · unmapped ",unmapped)
	facility.queue_free()
	await frames(6)
	await threshold(doc)
	print("RD-031B.1 traversal · %d checks · %d failures"%[checks,failures])
	quit(int(failures>0))

# Separate floating-start fixture. Set the two test articles near the open
# aperture before construction. Travel, throw impulse, gravity and ownership
# below are all live. Selection uses the actor's regular sight query.
func threshold(source:Dictionary) -> void:
	var doc := source.duplicate(true)
	var start := Plan.get_record(doc,"otis")
	start.merge({"x":-3.6,"y":.3,"z":0.,"vx":0.,"vy":0.,"vz":0.},true)
	Plan.get_record(doc,"iris").open = true
	var hold := Plan.get_record(doc,"drift_00")
	var launch := Plan.get_record(doc,"drift_03")
	for item in [hold,launch]:
		item.merge({"vx":0.,"vy":0.,"vz":0.,"pitch":0.,"roll":0.,"yaw":0.,"y":1.72},true)
	hold.x=-4.45
	hold.z=.28
	launch.x=-4.08
	launch.z=-.14
	facility = Runtime.create(doc)
	root.add_child(facility)
	current_scene = facility
	var issue:String = await facility.world_restored
	check(issue=="","Threshold setup · "+issue)
	if issue=="":
		otis=facility.get_node("Otis")
		var wake=facility.wake
		var part:InteractableObject=facility.builder_items[hold.id]
		var thrown:InteractableObject=facility.builder_items[launch.id]
		var serial := WorldEntities.id_for(part)
		await frames(56)
		check(is_zero_approx(part.gravity_scale) and is_zero_approx(thrown.gravity_scale),"Weightless stock inside")
		otis.camera.look_at(part.global_position)
		var grip := otis.placement
		check(grip.begin_world(part),"Sighted precision grab · "+grip.last_grab_feedback)
		grip.adjust_distance(7)
		await frames(32)
		print("Held in transfer bay ",part.global_position," g ",part.gravity_scale)
		check(grip.is_grabbing() and part.position.x<10. and part.gravity_scale>0. and is_zero_approx(otis.gravity),"Held load crosses into normal gravity")
		grip.adjust_distance(-7)
		await frames(32)
		check(grip.is_grabbing() and part.position.x>10.2 and is_zero_approx(part.gravity_scale),"Re-enter the zero-g room while holding")
		var reach:float = (otis.camera.global_position.x-10.15)/otis.camera.global_basis.z.x
		grip.adjust_distance((reach-grip.distance)/grip.wheel_step)
		await frames(36)
		check(grip.confirm(),"Leave stock on the recovery half of the sill")
		await frames(8)
		print("Left in threshold ",part.global_position," g ",part.gravity_scale)
		check(absf(part.position.x-10.15)<.025 and is_zero_approx(part.gravity_scale),"Threshold half resolves to the wake chamber")
		otis.camera.look_at(thrown.global_position)
		var hit := otis.target_hit(false)
		check(hit.get("collider")==thrown and otis.physical_grip.begin(hit),"Two hands on loose stock at shoulder height")
		check(otis.locomotion.request_jump(),"Push loose stock into flight")
		await frames(34)
		print("Released stock ",thrown.position," velocity ",thrown.linear_velocity," recoil ",otis.velocity," g ",thrown.gravity_scale)
		check(thrown.position.x<10. and thrown.gravity_scale>0. and thrown.linear_velocity.y<-.4 and otis.velocity.x>.05,"Thrown load crosses and falls while Otis recoils")
		while wake.ticks<wake.transition-1: await physics_frame
		check(is_zero_approx(part.gravity_scale) and absf(part.position.x-10.15)<.025,"Doorway article remains afloat until contactor")
		await frames(1)
		check(part.gravity_scale>0. and otis.gravity>0.,"Same-step threshold and actor restoration")
		await frames(105)
		check(part.position.y<5. and serial==WorldEntities.id_for(part) and thrown.position.y<5.,"Both loads settle with original identities")
	facility.queue_free()
	await frames(6)
