extends "res://tests/validate_industrial_lifts.gd"
## Run with --fixed-fps 60. Use the production cart, eye selection, and OC-01
## rig. Horizontal controls excite the hanging compound after vertical pickup.

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 22
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	check(Engine.physics_ticks_per_second == 60, "Expected 60 Hz physics")
	hall = facility.get_node("EngineeringTestHall")
	crane = facility.overhead_crane
	var cart := VehicleReference.build(facility.scrap_supply)
	if not cart.ok:
		push_error(str(cart))
		quit(1)
		return
	await frames(90)
	var left: VehicleModule = cart.eyes[0]
	var right: VehicleModule = cart.eyes[1]
	var body := left.assembly_root() as RigidBody3D
	var center := BridgeCrane.eye_marker(left).global_position.lerp(BridgeCrane.eye_marker(right).global_position, 0.5)
	await stage_empty_hook(center)
	var issue := crane.attach_load(left, left.global_position, right, right.global_position)
	if not issue.is_empty():
		push_error(issue)
		quit(1)
		return
	var rest := left.global_transform.affine_inverse() * right.global_transform
	var start := body.global_position
	var count: int = facility.fastening.installed_count()
	crane.adjust_hook_steps(15, false)
	await frames(265)
	var rise := body.global_position.y - start.y
	check(rise > 0.9, "Both legs raised cart")
	var loaded := body.global_position
	var outlet := crane.outlet_position()
	var peak_tension := 0.0
	var peak_swing := 0.0
	var peak_drift := 0.0
	var peak_speed := 0.0
	var peak_rotation := 0.0
	var sum_square := 0.0
	var trail := []
	for tick in 240:
		if tick < 60:
			crane.set_controls(0.5, 0.5, false)
		else:
			crane.set_controls(0.0, 0.0, false)
		await physics_frame
		if not crane.rigging.is_attached() or not body.global_transform.is_finite():
			push_error("Lost rig or non-finite cart at tick %d" % tick)
			quit(1)
			return
		var tension := maxf(crane.rigging.first_tension_n, crane.rigging.second_tension_n)
		var relative := left.global_transform.affine_inverse() * right.global_transform
		var swing := rad_to_deg(crane.swing_angle())
		var speed := body.linear_velocity.slide(Vector3.UP).length()
		peak_speed = maxf(peak_speed, speed)
		peak_tension = maxf(peak_tension, tension)
		peak_swing = maxf(peak_swing, swing)
		peak_drift = maxf(peak_drift, rest.origin.distance_to(relative.origin))
		for axis in 3:
			peak_rotation = maxf(peak_rotation, rest.basis[axis].angle_to(relative.basis[axis]))
		sum_square += swing * swing
		if tick % 60 == 59:
			var delta := body.global_position - loaded
			trail.append([tick + 1, delta.x, delta.y, delta.z, speed, swing, tension])
	var travel := crane.outlet_position() - outlet
	check(facility.fastening.installed_count() == count, "No bolts lost in transit")
	check(travel.x != 0 and travel.z != 0, "Both crane axes moved")
	print("RD027C ", JSON.stringify({"engine": Engine.get_version_info().string,
		"physics": ProjectSettings.get_setting("physics/3d/physics_engine"),
		"kg": body.mass, "bolts": count, "rise_m": rise, "outlet_xz_m": [travel.x, travel.z],
		"peak_leg_n": peak_tension, "peak_swing_deg": peak_swing,
		"rms_swing_deg": sqrt(sum_square / 240.0), "peak_planar_mps": peak_speed,
		"max_eye_drift_mm": peak_drift * 1000.0, "max_eye_rotation_deg": rad_to_deg(peak_rotation),
		"tick_dx_dy_dz_speed_swing_leg": trail, "failures": failures}))
	facility.queue_free()
	await frames(3)
	quit(int(failures > 0))
