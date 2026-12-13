extends SceneTree
## Isolated physical courses share the ordinary Facility, article factory and Jolt world.
const ORIGIN := Vector3(85, 8, 0)
const TICK := 1.0 / 60.0
var facility: Node3D
var course: Node3D
var probe: ObservationProbe
var checks := 0
var failures := 0
var probe_audio := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func box(position: Vector3, size: Vector3, body: PhysicsBody3D = null) -> PhysicsBody3D:
	if body == null: body = StaticBody3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	course.add_child(body)
	body.position = position
	return body

func fresh(at: Vector3, activate := true) -> void:
	if is_instance_valid(probe):
		probe.queue_free()
	if is_instance_valid(course):
		course.queue_free()
	await frames(3)
	course = Node3D.new()
	facility.add_child(course)
	course.position = ORIGIN
	var supply: ScrapSupply = facility.scrap_supply
	probe = supply.create_article(ObservationProbe.recipe(),supply.next_id,Transform3D(Basis.IDENTITY,ORIGIN+at))
	if activate: probe.launch()
	await frames(2)

func command(direction: Vector3, ticks: int, precision := false) -> void:
	for tick in ticks:
		probe.set_command(direction,precision)
		await physics_frame

func settle(mode: String, limit := 180) -> bool:
	for tick in limit:
		if probe.mode == mode: return true
		await physics_frame
	return probe.mode == mode

func ordinary_takeoff() -> void:
	await fresh(Vector3(0,0.12,0),false)
	box(Vector3(0,-0.10,0),Vector3(1.5,0.2,1.5))
	await frames(90)
	var ground_height := probe.global_position.y-ORIGIN.y
	check(probe.mode=="idle" and ground_height>0.02 and ground_height<0.06,"Unpiloted deployed article settles physically on the slab")
	check(probe.launch(),"Ordinary landed article accepts flight activation")
	await command(Vector3.UP,20,true)
	var height := probe.global_position.y-ORIGIN.y
	check(height>ground_height+0.12 and probe.shell.deploy<0.05,"Physical takeoff clears the slab with retracted legs")
	print("Takeoff: idle center %.4f m; height %.4f m after one-third second" % [ground_height,height])

func free_flight() -> void:
	await fresh(Vector3.ZERO)
	var start := probe.global_position
	await command(Vector3.ZERO,120)
	var drift := start.distance_to(probe.global_position)
	check(probe.mode=="flight" and drift<0.08,"Launched probe hovers at its starting point")
	var maximum_accel := 0.0
	var previous := probe.linear_velocity
	for tick in 90:
		probe.set_command(Vector3.FORWARD,false)
		await physics_frame
		maximum_accel = maxf(maximum_accel,previous.distance_to(probe.linear_velocity)/TICK)
		previous = probe.linear_velocity
	var cruise := -probe.linear_velocity.z
	check(cruise>=8.0 and cruise<=10.0 and maximum_accel<120,"Bounded acceleration to ordinary flight speed")
	start = probe.global_position
	var stopping_ticks := 0
	while probe.linear_velocity.length()>0.05 and stopping_ticks<120:
		await command(Vector3.ZERO,1)
		stopping_ticks += 1
	var stopping := start.distance_to(probe.global_position)
	check(stopping_ticks>1 and stopping_ticks<100 and stopping>0.03,"Neutral demand physically decelerates to hover")
	await command(Vector3.RIGHT,90,true)
	var fine := probe.linear_velocity.x
	check(fine>=0.7 and fine<=1.3,"Precision flight tracks metre-per-second lateral demand")
	await command(Vector3.LEFT,45)
	check(probe.linear_velocity.x < -4,"Lateral reversal responds to sustained opposite demand")
	await command(Vector3.UP,60)
	var ascent := probe.linear_velocity.y
	await command(Vector3.DOWN,60)
	check(ascent>4 and probe.linear_velocity.y < -4,"The probe climbs and descends under direct command")
	await command(Vector3.ZERO,90)
	probe.apply_torque_impulse(Vector3.RIGHT*0.0007)
	await frames(1)
	var spin := probe.angular_velocity.length()
	await command(Vector3.ZERO,100)
	var recovery_angle := rad_to_deg(probe.global_basis.y.angle_to(Vector3.UP))
	check(spin>1 and probe.angular_velocity.length()<0.12 and recovery_angle<2.0,"Bounded attitude control recovers from an angular disturbance")
	print("Attitude recovery: initial %.2f rad/s, %.2f degrees from level after 100 ticks" % [spin,recovery_angle])
	var found := probe.nest()
	await frames(60)
	check(not found and probe.mode=="flight" and probe.linear_velocity.length()<0.08,"Nest without reachable geometry leaves stable hover")
	print("Flight: hover drift %.4f m; cruise %.3f m/s; max acceleration %.2f m/s²; stop %.3f m in %.3f s; precision %.3f m/s" % [drift,cruise,maximum_accel,stopping,TICK*stopping_ticks,fine])

