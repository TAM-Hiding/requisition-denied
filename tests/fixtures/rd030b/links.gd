extends "res://tests/fixtures/rd029/seam.gd"
## Mount each production cartridge to a fixed test stand in free air.
## Only the stand is fixed. Links are the same bodies used on live machines.
var parts: Array[VehicleModule] = []

func spin(ticks: int,scale: float) -> void:
	for tick in ticks:
		for part in parts:
			OemLimbs.drive(part,1.0/Engine.physics_ticks_per_second,scale)
		await physics_frame

func run() -> void:
	for row in OemLimbs.entries():
		var part := VehicleModule.new()
		part.definition = ObjectDefinition.new()
		part.definition.object_id = row.recipe
		part.definition.mobility = ObjectDefinition.Mobility.MOVABLE
		part.configure(row)
		part.position = Vector3(parts.size()*3,2,0)
		part.rotation.x = PI
		root.add_child(part)
		part.freeze = true
		part.oem_pose = .85
		parts.append(part)
		var rig: Dictionary = part.get_meta(&"oem_rig")
		var weight := part.mass
		for i in rig.joints.size():
			var link: RigidBody3D = rig.joints[i]
			weight += link.mass
			if i < rig.chain.lengths.size():
				var shapes := link.find_children("*","CollisionShape3D",false,false)
				check(shapes.size() == 3 and shapes[0].has_meta(&"oem_pad") and not shapes[1].has_meta(&"oem_pad") and not shapes[2].has_meta(&"oem_pad"),row.recipe+" exposed yoke, protected bearing caps")
			check(link.top_level and not link.freeze and not link.lock_rotation and link.definition.object_id == "%s-L%d" % [row.recipe,i],row.recipe+" independent link")
		check(absf(weight-row.mass)<.001,row.recipe+" conserved mass")
	await spin(180,1.0)
	var ends: Array[Vector3] = []
	var error := 0.
	for part in parts:
		var rig: Dictionary = part.get_meta(&"oem_rig")
		error = maxf(error,rig.error_deg)
		check(rig.error_deg < .5,String(part.definition.object_id)+" loaded hinge tracking")
		ends.append(rig.datum.global_position)
		part.oem_pose = -.85
	await spin(60,0.)
	for i in parts.size():
		var rig: Dictionary = parts[i].get_meta(&"oem_rig")
		check(ends[i].distance_to(rig.datum.global_position)<.01,String(parts[i].definition.object_id)+" brake holds against gravity")
	# Block the LS-2 sole halfway to its commanded extension.
	var stand := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(.5,.1,.8)
	shape.shape = slab
	stand.add_child(shape)
	stand.position = parts[4].position + Vector3.DOWN
	root.add_child(stand)
	var leg: Dictionary = parts[4].get_meta(&"oem_rig")
	leg.targets = [3.,-6.,3.]
	await spin(120,.15)
	print("Worst settled error %.4f degrees, blocked sole y %.4f m, residual %.2f degrees, contacts %d" % [error,leg.datum.global_position.y,leg.error_deg,leg.contacts])
	check(leg.contacts>0 and leg.error_deg > 5 and leg.datum.global_position.y > 1.035,"Obstruction physically blocks sole")
	stand.queue_free()
	await spin(180,1.)
	check(leg.error_deg < .5 and leg.datum.global_position.y < 1.0,"Sole extends after obstruction clears")
	for part in parts: part.queue_free()
	await physics_frame
	await weld_moving_sole()
	print("RD-030B links: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func weld_moving_sole() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	var supply: ScrapSupply = world.scrap_supply
	var graph: FasteningSystem = world.fastening
	var leg: VehicleModule
	for row in supply.oem_catalog:
		if row.recipe == "oem_leg_2_right":
			leg = supply.create_article(row,supply.next_id,Transform3D(Basis.IDENTITY,center))
			break
	leg.freeze = true
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	var sole: InteractableObject = rig.joints.back()
	var spar: InteractableObject = rig.joints[0]
	for station in [.205,.02,.39]:
		var axis: Vector3 = spar.to_global(Vector3.UP*station)
		var hit_spar := graph.cast(axis+spar.global_basis.x*.20,axis)
		check(hit_spar.get("collider") == spar and graph.mounting_hit(spar,hit_spar) == (station == .205),"Bore permitted only on yoke at %.3f" % station)
	check(graph.joint_conflict(leg,sole),"No rigid bridge around pivots")
	var start: Vector3 = rig.datum.global_position
	var bar := article("flat_bar_320mm",start-center+Vector3.UP*.009,Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP))
	bar.freeze = false
	var bare := sole.inertia
	var edge := start+Vector3.RIGHT*.0375
	var hit := Seam.find(world,edge+Vector3(.15,.08,0),edge)
	check(hit.ok and hit.a == bar and hit.b == sole,"Locate the moving link "+hit.get("error",""))
	if hit.ok:
		var half: Vector3 = hit.tangent*.004
		var issue := graph.weld(hit.a,hit.b,hit.point-half,hit.point+half,hit.normal)
		check(issue.is_empty() and graph.physics_root(bar) == sole,"Weld attaches to the foot "+issue)
		check(sole.inertia.x > bare.x and sole.inertia.x > sole.inertia.z,"Longitudinal stock increases lateral-axis inertia")
		var initial := bar.global_position
		var pose := sole.global_transform.affine_inverse()*bar.global_transform
		# Run an isolated bench supply on this otherwise unpowered cartridge.
		world.robotics.set_physics_process(false)
		leg.oem_pose = .95
		for i in 120:
			OemLimbs.drive(leg,1.0/Engine.physics_ticks_per_second,1.)
			await physics_frame
		var offset := sole.global_transform.affine_inverse()*bar.global_transform
		check(offset.origin.distance_to(pose.origin)<.0001 and offset.basis.is_equal_approx(pose.basis) and bar.global_position.distance_to(initial)>.06 and graph.between(sole,bar)!=null,"Fused stock follows the moving sole")
	world.queue_free()
	for frame in 4: await physics_frame
