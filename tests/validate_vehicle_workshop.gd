extends "res://tests/validate_moving_platforms.gd"

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 42
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	actor = facility.get_node("Otis")
	hall = facility.get_node("EngineeringTestHall")
	crane = facility.overhead_crane
	var cabinet = facility.get_node("InteractionUI").layout_editor.workspace.items["38f33e02505932a9643f49bc0aebf5ff"]
	for door in cabinet.doors:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = door.slab.shape
		query.exclude = [door.get_rid()]
		query.collision_mask = 19
		query.margin = 0.001
		var clear := true
		for angle in 116:
			query.transform = door.global_transform.rotated_local(Vector3.UP, deg_to_rad(angle) * door.handedness) * door.slab.transform
			if not door.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				clear = false
				break
		check(clear, "Cabinet leaf clears its full 115 degree sweep")
	for door in cabinet.doors:
		door.rotation.y = deg_to_rad(115) * door.handedness
	await frames(2)
	var clearance := PhysicsShapeQueryParameters3D.new()
	var standing := CapsuleShape3D.new()
	standing.radius = actor.locomotion.tuning.upright_radius
	standing.height = actor.locomotion.tuning.standing_height
	clearance.shape = standing
	clearance.collision_mask = actor.collision_mask
	clearance.exclude = [actor.get_rid()]
	for approach in [Vector3(-8.05,0,13.25), Vector3(-6.35,0,14.4), Vector3(-7.07,0,15.25)]:
		clearance.transform.origin = hall.to_global(approach + Vector3.UP * (standing.height * 0.5 + 0.03))
		check(hall.get_world_3d().direct_space_state.intersect_shape(clearance,1).is_empty(), "Standing approach to cabinet, bench and mill at %s" % approach)
	for door in cabinet.doors:
		door.rotation.y = 0.0
	await frames(2)
	check(is_equal_approx(facility.equipment_bench.position.x, -6.35), "New workshop bench clears mill cabinet")
	var env := WorldEnvironmentState.capture(facility)
	check(env.get("cleared_bench", false), "New workshop retains its spacing")
	env.erase("cleared_bench")
	check(WorldEnvironmentState.restore_layout(facility, env).is_empty(), "Old approved layout restores")
	check(is_equal_approx(facility.equipment_bench.position.x, -6.85), "Existing equipment anchors keep their historical datum")
	for device: PlantSwitch in facility.plant.values():
		var handle := device.lever.get_node("Handle") as MeshInstance3D
		var grip_mount := handle.transform
		var old := device.commanded
		var old_disabled := device.assembly.disabled if device.assembly else false
		for disabled in [false, true]:
			device.commanded = not disabled
			if device.assembly:
				device.assembly.disabled = disabled
			device.show_command()
			check(device.lever.get_child_count() == 1 and handle.transform == grip_mount, "The T bar and stem are one rigid mesh around a single pivot")
			var bar := device.to_local(handle.to_global(PlantSwitch.GRIP_CENTER))
			check(bar.z > 0.080 and ((bar.y < 0) == disabled), "T grip projects toward operator at both detents")
		device.commanded = old
		if device.assembly:
			device.assembly.disabled = old_disabled
		device.show_command()
	await measure_swing()
	facility.queue_free()
	await frames(3)
	print("RD-022 workshop and suspended contact: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func measure_swing() -> void:
	var deck := new_stock("Rider test deck", PLATFORM_SIZE, 360.0, PAD + Vector3.UP * 0.09)
	add_suspension_mast(deck)
	await frames(48)
	if not await mount_hook(deck, MAST_EYE):
		return
	stand_over(deck.to_global(Vector3(0.55, 0.06, 0.1)))
	await frames(45)
	crane.adjust_hook_steps(RISE / crane.hoist_step, false)
	await frames(310)
	var foot := deck.to_local(actor.global_position)
	var start := deck.global_position
	var grounded := 0
	var square_slip := 0.0
	var max_slip := 0.0
	var max_angular_contribution := 0.0
	for tick in 180:
		if tick in [0, 60, 120]:
			crane.set_controls(1.0 if tick == 0 else (-1.0 if tick == 60 else 0.0), 0, false)
		var before := deck.to_local(actor.global_position)
		await physics_frame
		if actor.is_on_floor():
			grounded += 1
			var relative := deck.to_global(before) - actor.global_position
			var slip := Vector2(relative.x, relative.z).length()
			square_slip += slip * slip
			max_slip = maxf(max_slip, slip)
			max_angular_contribution = maxf(max_angular_contribution, deck.angular_velocity.cross(actor.global_position - deck.global_position).length())
	crane.clear_controls()
	var displacement := deck.to_local(actor.global_position).distance_to(foot)
	print("RD022 SWING grounded=%d/180 foot_drift_m=%.4f rms_slip_mm_tick=%.3f max_slip_mm_tick=%.3f angular_component_m_s=%.3f final_deck_offset_m=%.3f" % [grounded, displacement, 1000 * sqrt(square_slip / maxi(1, grounded)), 1000 * max_slip, max_angular_contribution, start.distance_to(deck.global_position)])
	check(grounded > 135 and max_angular_contribution > 0.005, "Rider experiences physical swinging contact")
	check(displacement < 0.5, "Moderate suspended trolley travel keeps standing rider on the deck")