func clearance_flight() -> void:
	# A 120 mm clear slot followed by a solid 10 mm backstop.
	await fresh(Vector3(0,0,1.5))
	box(Vector3(-0.56,0,0),Vector3(1,1,0.04))
	box(Vector3(0.56,0,0),Vector3(1,1,0.04))
	box(Vector3(0,0,-2),Vector3(3,3,0.010))
	var closest := 10.0
	for tick in 120:
		probe.set_command(Vector3.FORWARD,false)
		await physics_frame
		closest = minf(closest,probe.global_position.z-ORIGIN.z)
	check(closest < -1.7 and closest > -2.005,"Probe clears the 120 mm slot and stops on a 10 mm solid plate")
	await command(Vector3.BACK,50)
	check(probe.global_position.z-ORIGIN.z > 0.2,"Reverse input frees the probe from a sustained physical obstruction")
	print("Clearance: minimum center Z %.4f m at plate face -1.995 m" % closest)

func blocked_nest() -> void:
	await fresh(Vector3(0,0.27,0))
	box(Vector3(0,-0.05,0),Vector3(1,0.10,1))
	for side: float in [-1.0,1.0]:
		box(Vector3(side*0.275,0.13,0),Vector3(0.50,0.04,1))
	await frames(4)
	probe.nest(Vector3.DOWN)
	await frames(240)
	var height := probe.global_position.y-ORIGIN.y
	check(height>0.15 and probe.mode=="flight" and not probe.status.is_empty(),"Floor visible through a 50 mm slot is unreachable; Nest stops and reports it")
	print("Obstructed Nest: center %.4f m, mode %s, status %s" % [height,probe.mode,probe.status])

func closing_nest() -> void:
	await fresh(Vector3(0,0.30,0))
	box(Vector3(0,-0.05,0),Vector3(1,0.10,1))
	await frames(3)
	check(probe.nest(Vector3.DOWN),"Clear contact path accepts Nest before shutter moves in")
	await frames(3)
	box(Vector3(0,0.13,0),Vector3(1,0.04,1))
	var ticks := 0
	while probe.mode=="approach" and ticks<180:
		await physics_frame
		ticks += 1
	check(probe.mode=="flight" and not probe.status.is_empty() and probe.global_position.y-ORIGIN.y>0.15,"New obstruction during accepted Nest returns the probe to hover")
	print("Closing shutter: recovered in %.3f s; %s" % [ticks*TICK,probe.status])

func traversal(label: String, normal: Vector3, tangent: Vector3, next_normal: Vector3) -> void:
	# Perpendicular inside faces meet at the origin. Each ends four metres behind the corner.
	var start := normal*0.15 - tangent*0.65
	await fresh(start)
	var across := normal.cross(tangent).abs()
	box(-normal*0.10-tangent*2.0,normal.abs()*0.20+tangent.abs()*4.0+across*2.0)
	box(tangent*0.10+normal*2.0,tangent.abs()*0.20+normal.abs()*4.0+across*2.0)
	await frames(3)
	var attached := probe.attach_surface(-normal)
	check(attached and await settle("surface"),"Acquire "+label)
	var entry := probe.global_position
	var changed := false
	var transition_step := 0.0
	for tick in 300:
		var old := probe.global_position
		await command(tangent,1)
		transition_step = maxf(transition_step,probe.global_position.distance_to(old))
		if probe.mode=="surface" and probe.up_normal.dot(next_normal)>0.90:
			changed = true
			break
	var progress := (probe.global_position-entry).dot(tangent)
	check(changed and probe.mode=="surface" and progress>0.25 and transition_step<0.10,"Physically walk and round "+label)
	entry = probe.global_position
	await command(normal,75)
	var onward := (probe.global_position-entry).dot(normal)
	check(probe.global_basis.y.dot(next_normal)>0.96,"Physical chassis turns to its support normal after "+label)
	check(probe.mode=="surface" and probe.up_normal.dot(next_normal)>0.9 and onward>0.20,"Walk away on the new face after "+label)
	probe.detach_surface()
	await command(next_normal,45)
	check(probe.mode=="flight" and (probe.global_position-entry).dot(next_normal)>0.20,"Detach and clear the new face after "+label)
	print("%s: initial travel %.3f m; onward %.3f m; maximum transition step %.4f m" % [label,progress,onward,transition_step])

