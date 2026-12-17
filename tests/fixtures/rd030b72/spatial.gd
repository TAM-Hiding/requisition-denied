extends "res://tests/fixtures/rd030a/platform.gd"

func run() -> void:
	for entry in OemLimbs.entries():
		if entry.kind != "arm": continue
		var arm := VehicleModule.new()
		arm.definition = ObjectDefinition.new()
		arm.definition.object_id = "bench"
		arm.configure(entry)
		arm.transform = Transform3D(Basis.from_euler(Vector3(.3,1.,.6 if arm.stage==2 else 2.8)),Vector3(1.,3.,2.))
		root.add_child(arm)
		arm.freeze = true
		var rig: Dictionary = arm.get_meta(&"oem_rig")
		var mount := arm.global_transform*OemLimbs.anchor(arm.stage,true,0)
		var palm: Marker3D = rig.datum
		var high := Transform3D.IDENTITY
		var low := Transform3D.IDENTITY
		for pose in [Vector3(.33,-.22,0),Vector3(-.33,.22,0),Vector3(-.33,.22,1.)]:
			var upper := mount.basis*Basis(Vector3.FORWARD,-.25*rig.hand)*Basis(Vector3.RIGHT,pose.x)
			var lower := upper*Basis(Vector3.FORWARD,.81*rig.hand)
			var wrist := lower*Basis(Vector3.FORWARD,-.3*rig.hand)*Basis(Vector3.RIGHT,pose.y)*Basis(Vector3.UP,pose.z)
			var goal := Transform3D(wrist,mount.origin+upper.y*rig.chain.lengths[0]+lower.y*rig.chain.lengths[1]+wrist.y*rig.datum.position.y)
			if pose.x>0.: high = goal
			else: low = goal
			var trace := []
			var drift := 0.
			for i in 100:
				OemLimbs.direct(arm,goal)
				OemLimbs.drive(arm,1./60.,1.)
				await physics_frame
				if pose.z>0.: drift = maxf(drift,palm.global_position.distance_to(goal.origin))
				if i%20==0: trace.append(mount.affine_inverse()*palm.global_position)
			var error := palm.global_position.distance_to(goal.origin)
			var rotation := palm.global_basis.get_rotation_quaternion().angle_to(wrist.get_rotation_quaternion())
			print(entry.recipe," ",pose," m ",error," rad ",rotation," ",trace," ",rig.angles,rig.actual_swing)
			if pose.z>0.: check(drift<.005,"Independent roll with steady tip · %.5f m"%drift)
			check(error<.01 and rotation<.03,"Physical jaw reached pose")
		check((mount.affine_inverse()*palm.global_position).z<-.15,"Crosses original plane")
		await stall(arm,mount,high,low)
		arm.queue_free()
		await process_frame
	print("Spatial · %d checks %d failures"%[checks,failures])
	quit(int(failures>0))

func stall(arm: VehicleModule,mount: Transform3D,high: Transform3D,low: Transform3D) -> void:
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	var palm: Marker3D = rig.datum
	var obstacle := StaticBody3D.new()
	var slab := BoxShape3D.new()
	var shape := CollisionShape3D.new()
	slab.size = Vector3(2,1.,.05)
	shape.shape = slab
	obstacle.add_child(shape)
	obstacle.transform = mount.translated_local(Vector3(0,.9,.025))
	root.add_child(obstacle)
	var peak := 0.
	var touching := false
	for i in 75:
		OemLimbs.direct(arm,high)
		OemLimbs.drive(arm,1./60.,.65)
		var watts := 0.
		for link in rig.joints: watts += link.commanded_w
		peak = maxf(peak,watts)
		touching = touching or rig.contacts>0
		await physics_frame
	print("Stall · ",arm.stage," peak command ",peak," W / ",arm.power_w*.65," W"," miss ",high.origin.distance_to(palm.global_position))
	check(peak>0 and peak<=arm.power_w*.65+.001,"Motor command within allocation")
	check(touching and (mount.affine_inverse()*palm.global_position).z<0.,"Static panel blocks sweep")
	obstacle.queue_free()
	var position := palm.global_position
	for i in 18:
		OemLimbs.drive(arm,1./60.,0.)
		await physics_frame
	check(palm.global_position.distance_to(position)<.04,"Unpowered bearings do not pursue blocked command")
	for i in 90:
		OemLimbs.direct(arm,low)
		OemLimbs.drive(arm,1./60.,1.)
		await physics_frame
	check(palm.global_position.distance_to(low.origin)<.01,"Recovery after obstruction")
	OemLimbs.extra(arm,Vector3.ONE,10.)
	check(rig.swing.is_equal_approx(OemLimbs.EXTRA_STOPS),"Manual trunnion and wrist limits")
