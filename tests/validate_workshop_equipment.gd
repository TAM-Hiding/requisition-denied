extends SceneTree

const FACILITY := preload("res://scenes/facility.tscn")
const CHECKPOINT := "user://rd016-regression-checkpoint.json"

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
	var facility := FACILITY.instantiate()
	facility.enter_at_hall = true
	root.add_child(facility)
	current_scene = facility
	await physics_frame
	await physics_frame
	var otis := facility.get_node("Otis") as OtisController
	var ui := facility.get_node("InteractionUI")
	var bench: WorkshopEquipmentBench = facility.equipment_bench
	var equipment := otis.equipment
	var workshop := equipment.workshop
	var belt := bench.packed_belt
	var wrench := bench.registry[WorkshopEquipmentBench.WRENCH]
	var uni := bench.registry[WorkshopEquipmentBench.UNI] as FasteningTool
	var hammer := bench.registry[WorkshopEquipmentBench.HAMMER]
	var small := bench.registry[WorkshopEquipmentBench.SMALL] as WorkshopWearable
	var wrench_holster := bench.registry[WorkshopEquipmentBench.WRENCH_HOLSTER] as WorkshopWearable
	var uni_holster := bench.registry[WorkshopEquipmentBench.UNI_HOLSTER] as WorkshopWearable
	var long_pouch := bench.registry[WorkshopEquipmentBench.LARGE] as WorkshopWearable
	var plug := bench.registry[&"RD016-PLUG"]
	check(otis.position.z > 12.0 and belt.mounts.size() == 4 and belt.is_visible_in_tree(), "Direct Hall start and populated physical station")
	check(not workshop.choose(2).is_empty() and equipment.held_item() == null, "Number key cannot access a belt on the bench")
	check(equipment.pick_up(belt).ok and workshop.wear(belt).is_empty() and workshop.belt == belt, "Pick up and wear the same belt body")
	check(equipment.held_item() == null and is_equal_approx(otis.carrying_loads().equipped, belt.mass), "Worn belt contributes to carried mass without occupying hands")
	check(workshop.choose(2).is_empty() and equipment.held_item() == uni and uni.storage_owner == null, "Default Uni-Bolt hotkey retrieves from installed holster")
	check(workshop.choose(2).is_empty() and equipment.held_item() == null and uni_holster.storage.contains(uni),
		"Pressing the empty return binding deliberately holsters the same physical tool")
	check(workshop.choose(2).is_empty() and equipment.held_item() == uni, "Second press draws the tool again")
	check(workshop.choose(3).is_empty() and uni_holster.storage.contains(uni) and equipment.held_item() == wrench, "Switch returns active item before retrieving the next")
	check(workshop.choose(4).is_empty() and wrench_holster.storage.contains(wrench) and equipment.held_item() == hammer, "Default hammer binding retrieves from long pouch")
	check(workshop.choose(1).is_empty() and equipment.held_item() == null and long_pouch.storage.contains(hammer), "Bare hands returns hammer to prior storage")
	check(workshop.choose(1).is_empty() and equipment.held_item() == null, "Bare hands is idempotent")
	check(workshop.assign(9, small).is_empty() and not workshop.choose(9).is_empty(), "Empty attachment produces feedback")
	check(workshop.assign(9, null).is_empty() and not workshop.bindings.has(9), "Clear hotkey")
	check(not workshop.install(long_pouch, 0, 0).is_empty() and belt.mounts[long_pouch].x == 4,
		"Direct rearrangement cannot overlap another module")
	check(workshop.detach(wrench_holster, false).is_empty() and equipment.container.contains(wrench_holster), "Loaded holster moves through the satchel")
	check(wrench.storage_owner == wrench_holster.storage and is_equal_approx(wrench_holster.mass, wrench_holster.definition.mass_kg + wrench.mass),
		"Detached holster preserves physical contents and loaded mass")
	check(not workshop.choose(3).is_empty() and equipment.held_item() == null, "Detached binding is unavailable")
	check(not workshop.install(wrench_holster, 0, 0).is_empty() and equipment.container.contains(wrench_holster), "Occupied cells reject without ownership change")
	check(not workshop.install(wrench_holster, 2, 180).is_empty() and equipment.container.contains(wrench_holster), "Keyed orientation rejects")
	check(workshop.detach(small, false).is_empty(), "Detach empty utility pouch")
	check(workshop.install(wrench_holster, 3, 0).is_empty() and workshop.choose(3).is_empty() and equipment.held_item() == wrench,
		"Binding survives relocation of the same holster")
	check(workshop.choose(1).is_empty() and workshop.install(small, 2, 180).is_empty() and belt.mounts[small] == Vector2i(2, 180), "Valid reversed orientation")
	check(workshop.assign(7, uni_holster).is_empty() and workshop.assign(2, null).is_empty(), "Reassign default hotkey")
	for cycle in 8:
		check(workshop.choose(7).is_empty() and workshop.choose(3).is_empty() and workshop.choose(1).is_empty()
			and uni_holster.storage.items() == [uni] and wrench_holster.storage.items() == [wrench], "Rapid switching cycle %d preserves exact identities" % cycle)
	check(equipment.store_world(plug).ok, "Store dense test block in the existing satchel")
	check(not workshop.detach(long_pouch, false).is_empty() and belt.mounts.has(long_pouch) and long_pouch.storage.contains(hammer),
		"Insufficient satchel mass rejects loaded pouch without detaching it")
	check(workshop.choose(3).is_empty() and workshop.detach(wrench_holster, false).is_empty(),
		"Detach empty return holster while wrench is active")
	check(not workshop.choose(7).is_empty() and equipment.held_item() == wrench and uni_holster.storage.contains(uni),
		"Failed switch cannot displace current tool into a full satchel or take the target")
	check(workshop.install(wrench_holster, 3, 0).is_empty() and workshop.choose(1).is_empty(),
		"Reinstalling the return holster restores accessibility")
	check(workshop.detach(small, false).is_empty() and not workshop.store_in(small, long_pouch).is_empty()
		and small.storage_owner == equipment.container, "Pouches cannot contain other pouches")
	check(workshop.install(small, 2, 180).is_empty(), "Reinstall reversed pouch for checkpoint")
	check(not workshop.store_in(plug, small).is_empty() and plug.storage_owner == equipment.container, "Oversize or overweight storage rejected")
	var key_event := InputEventKey.new()
	key_event.physical_keycode = KEY_7
	key_event.pressed = true
	key_event.ctrl_pressed = true
	check(ui.equipment_digit(key_event) == 0, "Modified number does not switch equipment")
	key_event.ctrl_pressed = false
	check(ui.equipment_digit(key_event) == 7, "Physical number keys route to bindings")
	check(workshop.choose(7).is_empty(), "Pick up Uni-Bolt for active-tool persistence")
	uni.load_grade(1)
	uni.rounds.pop_back()
	var saved_ammo := uni.rounds.size()
	var gauge := bench.registry[&"RD016-GAUGE"]
	gauge.global_position = Vector3(0, 0.10, 29.7)
	check(EquipmentCheckpoint.save(bench, CHECKPOINT).is_empty(), "Save complete equipment checkpoint")

	facility.queue_free()
	await process_frame
	facility = FACILITY.instantiate()
	facility.resume_equipment_checkpoint = true
	facility.equipment_checkpoint_path = CHECKPOINT
	root.add_child(facility)
	current_scene = facility
	bench = facility.equipment_bench
	# Exercise the normal validator on malformed input before applying the checkpoint.
	var file := FileAccess.open(CHECKPOINT, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(file.get_as_text())
	file.close()
	var legacy := data.duplicate(true)
	legacy.version = 1
	legacy.equipment.erase(String(WorkshopEquipmentBench.DEEP))
	var legacy_plan := EquipmentCheckpoint.validate(bench, legacy)
	check(not legacy_plan.has("issue") and not legacy_plan.world.has(bench.registry[WorkshopEquipmentBench.DEEP]),
		"RD-016 checkpoint keeps existing item placements and leaves the new deep pouch at its authored location")
	var invalid := data.duplicate(true)
	invalid.equipment[String(WorkshopEquipmentBench.SMALL)].cell = 0
	check(EquipmentCheckpoint.validate(bench, invalid).has("issue") and bench.packed_belt.mounts.is_empty(),
		"Invalid checkpoint is rejected before ownership changes")
	await physics_frame
	await physics_frame
	await process_frame
	check(bench.equipment.workshop.available(), "Restore through the Facility Continue flow")
	check(facility.get_node("InteractionUI").layout_editor.workspace.records().size() == 28
		and bench.registry[&"RD016-GAUGE"].global_position.distance_to(Vector3(0, 0.10, 29.7)) < 0.10,
		"Restore equipment below the table after installing the complete approved layout")
	equipment = bench.equipment
	workshop = equipment.workshop
	uni = bench.registry[WorkshopEquipmentBench.UNI] as FasteningTool
	small = bench.registry[WorkshopEquipmentBench.SMALL] as WorkshopWearable
	check(workshop.belt == bench.packed_belt and workshop.belt.mounts[small] == Vector2i(2, 180), "Round trip preserves worn belt, mount position and orientation")
	check(equipment.held_item() == uni and uni.grade_index == 1 and uni.rounds.size() == saved_ammo
		and workshop.hand_origin == (bench.registry[WorkshopEquipmentBench.UNI_HOLSTER] as WorkshopWearable).storage, "Round trip restores active tool, magazine and return location")
	check(workshop.bindings.get(7) == WorkshopEquipmentBench.UNI_HOLSTER and not workshop.bindings.has(2)
		and equipment.container.contains(bench.registry[&"RD016-PLUG"]), "Round trip restores hotkeys and carried contents")
	check(workshop.choose(1).is_empty(), "Restored tool returns to its physical holster")
	check(not workshop.take_off(false).is_empty() and workshop.belt == bench.packed_belt, "Full satchel rejects removing the belt")
	var bag := equipment.container
	var ballast := bench.registry[&"RD016-PLUG"]
	bag.commit_remove(ballast)
	equipment.restore_world(ballast, Transform3D(Basis.IDENTITY, Vector3(-6.8, 1.1, 16.6)), true)
	check(not workshop.take_off(false).is_empty() and workshop.available(), "Fully loaded belt physically exceeds satchel volume")
	uni_holster = bench.registry[WorkshopEquipmentBench.UNI_HOLSTER] as WorkshopWearable
	check(workshop.detach(uni_holster, false).is_empty() and bag.contains(uni_holster), "Loaded holster fits the available satchel")
	bag.commit_remove(uni_holster)
	equipment.restore_world(uni_holster, Transform3D(Basis.IDENTITY, Vector3(-5.8, 1.1, 16.6)), true)
	check(workshop.take_off(false).is_empty() and bag.contains(bench.packed_belt), "Reduced belt fits the satchel with remaining attachments")
	check(workshop.wear(bench.packed_belt).is_empty() and workshop.choose(3).is_empty(), "Re-equip stored belt with the same loaded attachment and binding")
	facility.queue_free()
	await process_frame
	await legacy_tight_pack(data)
	DirAccess.remove_absolute(CHECKPOINT)
	print("RD-016 equipment: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func legacy_tight_pack(original: Dictionary) -> void:
	var data := original.duplicate(true)
	data.version = 1
	var bag_ids := ["RD016-P2", "RD016-UHOL", "RD016-P1", "RD016-SPARE1", "RD-UNI-BOLT"]
	var ballast := Transform3D(Basis.IDENTITY, Vector3(-7.0, 1.1, 18.0))
	data.equipment["RD016-PLUG"] = {"where": "world", "pose": InventoryItem.transform_array(ballast)}
	var first_spot := Transform3D(Basis.IDENTITY, Vector3(-5.40, 0.09, 21.45))
	data.equipment["RD016-GAUGE"] = {"where": "world", "pose": InventoryItem.transform_array(first_spot)}
	data.equipment["RD016-UNI"].erase("origin")
	for index in bag_ids.size():
		var entry: Dictionary = data.equipment[bag_ids[index]]
		entry.where = "bag"
		entry.order = index
	var file := FileAccess.open(CHECKPOINT, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()
	var facility := FACILITY.instantiate()
	facility.enter_at_hall = true
	facility.resume_equipment_checkpoint = true
	facility.equipment_checkpoint_path = CHECKPOINT
	root.add_child(facility)
	current_scene = facility
	await physics_frame
	await physics_frame
	await process_frame
	var bench: WorkshopEquipmentBench = facility.equipment_bench
	var long_pouch := bench.registry[WorkshopEquipmentBench.LARGE] as WorkshopWearable
	check(long_pouch.state == InteractableObject.State.WORLD and long_pouch.global_position.distance_to(bench.global_position) < 3.0
		and long_pouch.storage.contains(bench.registry[WorkshopEquipmentBench.HAMMER])
		and long_pouch.global_position.distance_to(first_spot.origin) > 0.30
		and bench.equipment.container.items().size() == 4 and bench.equipment.workshop.available(),
		"Tight legacy checkpoint keeps the loaded long pouch beside the bench and restores the other records")
	facility.queue_free()
	await process_frame