func unsupported_gap() -> void:
	await fresh(Vector3(-0.4,0.15,0))
	box(Vector3(-1,-0.10,0),Vector3(2,0.2,1))
	box(Vector3(1.3,-0.10,0),Vector3(1.4,0.2,1))
	await frames(3)
	check(probe.attach_surface(Vector3.DOWN) and await settle("surface"),"Acquire narrow platform")
	await command(Vector3.RIGHT,180)
	var offset := probe.global_position-ORIGIN
	check(offset.x<0.28,"Surface walking cannot bridge a 0.6 m unsupported gap")
	print("Gap: edge x=0.000 m, final center x=%.4f m, mode %s" % [offset.x,probe.mode])

func panel_seam_and_narrow_footing() -> void:
	await fresh(Vector3(-0.30,0.15,0))
	box(Vector3(-0.50,-0.10,0),Vector3(1,0.20,1))
	box(Vector3(0.50,-0.10,0),Vector3(1,0.20,1))
	await frames(3)
	check(probe.attach_surface(Vector3.DOWN) and await settle("surface"),"Acquire first of two separate flush panels")
	await command(Vector3.RIGHT,110)
	var x := probe.global_position.x-ORIGIN.x
	check(probe.mode=="surface" and x>0.15,"Cross a flush seam between separate floor panels")
	print("Panel seam: final center x=%.4f m beyond seam at zero, mode %s" % [x,probe.mode])
	await fresh(Vector3(0,0.15,0))
	box(Vector3(0,-0.05,0),Vector3(0.010,0.10,0.010))
	await frames(3)
	probe.nest(Vector3.DOWN)
	await frames(120)
	check(probe.mode=="flight","A 10 mm perch cannot support the deployed feet")

func moving_nest() -> void:
	await fresh(Vector3(0,0.25,0))
	var slide := RigidBody3D.new()
	slide.mass = 35
	slide.axis_lock_linear_y = true
	slide.lock_rotation = true
	slide.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	slide.linear_damp = 0
	box(Vector3(0,-0.1,0),Vector3(2,0.2,2),slide)
	await frames(2)
	var initial := probe.global_position
	var accepted := probe.nest(Vector3.DOWN)
	var step := initial.distance_to(probe.global_position)
	var approach_ticks := 0
	while accepted and probe.mode!="nested" and approach_ticks<180:
		var previous := probe.global_position
		await physics_frame
		step = maxf(step,previous.distance_to(probe.global_position))
		approach_ticks += 1
	check(accepted and probe.mode=="nested" and approach_ticks>1 and step<0.05,"Nest approaches physical contact over multiple ticks")
	var local := slide.to_local(probe.global_position)
	await frames(120)
	var drift := local.distance_to(slide.to_local(probe.global_position))
	check(probe.mode=="nested" and drift<0.035,"Nested body holds station on the support")
	check(probe.shell.deploy>0.95,"Four-foot stance fully deploys while nested")
	check(probe.launch(),"Pilot can resume from a stationary nest")
	await command(Vector3.UP,12,true)
	await command(Vector3.ZERO,16)
	check(probe.mode=="flight" and probe.shell.deploy<0.05,"Reactivating a nest retracts the feet and releases the anchor")
	check(probe.nest(Vector3.DOWN) and await settle("nested"),"Probe reacquires the same moving-table fixture")
	local = slide.to_local(probe.global_position)
	var previous_support := slide.global_position
	slide.apply_central_impulse(Vector3.RIGHT*slide.mass*0.40)
	await frames(90)
	var travel := previous_support.distance_to(slide.global_position)
	var relative := local.distance_to(slide.to_local(probe.global_position))
	check(travel>0.3 and ((probe.mode=="nested" and relative<0.12) or probe.mode=="flight"),"Moving physical support carries the probe or releases it safely")
	print("Nest: contact in %.3f s; max step %.4f m; static drift %.4f m; support traveled %.3f m, local drift %.4f m, mode %s" % [approach_ticks*TICK,step,drift,travel,relative,probe.mode])
	slide.queue_free()
	await frames(60)
	check(probe.mode=="flight" and probe.linear_velocity.length()<0.30,"Lost support releases adhesion and leaves a controllable hover")
	await command(Vector3.UP,35)
	check(probe.linear_velocity.y>2,"Direct upward flight works after support deletion")

