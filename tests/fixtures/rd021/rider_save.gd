extends "res://tests/validate_occupied_hoist.gd"
## The historical assembly hangs vertically. Use the existing walkable W12
## fixture to prove ownership and suspension survive a save with feet on deck.
func ride() -> void:
	stand_over(part.to_global(Vector3.UP * section_height))
	await frames(80)
	check(on_load(),"Physically standing on suspended " + fixture)
	crane.adjust_hook_steps(0.5/crane.hoist_step,false)
	await frames(25)
	check(on_load(),"Rider carried during live hoist movement")
	var path := "user://rider-check-" + fixture + "-" + str(OS.get_process_id()) + ".json"
	var save := WorldPersistence.save(facility,path)
	check(save.ok,"Save during live occupied hoist: "+String(save.get("error","")))
	if save.ok:
		var candidate := WorldPersistence.load_candidate(path)
		check(candidate.ok and not candidate.data.connections.crane.strap.is_empty(),"Occupied hoist save reopens")
		var fresh := preload("res://scenes/facility.tscn").instantiate()
		fresh.pending_world = candidate.data
		var isolated := SubViewport.new()
		isolated.own_world_3d = true
		root.add_child(isolated)
		fresh.load_approved_layout = candidate.data.entities.authored.has("RD017-TOOLS")
		isolated.add_child(fresh)
		var issue: String = await fresh.world_restored
		var rig: BridgeCrane = fresh.overhead_crane
		check(fresh.world_ready and rig.rigged_body()!=null,"New scene restores occupied hoist: " + issue)
		isolated.queue_free()
		await frames(2)
	for suffix in ["",".lock",".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
