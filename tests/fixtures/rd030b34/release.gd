extends "res://tests/fixtures/rd030a/platform.gd"
## Every trial starts with a fresh powered service biped in the Hall.
## Check both ends of each collision exclusion, including the prior solver.

func run() -> void:
	var world := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	var graph: FasteningSystem = world.fastening
	var plan := OemPlatform.preview(10)
	for recipe in ["veh_cluster","veh_battery_2","oem_stub","oem_arm_2_left","oem_leg_2_left"]:
		await physics_frame
		var kit := OemPlatform.assemble(world.scrap_supply,10)
		check(kit.ok,"Assemble service biped for "+recipe)
		if not kit.ok: break
		var index := plan.find_custom(func(row): return row.entry.recipe == recipe)
		var part: VehicleModule = kit.parts[index]
		var base: InteractableObject = kit.parts[0]
		for i in 60: await physics_frame
		var old := part.global_transform
		var torso := graph.physics_root(base) as RigidBody3D
		check(world.machines.describe(base).oem_powered and graph.physics_root(part)==torso,"Powered compound")
		check(torso.get_collision_exceptions().size()==4,"Only four proximal hinges excluded once after jig rebuilds")
		check(graph.remove(kit.bolts[index-1]),"Remove "+recipe)
		check(graph.physics_root(part)==part and part not in world.machines.members_of(base),"Independent solver")
		check(not part.freeze and part.collision_layer==1 and part.collision_mask==1,"World collision restored")
		var actual: Transform3D = PhysicsServer3D.body_get_state(part.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM)
		check(actual.is_equal_approx(old) and part.global_transform.is_equal_approx(old),"Release pose preserved")
		for body in graph.articulated_members(part):
			check(body not in torso.get_collision_exceptions() and torso not in body.get_collision_exceptions(),
				"Detached "+recipe+" and its links can collide with former torso")
		if part.has_meta(&"oem_rig"):
			var first: RigidBody3D = part.get_meta(&"oem_rig").joints[0]
			check(part.get_collision_exceptions().count(first)==1 and first.get_collision_exceptions().count(part)==1,
				"New cartridge hinge excludes its own neighbor exactly once")
		if recipe in ["veh_cluster","veh_battery_2"]:
			var data: Dictionary = world.machines.describe(base)
			check(not data.controlled and not data.oem_powered,"No residual power or authority")
		part.max_contacts_reported = 16
		var contact := false
		for i in 60:
			await physics_frame
			var state := PhysicsServer3D.body_get_direct_state(part.get_rid())
			for j in state.get_contact_count():
				if state.get_contact_collider(j)==torso.get_rid(): contact = true
		check(contact,"Physical contact with former torso for "+recipe)
		if recipe in ["veh_cluster","oem_stub"]:
			var clearance := PlacementClearance.new()
			check(clearance.configure(part),"Inspect released mounting plate")
			var pose := part.global_transform
			var lift := clearance.withdraw_overlap(pose,pose.basis.y*.025)
			var depth := clearance.overlap_depth(pose)
			print("%s resting depth %.3f mm" % [recipe,1000*depth])
			check(depth<.004 and clearance.release_clear(lift),"Free to withdraw from crown")
		if recipe == "veh_cluster":
			# A settled unpowered stance can remain upright. Tip it physically.
			torso.apply_central_impulse(Vector3.LEFT*torso.mass*1.8)
			for i in 180: await physics_frame
			check(absf(base.global_basis.y.y)<.6,"No powered righting after separation")
			check(base.to_local(part.global_position).distance_to(plan[index].pose.origin-plan[0].pose.origin)>.25,
				"Loose controller separates during fall")
		for item in kit.parts: item.queue_free()
		await process_frame
	await preload("res://tests/fixtures/rd030x/retire.gd").unload(self, world)
	print("RD-030B.3 field removal · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))