func precontact_force() -> void:
	await fresh(Vector3(0.30,0,0))
	var panel := RigidBody3D.new()
	panel.mass = 0.30
	panel.axis_lock_linear_y = true
	panel.axis_lock_linear_z = true
	panel.lock_rotation = true
	box(Vector3(-0.01,0,0),Vector3(0.02,0.70,0.70),panel)
	await frames(5)
	var initial := panel.global_position
	check(probe.nest(Vector3.LEFT),"Light sliding panel is a valid Nest candidate")
	await frames(8)
	var distance := probe.global_position.x-(panel.global_position.x+0.01)
	var movement := panel.global_position.distance_to(initial)
	check(distance>0.12 and movement<0.001,"Approach thrust cannot pull a movable support before feet reach it")
	print("Pre-contact: %.4f m center to face after 8 ticks; %.5f m movement of a 0.30 kg panel" % [distance,movement])

func fabricated_deck() -> void:
	await fresh(Vector3(0,0.22,0))
	var supply: ScrapSupply = facility.scrap_supply
	var plate_recipe: Dictionary
	for recipe in supply.catalog:
		if recipe.recipe=="flat_plate_750mm": plate_recipe=recipe
	var plates: Array[InteractableObject] = []
	var thickness: float = plate_recipe.size.y
	for i in 2:
		var at := ORIGIN+Vector3.UP*(0.001+thickness*(float(i)+0.5))
		var plate := supply.create_article(plate_recipe,supply.next_id,Transform3D(Basis.IDENTITY,at))
		facility.fastening.sync_body_transform(plate)
		plates.append(plate)
	var bolt: InstalledFastener = facility.fastening.create_round(FasteningTool.GRADES[1])
	var issue: String = facility.fastening.install(bolt,plates[1].global_position+Vector3(0.23,thickness*0.5+0.01,0),Vector3.DOWN,0.15)
	check(issue.is_empty(),"Two ordinary production plates bolt into an independent moving support: "+issue)
	if not issue.is_empty(): return
	box(Vector3(0,-0.1,0),Vector3(5,0.2,5))
	await frames(40)
	check(probe.nest(Vector3.DOWN) and await settle("nested"),"Nest on bolted deck")
	var deck: RigidBody3D = plates[1].assembly_root()
	var top := plates[1]
	check(probe.support==top,"Compound ray resolves the actual upper member of the deck")
	var relative := top.to_local(probe.global_position)
	var start := deck.global_position
	deck.apply_central_impulse(Vector3.RIGHT*deck.mass*1.8)
	await frames(65)
	var travel := start.distance_to(deck.global_position)
	var drift := relative.distance_to(top.to_local(probe.global_position))
	check(travel>0.04 and probe.mode=="nested" and drift<0.035,"Probe follows a genuinely bolted unrestrained deck across the slab")
	facility.fastening.remove(bolt)
	await frames(60)
	check((probe.mode=="nested" and probe.support==top and top.assembly_root()==top) or probe.mode=="flight","Unbolting a supporting deck member preserves a valid support or releases the probe")
	print("Fabricated deck: assembly travel %.3f m, local drift %.4f m; after disassembly %s" % [travel,drift,probe.mode])

func record_cue(cue: StringName, source: Node3D, voice: AudioStreamPlayer3D) -> void:
	if source is ObservationProbe and voice.stream != null:
		probe_audio[cue] = int(probe_audio.get(cue,0))+1

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 25
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready: await physics_frame
	facility.get_node("FacilityAudio").cue_started.connect(record_cue)
	await ordinary_takeoff()
	await free_flight()
	await clearance_flight()
	await blocked_nest()
	await closing_nest()
	await traversal("floor to wall",Vector3.UP,Vector3.RIGHT,Vector3.LEFT)
	await traversal("wall to ceiling",Vector3.LEFT,Vector3.UP,Vector3.DOWN)
	await traversal("wall to adjacent wall",Vector3.LEFT,Vector3.FORWARD,Vector3.BACK)
	await unsupported_gap()
	await panel_seam_and_narrow_footing()
	await moving_nest()
	await precontact_force()
	await fabricated_deck()
	check(probe_audio.has(&"probe_hover") and probe_audio.has(&"probe_latch") and probe_audio.has(&"probe_tick"),
		"Physical activation, leg deployment and walking produce spatial audio voices")
	print("Spatial cues from the production probe: ",probe_audio)
	facility.queue_free()
	await frames(3)
	print("RD-025 independent flight and surface audit: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
