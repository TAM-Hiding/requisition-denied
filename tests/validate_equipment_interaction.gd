extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for index in count:
		await process_frame

func point(panel: WorkshopEquipmentPanel, cell: int) -> Vector2:
	return Vector2(4 + (cell + 0.5) * (panel.rail.size.x - 8) / 6.0, 34)

func owned_once(item: InteractableObject, equipment: EquipmentController, bench: WorkshopEquipmentBench) -> bool:
	var owners := 1 if equipment.held_item() == item else 0
	if equipment.container.contains(item):
		owners += 1
	for stored: InteractableObject in bench.registry.values():
		if stored is WorkshopWearable and stored.storage != null and stored.storage.contains(item):
			if stored.storage != item.storage_owner:
				return false
			owners += 1
	return owners == 1

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	facility.enter_at_hall = true
	root.add_child(facility)
	current_scene = facility
	await frames(5)
	var bench: WorkshopEquipmentBench = facility.equipment_bench
	var equipment := bench.equipment
	var workshop := equipment.workshop
	var ui := facility.get_node("InteractionUI")
	var screen: InventoryScreen = ui.inventory
	var panel := screen.belt_panel
	var belt := bench.packed_belt
	var small := bench.registry[WorkshopEquipmentBench.SMALL] as WorkshopWearable
	var wrench := bench.registry[WorkshopEquipmentBench.WRENCH_HOLSTER] as WorkshopWearable
	var uni_mount := bench.registry[WorkshopEquipmentBench.UNI_HOLSTER] as WorkshopWearable
	var long := bench.registry[WorkshopEquipmentBench.LARGE] as WorkshopWearable
	var hall_uni := bench.registry[WorkshopEquipmentBench.UNI] as FasteningTool
	var chamber_uni: FasteningTool = facility.bolt_tool
	var gauge := bench.registry[&"RD016-GAUGE"]
	var hammer := bench.registry[WorkshopEquipmentBench.HAMMER]
	var deep := bench.registry[&"RD016-DEEP"] as WorkshopWearable
	check(equipment.pick_up(belt).ok and equipment.store_world(chamber_uni).ok and equipment.store_world(gauge).ok, "Seed the observed sequence with two authored Uni-Bolts and the gauge")
	check(screen.show_inventory(ui.hud) and screen.bag.active and screen.preview.visible and not screen.grid_scroll.visible,
		"Inventory opens with Bag View and chassis side by side")
	await frames(4)
	var belt_drag := {"item": belt}
	check(panel.can_rail_drop(Vector2(15, 12), belt_drag), "The visual rail accepts a held belt")
	panel.drop_on_rail(Vector2(15, 12), belt_drag)
	await frames(2)
	check(workshop.belt == belt and equipment.held_item() == null and panel.cards.size() == 3 and panel.socket_button.visible, "One visual card per installed attachment")
	check(hall_uni.definition.object_id != chamber_uni.definition.object_id
		and hall_uni.definition.display_name != chamber_uni.definition.display_name, "Distinct authored names and stable IDs identify the two tools")
	check(workshop.choose(2).is_empty() and equipment.held_item() == hall_uni, "Draw the Hall unit while the Chamber unit remains in satchel")
	screen.selected = gauge
	screen.perform_action(0)
	check(equipment.held_item() == gauge and hall_uni.storage_owner == uni_mount.storage and chamber_uni.storage_owner == equipment.container
		and owned_once(hall_uni, equipment, bench) and owned_once(chamber_uni, equipment, bench) and owned_once(gauge, equipment, bench),
		"Equipping the gauge stows the Hall unit in its return holster and preserves the Chamber unit")
	check(not screen.bag.interior.proxies.has(hall_uni) and screen.bag.interior.proxies.has(chamber_uni)
		and not screen.bag.interior.proxies.has(gauge), "Satchel renders only its current physical contents")
	check(workshop.choose(2).is_empty() and equipment.held_item() == hall_uni, "Switch from gauge to Uni-Bolt")
	check(workshop.assign(8, small).is_empty() and not workshop.choose(8).is_empty()
		and equipment.held_item() == hall_uni and not equipment.container.contains(hall_uni), "A deliberate undersized stow fails without moving the tool")
	var wrench_tool := bench.registry[WorkshopEquipmentBench.WRENCH]
	check(workshop.to_satchel(wrench_tool).is_empty(), "Empty the wrench-only holster without changing the current tool")
	ui.use_equipment_hotkey(3)
	check(ui.status.text.begins_with("DENIED") and equipment.held_item() == hall_uni
		and wrench.storage.items().is_empty() and not equipment.container.contains(hall_uni),
		"Wrong holster denies deliberate stow with bottom-screen feedback and no satchel fallback")
	check(workshop.store_in(wrench_tool, wrench).is_empty(), "Restore the dedicated wrench before loaded attachment transfer")
	check(workshop.choose(2).is_empty() and equipment.held_item() == null and uni_mount.storage.contains(hall_uni), "Pressing an empty matching binding returns the held tool")

	var wrench_data := {"item": wrench}
	check(screen.can_drop_satchel(Vector2.ZERO, wrench_data), "Satchel highlights a valid loaded-holster destination")
	screen.drop_satchel(Vector2.ZERO, wrench_data)
	await frames(2)
	check(equipment.container.contains(wrench) and wrench.storage.items().size() == 1, "Loaded holster stays intact during drag to satchel")
	var small_data := {"item": small, "offset": 0}
	check(panel.can_rail_drop(point(panel, 2), small_data), "Direct move previews an empty belt cell")
	panel.drop_on_rail(point(panel, 2), small_data)
	await frames(2)
	check(belt.mounts[small] == Vector2i(2, 0), "Direct rearrangement moves the same pouch")
	check(not panel.can_rail_drop(point(panel, 5), {"item": long}) and belt.mounts[long].x == 4, "A footprint beyond the rail is rejected")
	check(panel.can_rail_drop(point(panel, 3), wrench_data), "Loose holster from satchel can be remounted")
	panel.drop_on_rail(point(panel, 3), wrench_data)
	await frames(2)
	check(belt.mounts.has(wrench) and belt.mounts[wrench].x == 3 and wrench.storage.items().size() == 1, "Remount keeps the loaded holster reference and new position")
	var gauge_data := {"item": gauge}
	check(panel.can_rail_drop(point(panel, 2), gauge_data), "Compatible satchel item previews green")
	panel.drop_on_rail(point(panel, 2), gauge_data)
	await frames(2)
	check(small.storage.contains(gauge) and owned_once(gauge, equipment, bench), "Drag moves gauge from satchel to pouch")
	screen.drop_satchel(Vector2.ZERO, gauge_data)
	await frames(2)
	check(gauge.storage_owner == equipment.container and owned_once(gauge, equipment, bench), "Drag moves gauge back to satchel")
	check(workshop.choose(4).is_empty() and equipment.held_item() == hammer
		and (WorkshopEquipmentVisual.grip_basis(hammer) * Vector3.RIGHT).dot(Vector3.FORWARD) > 0.9
		and (WorkshopEquipmentVisual.grip_basis(hammer) * Vector3.FORWARD).dot(Vector3.UP) > 0.9,
		"Hammer grip places the head up and flat striking face forward")
	check(workshop.choose(4).is_empty(), "Hammer can be holstered deliberately")
	check(workshop.detach(long, true).is_empty() and equipment.pick_up(deep).ok
		and panel.can_rail_drop(point(panel, 4), {"item": deep}), "Deep pouch uses two contiguous cells")
	panel.drop_on_rail(point(panel, 4), {"item": deep})
	await frames(2)
	check(belt.mounts.has(deep) and workshop.assign(6, deep).is_empty() and workshop.choose(2).is_empty()
		and workshop.choose(6).is_empty() and deep.storage.contains(hall_uni), "Empty general-purpose deep pouch accepts Uni-Bolt on its own binding")
	check(workshop.choose(6).is_empty() and equipment.held_item() == hall_uni, "Deep pouch binding also draws the tool")
	check(workshop.detach(wrench, true).is_empty(), "Make temporary room while preserving the loaded wrench")
	check(workshop.choose(6).is_empty() and workshop.install(small, 3, 0).is_empty(), "Return the tool and shift the small pouch to create contiguous clearance")
	check(workshop.install(deep, 4, 180).is_empty() and deep.storage.contains(hall_uni), "Reorient loaded pouch without unpacking it")
	screen.refresh()

	var rig := equipment.actor.get_node("ICF01_Wayfarer") as WayfarerRig
	var copy := screen.preview.pivot.get_node("PreviewChassis/WornWorkshopBelt") as Node3D
	var holstered := copy.get_node_or_null("RD016-DEEP/RD016-UNI") as Node3D
	check(holstered != null and rig.belt_visual.get_node_or_null("RD016-DEEP/RD016-UNI") != null, "Stored tool renders under its mount on both rigs")
	if holstered != null:
		var before := holstered.global_position
		var local_pose := holstered.transform
		screen.preview.pivot.rotation.y += PI / 2.0
		check(before.distance_to(holstered.global_position) > 0.05 and holstered.transform == local_pose, "Worn gear moves with chassis rotation and keeps its attachment pose")
	check(workshop.choose(6).is_empty(), "Draw from the rotated configuration")
	rig.update_display_item(hall_uni)
	screen.refresh()
	copy = screen.preview.pivot.get_node("PreviewChassis/WornWorkshopBelt")
	var preview_grip := screen.preview.pivot.get_node("PreviewChassis").get_node(rig.core.get_path_to(rig.right_grip()))
	check(copy.get_node_or_null("RD016-DEEP/RD016-UNI") == null and preview_grip.get_child_count() == 1
		and preview_grip.get_node_or_null("HeldEquipment") != null, "Only the hand renders the drawn tool even when a live third-person display exists")
	screen.hide_inventory()
	facility.queue_free()
	await process_frame
	print("RD-016A equipment interaction: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
