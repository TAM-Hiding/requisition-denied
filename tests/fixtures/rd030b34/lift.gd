extends "res://tests/validate_industrial_lifts.gd"
## OC-01, an unpowered machine and a real slab. Only the empty hook
## is staged. All subsequent movement comes from the crane and gravity.
func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready: await physics_frame
	hall = facility.get_node("EngineeringTestHall")
	crane = facility.overhead_crane
	supply = facility.scrap_supply
	for id in [10,11,12]:
		await trial(id)
	facility.queue_free()
	await frames(2)
	print("RD-030B.3 lift · %d checks · %d failures" % [checks, failures])
	quit(int(failures > 0))

func add_runner(leg: VehicleModule) -> InteractableObject:
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	var foot: RigidBody3D = rig.joints.back()
	var sole: Vector3 = rig.datum.global_position
	var axes := foot.global_basis
	var system: FasteningSystem = facility.fastening
	for row in supply.catalog:
		if row.recipe != "flat_bar_650mm": continue
		var pose := Transform3D(axes*Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP),sole+axes.y*.009)
		var bar := supply.create_article(row,supply.next_id,pose)
		bar.lock_rotation = false
		system.sync_body_transform(bar)
		var bolt := system.create_round(FasteningTool.GRADES[1])
		var issue := system.install(bolt,sole+axes.y*.032+axes.z*.07,-axes.y,.12)
		check(issue.is_empty() and bolt.a == bar and bolt.b == foot,"Bolt runner to airborne shoe "+issue)
		return bar
	check(false,"Missing flat bar")
	return null

func trial(id: int) -> void:
	var kit := OemPlatform.assemble(supply,id)
	check(kit.ok,kit.error)
	if not kit.ok: return
	await frames(50)
	var base: InteractableObject = kit.parts[0]
	var machine: Dictionary = facility.machines.describe(base)
	var feet: Array[CollisionShape3D] = []
	for leg in machine.roles[&"leg"]:
		var foot: RigidBody3D = leg.get_meta(&"oem_rig").joints.back()
		for child in foot.get_children():
			if child is CollisionShape3D: feet.append(child)
	machine.batteries[0].charge_wh = 0.
	await frames(120)
	check(not facility.robotics.balancing(machine.cluster),"Motors are off")
	var start := base.global_position
	var height := .620 if id == 10 else (.860 if id == 11 else .009)
	var point := base.to_global(Vector3(.16,height,0))
	var second := base.to_global(Vector3(-.16,height,0))
	await stage_empty_hook((point.lerp(second,.5) if id == 10 else point)+Vector3.UP*.5)
	var issue := crane.attach_load(base,point,base if id == 10 else null,second)
	check(issue.is_empty(),issue)
	check(is_equal_approx(machine.mass_kg,crane.rigging.load_mass_kg),"Complete suspended mass")
	if id == 11:
		legacy_overload(feet[0].get_parent())
	var bar: InteractableObject
	var low := INF
	var high := -INF
	var angle := 0.
	var deepest_mean := 0.
	var samples: Array[float] = []
	var sum := 0.
	var initial := base.global_basis.get_rotation_quaternion()
	var intact := true
	crane.adjust_hook_steps(20,false)
	for i in 660:
		if i == 180 and id == 12:
			bar = add_runner(machine.roles[&"leg"][0])
		if i == 200:
			var all_parts: Dictionary = facility.machines.describe(base)
			check(is_equal_approx(all_parts.mass_kg,crane.rigging.load_mass_kg),"Mass after topology refresh")
			crane.set_controls(-1.,0.,false)
		if i == 270: crane.clear_controls()
		if i == 320: crane.adjust_hook_steps(-24,false)
		if i == 540: check(crane.detach_load().is_empty(),"Still attached at set-down")
		await physics_frame
		var bottom := INF
		for foot in feet:
			var body: RigidBody3D = foot.get_parent()
			intact = intact and not foot.disabled and not body.freeze and (body.collision_mask & 1) != 0
			var size: Vector3 = foot.shape.size
			var box: AABB = foot.global_transform*AABB(-size*.5,size)
			bottom = minf(bottom,box.position.y-hall.global_position.y)
		low = minf(low,bottom)
		high = maxf(high,bottom)
		angle = maxf(angle,initial.angle_to(base.global_basis.get_rotation_quaternion()))
		samples.append(minf(0.,bottom))
		sum += samples.back()
		if samples.size()>30: sum -= samples.pop_front()
		if samples.size()==30: deepest_mean = minf(deepest_mean,sum/30.)
	var shift := (base.global_position-start).slide(Vector3.UP).length()
	print("Kit %d · %.2f kg · minimum %.2f mm · worst 0.5 s mean %.2f mm · clear %.2f m · rotation %.1f° · shift %.2f m" % [id,machine.mass_kg,low*1000,deepest_mean*1000,high,rad_to_deg(angle),shift])
	check(intact and low>-.025 and deepest_mean>-.010,"Continuous floor collision without persistent embedding")
	check(high>1.2 and shift>.45 and angle>.1,"Lift, traverse and rotate freely")
	var result: Dictionary = facility.machines.describe(base)
	check(result.roots.size()==machine.roots.size() and machine.members.all(func(item): return item in result.members),"Assembly retained")
	for leg in result.roles[&"leg"]:
		var parent: Node3D = leg
		for joint in leg.get_meta(&"oem_rig").joints:
			check(joint.hinge.is_valid() and parent.to_global(joint.mount.origin).distance_to(joint.global_position)<.04,"Link remains at bearing")
			parent = joint
	if bar:
		check(bar in result.members and facility.fastening.physics_root(bar).has_meta(&"sole"),"Runner stays on foot")
		bar.queue_free()
	for part in kit.parts: part.queue_free()
	await frames(30)

# Simulate a legacy attachment with a rigid section below the rating
# but an over-capacity articulated load. No giant mass enters a Jolt tick.
func legacy_overload(foot: RigidBody3D) -> void:
	var saved := WorldConnections._capture_crane(crane)
	check(saved.has("strap"),"Capture pre-lift rig")
	if not saved.has("strap"): return
	var notices: Array[String] = []
	crane.rig_disconnected.connect(func(message): notices.append(message),CONNECT_ONE_SHOT)
	crane.detach_load()
	var kg := foot.mass
	foot.mass = BridgeCrane.NOMINAL_CAPACITY_KG
	var issue := WorldConnections._restore_crane(facility,crane,saved)
	check(issue.is_empty() and crane.rigging.is_attached(),"Restore validated endpoints "+issue)
	crane._refresh_rig(1./60.)
	check(not crane.rigging.is_attached() and notices.size()==1 and notices[0].contains("capacity"),"Release legacy overload before take-up with feedback")
	foot.mass = kg
	check(WorldConnections._restore_crane(facility,crane,saved).is_empty(),"Restore legal loading")
