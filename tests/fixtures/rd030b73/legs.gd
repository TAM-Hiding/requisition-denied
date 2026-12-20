extends "res://tests/fixtures/rd030a/platform.gd"

func run() -> void:
	for entry in OemLimbs.entries()+OemLimbs.wayfarer_legs():
		if entry.kind!="leg": continue
		var leg := VehicleModule.new()
		leg.definition = ObjectDefinition.new()
		leg.definition.object_id = "bench"
		leg.configure(entry)
		leg.transform = Transform3D(Basis(Vector3.UP,.48)*Basis(Vector3.RIGHT,PI),Vector3(1.,3.,2.))
		root.add_child(leg)
		leg.freeze = true
		var rig: Dictionary = leg.get_meta(&"oem_rig")
		var peak_w := 0.
		var settling := 0.
		var peak_rate := 0.
		var hip: RigidBody3D = rig.joints[0]
		var foot: Marker3D = rig.datum
		var lead := leg.to_local(foot.global_position)
		var prior := lead
		for side: float in [-1.,1.]:
			var angles := Vector3(11.,14.,-11.)*side
			OemLimbs.leg_angles(leg,angles)
			var quiet := 0
			for i in 132:
				OemLimbs.drive(leg,1./60.,1.)
				await physics_frame
				var watts := 0.
				for link in rig.joints: watts += link.commanded_w
				peak_w = maxf(peak_w,watts)
				peak_rate = maxf(peak_rate,hip.angular_velocity.length())
				if rig.error_deg<2.: quiet+=1
				else: quiet=0
			settling = maxf(settling,(132-quiet)/60.)
			var tip := leg.to_local(foot.global_position)
			var axis := leg.global_basis.inverse()*foot.global_basis
			print("metric ",entry.recipe," side ",side," tip ",tip," angle ",axis.get_euler(EULER_ORDER_YZX)*180./PI," peak rad/s ",peak_rate," peak W ",peak_w," settling s ",settling," max error ",rig.error_deg)
			check(rig.error_deg<2.,"Bearing tracking "+entry.recipe)
			check(absf(tip.x-prior.x)>.03,"Lateral sole shift")
			check(absf(axis.y.y-1.)<.008,"Level sole after roll")
			prior = tip
		check(peak_w<=entry.power_w+.01 and peak_w>0.,"Bounded drive power")
		var before := foot.global_position
		OemLimbs.leg_angles(leg,Vector3.ZERO)
		for i in 30:
			OemLimbs.drive(leg,1./60.,0.)
			await physics_frame
		check(before.distance_to(foot.global_position)<.02,"Brake does not pursue new target")
		var stops := OemLimbs.leg_stops(rig.family)
		OemLimbs.leg_angles(leg,Vector3(80.,80.,80.))
		check(rig.leg_angles==stops,"Bound bearing commands")
		# Sweep the useful lateral stop with the sole counter-rolled.
		# A fixed flange in the fixture gives the same datum for each model.
		var edges := PackedFloat32Array()
		for side: float in [-1.,1.]:
			OemLimbs.leg_angles(leg,Vector3(stops.x,0.,-stops.x)*side)
			for tick in (360 if entry.stage==1 else 145):
				OemLimbs.drive(leg,1./60.,1.)
				await physics_frame
			var lateral := leg.to_local(foot.global_position).x
			edges.append(lateral)
			check(rig.error_deg<2. and rig.contacts==0,"Reach lateral stop with clear links")
		print("Full sweep ",entry.recipe," mm ",(edges[0]-edges[1])*1000.)
		var kg := leg.mass
		for link in rig.joints: kg += link.mass
		check(absf(kg-entry.mass)<.001,"Mass conserved")
		check(leg.rated_capacity_kg==entry.load_kg,"Load rating")
		leg.queue_free()
		await process_frame
	print("Leg bench · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))
