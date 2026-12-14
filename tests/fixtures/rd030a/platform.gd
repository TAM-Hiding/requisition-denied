extends SceneTree
## Require the actual supply, bolt ray, contact geometry and machine graph.
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var world := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready:
		await physics_frame
	for id: int in [1,4,0,2,6,8]:
		await physics_frame
		var result := OemPlatform.assemble(world.scrap_supply,id)
		check(result.ok, "Kit %d: %s" % [id,result.error])
		if not result.ok: continue
		var base: InteractableObject = result.parts[0]
		var start := base.global_position
		for tick in 60:
			await physics_frame
		var data: Dictionary = world.machines.describe(base)
		print("Kit %d: %s · %d parts · %d bolts · shift %.4f m" % [id,data.status,data.members.size(),result.bolts.size(),base.global_position.distance_to(start)])
		var expected: Array = result.parts.duplicate()
		for part in result.parts:
			if part.has_meta(&"oem_rig"):
				expected.append_array(part.get_meta(&"oem_rig").joints)
		check(data.members.size() == expected.size() and expected.all(func(part): return part in data.members),
			"All delivered articles and physical links retained")
		check(base.global_position.distance_to(start) < .05,"Freestanding support")
		check(data.controlled == (id != 2),"Physical supply and authority")
		check(data.oem_powered == (id != 2),"Available OEM power")
		if id == 1:
			check("Ground locomotion" in data.capabilities,"Real Mecanum capability")
			check(data.wheels.size() == 4 and data.roles[&"camera"].size() == 2,"Four-wheel two-camera scout")
			check(data.roles[&"camera"][0].global_basis.z.dot(data.roles[&"camera"][1].global_basis.z)<-.99,"Opposing views")
		elif id == 0:
			check(data.roles[&"arm"].size() == 3 and not base is MachineComponent,"Unslotted scrap chassis")
			var arms: Array = data.roles[&"arm"]
			for i in 3:
				check(world.robotics.request_pose(arms[i],1.0).is_empty() == (i<2),"400 W simultaneous motion limit")
			for tick in 12:
				await physics_frame
			check(arms[0].oem_pose > 0 and arms[1].oem_pose > 0 and arms[2].oem_pose == 0,"Powered pose and overload refusal")
		else:
			check(data.roles[&"leg"].size() == id,"Distinct supports")
		if id >= 4:
			check(data.roles[&"camera"].size() == 1,"Mounted optics")
			var study := OemPlatform.pad_study(data)
			print("Pad study ",study)
			check(study.pads == id and study.adequate,"Full contact and holding reserve")
			var leg: VehicleModule = data.roles[&"leg"][0]
			var state := leg.definition.condition
			leg.definition.condition = "broken"
			check(OemPlatform.pad_study(data).pads == id-1,"Failed pad excluded")
			leg.definition.condition = state
			check(world.robotics.withdraw(data.batteries[0]).is_empty(),"Detach pack from live socket")
			check(OemPlatform.pad_study(world.machines.describe(base)).pads == 0,"No credit without power")
			check(not world.machines.describe(base).controlled,"Loss of power on release")
		check(world.fastening.remove(result.bolts[0]),"Release real fastener")
		check(result.parts[1] not in world.machines.members_of(base),"Detached limb leaves graph")
		for body in result.parts:
			body.queue_free()
		await process_frame
	print("RD-030A platforms: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
