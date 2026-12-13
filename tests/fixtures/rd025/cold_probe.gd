extends SceneTree
## Invoked in two distinct processes so no camera, RID or object caches survive.
const FILE := "user://rd025-probe-restart.json"
var checks := 0
var failures := 0
var facility: Node3D

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(title)

func frames(n: int) -> void:
	for tick in n: await physics_frame

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready: await physics_frame
	await frames(5)
	var ui := facility.get_node("InteractionUI")
	var actor: OtisController = facility.get_node("Otis")
	var supply: ScrapSupply = facility.scrap_supply
	var hall: Node3D = facility.get_node("EngineeringTestHall")
	if "--restore" in OS.get_cmdline_user_args():
		var saved := WorldPersistence.load_candidate(FILE)
		check(saved.ok,"Cold process reads OP/01 checkpoint")
		if saved.ok:
			check(WorldPersistence.restore(facility,saved.data).is_empty(),"Restore all equipment and fixed supports")
			await frames(4)
			var modes := {}
			for probe: ObservationProbe in get_nodes_in_group(&"observation_probes"):
				modes[probe.mode] = probe
				var id := WorldEntities.id_for(probe)
				var row: Dictionary = saved.data.entities.records[id]
				check(is_instance_valid(WorldEntities.resolve(facility,id)), "Stable article identity " + id)
				if probe.mode == "nested":
					check(is_instance_valid(probe.support) and WorldEntities.id_for(probe.support)==row.probe.support,"Nested probe resumes on the saved physical support")
				if probe.mode == "idle":
					check(probe.storage_owner == actor.equipment.container,"Packed probe remains physically in the satchel")
			check(modes.has("flight") and modes.has("nested") and modes.has("idle"),"All three equipment states reconstructed")
			check(not ui.probe_remote.active() and actor.controls_enabled and actor.camera.is_current(),"Continue returns to Otis")
	else:
		var flying := supply.dispense_probe()
		check(flying!=null,"Requisition OP/01 from Hall delivery")
		if flying!=null:
			flying.global_position = hall.to_global(Vector3(0,2.2,12))
			facility.fastening.sync_body_transform(flying)
			check(ui.probe_remote.start(flying), "Start physical inspection session")
			await frames(5)
			var perched := supply.dispense_probe()
			perched.global_position = hall.to_global(Vector3(1,.17,12))
			facility.fastening.sync_body_transform(perched)
			await frames(2)
			check(perched.nest(Vector3.DOWN),"Real slab accepts nearby Nest")
			await frames(100)
			check(perched.mode=="nested","Physical approach settles before save")
			var stored := supply.dispense_probe()
			var result := actor.equipment.store_world(stored)
			check(result.ok,"Third unit stores normally")
			var saved := WorldPersistence.save(facility,FILE)
			check(saved.ok and ui.probe_remote.active(),"Publish all states while piloting")
			ui.probe_remote.finish()
	facility.queue_free()
	await frames(3)
	print("RD-025 cold equipment: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))
