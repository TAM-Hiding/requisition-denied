extends "res://tests/fixtures/rd030a/platform.gd"
## Probe the physical knee motor under successive gear and supply changes.
## A rigid bench holds the flange. Every moving part remains a Jolt body.

func run() -> void:
	var parts := {}
	for entry in OemLimbs.wayfarer_legs():
		parts[entry.recipe] = entry
	for side in ["left","right"]:
		var stock: Dictionary = parts["oem_leg_lw2_"+side]
		var shop: Dictionary = parts["oem_leg_lw3_"+side]
		var sprint: Dictionary = parts["oem_leg_lw2h_"+side]
		check(stock.mass==22. and stock.power_w==360. and shop.mass==32. and shop.power_w==540.,"Preserve original stock and Shop")
		check(stock.bounds==sprint.bounds and stock.sole==sprint.sole and stock.interface==sprint.interface,"Direct mounting compatibility")
		check(sprint.mass==24. and sprint.load_kg==180. and sprint.power_w==3000.,"Sprint mechanical and electrical ratings")
		var leg := VehicleModule.new()
		leg.definition = ObjectDefinition.new()
		leg.definition.object_id = "bench"
		leg.configure(sprint)
		leg.transform = Transform3D(Basis(Vector3.RIGHT,PI),Vector3.UP*3.)
		root.add_child(leg)
		leg.freeze = true
		var rig: Dictionary = leg.get_meta(&"oem_rig")
		OemLimbs.leg_angles(leg,Vector3(8.,10.,-8.))
		var full := await stroke(leg,1.,false)
		var precision := await stroke(leg,1.,true)
		var derated := await stroke(leg,.25,false)
		# The speed limit applies to the command. A 72 degree reversal
		# does not give the unloaded gearbox time to reach no-load speed.
		check(full>2.*precision and full>derated and derated>precision,"Real shaft responds to gear and available power")
		print("Short-stroke fraction ",full/24.," exploratory 35% target met ",full>=24.*.35)

		var knee: RigidBody3D = rig.joints[1]
		var prior := knee.global_position
		for tick in 30:
			OemLimbs.drive(leg,1./60.,0.)
			await physics_frame
		check(knee.global_position.distance_to(prior)<.02 and rig.joints[1].commanded_w==0.,"Finite passive brake")
		leg.queue_free()
		await process_frame
	print("Sprint transmissions · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func stroke(leg: VehicleModule,scale: float,low: bool) -> float:
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	rig.precision_walk = low
	var knee = rig.joints[1]
	var drive := 0.
	var actual := 0.
	var peak_w := 0.
	var torque := 0.
	for angle in [-72.,0.,-32.]:
		rig.targets = [16.,angle,16.]
		for tick in 62:
			OemLimbs.drive(leg,1./60.,scale)
			var w := 0.
			for link in rig.joints: w += link.commanded_w
			peak_w = maxf(peak_w,w)
			drive = maxf(drive,absf(PhysicsServer3D.hinge_joint_get_param(knee.hinge,PhysicsServer3D.HINGE_JOINT_MOTOR_TARGET_VELOCITY)))
			torque = maxf(torque,60.*PhysicsServer3D.hinge_joint_get_param(knee.hinge,PhysicsServer3D.HINGE_JOINT_MOTOR_MAX_IMPULSE))
			await physics_frame
			actual = maxf(actual,(knee.angular_velocity-rig.joints[0].angular_velocity).length())
	var cap := 140.4/52. if low else 24.*scale
	print("KNEE ",leg.handedness," low ",low," scale ",scale," cmd ",drive," actual ",actual," W ",peak_w," Nm ",torque)
	check(absf(drive-cap)<.01,"Knee command reaches the power-limited speed")
	check(peak_w<=(360. if low else 3000.)*scale+.01,"Watt limit at installed supply")
	check(absf(torque-(510. if low else 720.)*scale)<.1,"Torque ceiling at stall")
	return actual
