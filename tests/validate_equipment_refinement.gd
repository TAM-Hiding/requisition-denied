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

func wait_steps(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	facility.enter_at_hall = true
	root.add_child(facility)
	current_scene = facility
	await wait_steps(5)
	var bench: WorkshopEquipmentBench = facility.equipment_bench
	var equipment := bench.equipment
	var actor := equipment.actor
	var workshop := equipment.workshop
	var ui := facility.get_node("InteractionUI")
	var search: ContainerSearch = ui.container_search
	var belt := bench.packed_belt
	var uni := bench.registry[WorkshopEquipmentBench.UNI] as FasteningTool
	var first: FasteningTool = facility.bolt_tool
	var holster := bench.registry[WorkshopEquipmentBench.UNI_HOLSTER] as WorkshopWearable
	var long := bench.registry[WorkshopEquipmentBench.LARGE] as WorkshopWearable
	var small := bench.registry[WorkshopEquipmentBench.SMALL] as WorkshopWearable
	var wrench: InteractableObject = facility.get_node("Wrench")
	var hammer := bench.registry[WorkshopEquipmentBench.HAMMER]
	var deep := bench.registry[WorkshopEquipmentBench.DEEP] as WorkshopWearable
	check(uni.definition.display_name == "Uni-Bolt II™" and uni.definition.object_id != first.definition.object_id, "Revision preserves both original physical identities")
	check(uni.mass == first.mass and InventoryItem.from_body(uni).dimensions().is_equal_approx(InventoryItem.from_body(first).dimensions())
		and uni.rounds.size() == first.rounds.size() and uni.rounds[0] != first.rounds[0], "Equivalent collision and capacity with separate ammunition")
	var shell := uni.get_node("Housing").get_child(0) as MeshInstance3D
	check(shell.mesh is ArrayMesh and shell.material_override.albedo_color.r > 0.6 and shell.material_override.albedo_color.g < 0.2, "Revision uses cherry-red beveled geometry")
	check(equipment.pick_up(belt).ok and workshop.wear(belt).is_empty(), "Wear the demonstration belt")
	var filler := bench.registry[&"RD016-SPARE2"] as WorkshopWearable
	check(equipment.pick_up(filler).ok and workshop.install(filler, 0, 0).is_empty(), "Former Uni-Bolt cells accept a full two-cell attachment")
	var before := belt.mounts.duplicate()
	var wrench_mount := bench.registry[WorkshopEquipmentBench.WRENCH_HOLSTER] as WorkshopWearable
	var reordered := workshop.plan_rearrangement(wrench_mount, 1, 0)
	check(reordered.issue.is_empty() and reordered.mounts[small].x == 0 and reordered.mounts[long].x == 4,
		"Reorder only when the requested cell cannot preserve neighbor order")
	var proposed := workshop.plan_rearrangement(long, 0, 0)
	check(proposed.issue.is_empty() and proposed.mounts[long].x == 0 and proposed.mounts[filler].x == 2
		and proposed.mounts[small].x == 5 and belt.mounts == before, "Multi-cell plan previews several shifts without mutating the rail")
	check(workshop.plan_rearrangement(long, 0, 0).mounts == proposed.mounts, "Least displacement is deterministic")
	check(workshop.rearrange(long, 0, 0).is_empty() and belt.mounts == proposed.mounts
		and long.storage.contains(hammer) and holster.storage.contains(uni), "Commit matches plan and preserves loaded identities")
	check(workshop.choose(2).is_empty() and equipment.held_item() == uni and workshop.hand_origin == holster.storage, "Chassis hotkey and return target survive belt rearrangement")
	var one := workshop.plan_rearrangement(small, 2, 180)
	check(one.issue.is_empty() and workshop.rearrange(small, 2, 180).is_empty()
		and belt.mounts[small].y == 180 and workshop.choose(2).is_empty(), "One-cell move preserves return target and honors explicit orientation")
	check(equipment.pick_up(deep).ok and not workshop.rearrange(deep, 1, 0).is_empty()
		and equipment.held_item() == deep, "Insufficient capacity preserves the held attachment")
	check(equipment.drop().ok, "Free the hand after the rejected mount")
	check(workshop.choose(4).is_empty() and equipment.held_item() == hammer, "Draw hammer")
	var presentation := equipment.presentation
	presentation.update_first_person_hand()
	var hand := presentation.first_person_hand
	check(is_instance_valid(hand) and hammer.definition.grip.pose == EquipmentGrip.Pose.POWER and uni.definition.grip.pose == EquipmentGrip.Pose.TRIGGER,
		"Presentation uses reusable power and trigger definitions")
	if is_instance_valid(hand):
		var grip := hand.get_node("ToolAlignment") as Node3D
		presentation.update_first_person_hand()
		check(not hand.visible or grip.global_position.distance_to(hammer.to_global(hammer.definition.grip.center)) < 0.001,
			"First-person grip is attached at the actual tool handle")
		var hand_to_model := hammer.global_transform.affine_inverse() * hand.global_transform
		check((actor.camera.global_basis.inverse() * hand.global_basis * Vector3.FORWARD).dot(Vector3.LEFT) > 0.95,
			"First-person hammer palm presses into the side of the grip wrap")
		var metacarpal := hand.get_node("MiddleFinger") as Node3D
		var finger_pad := hand.get_node("MiddleTip") as Node3D
		var thumb_pad := hand.get_node("ThumbTip") as Node3D
		check((hand_to_model * finger_pad.position).distance_to(hammer.definition.grip.center) < 0.04
			and finger_pad.basis.y.dot(metacarpal.basis.y) < 0.50
			and finger_pad.position.y < grip.position.y and thumb_pad.position.y > grip.position.y,
			"Power-grip finger pads curl across the shaft opposite the thumb")
		var chassis := actor.get_node("ICF01_Wayfarer") as WayfarerRig
		chassis.animate(1, true, false)
		var arm: Dictionary = chassis.limbs[1]
		var shoulder: float = arm.shoulder.rotation.x
		var elbow: float = arm.forearm.rotation.x
		var grip_start := chassis.right_grip().global_position
		presentation.start_hammer({"normal":Vector3.BACK})
		presentation.strike_time = HeldItemPresentation.STRIKE_SECONDS - 0.072
		chassis.animate(1, true, false)
		var cocked: float = arm.forearm.rotation.x
		check(cocked > elbow + 0.8 and absf(arm.shoulder.rotation.x - shoulder) < 0.1,
			"The elbow raises the hammer with limited shoulder travel")
		presentation.strike_time = HeldItemPresentation.STRIKE_SECONDS - HeldItemPresentation.CONTACT_SECONDS
		chassis.animate(1, true, false)
		check(arm.shoulder.rotation.x > shoulder + 0.25 and arm.forearm.rotation.x < cocked - 0.8
			and grip_start.distance_to(chassis.right_grip().global_position) > 0.05,
			"The elbow extends into the impact pose while the shoulder guides the moving grip")
		presentation.update_pose(0)
		presentation.update_first_person_hand()
		check(grip.global_position.distance_to(hammer.to_global(hammer.definition.grip.center)) < 0.001
			and (hammer.global_transform.affine_inverse() * hand.global_transform).is_equal_approx(hand_to_model),
			"The hand and hammer retain the same grasp through a strike")
		presentation.strike_time = 0
		var impacts: Array[PhysicsBody3D] = []
		presentation.hammer_contact.connect(func(target: PhysicsBody3D): impacts.append(target))
		var contact_point := actor.camera.to_global(Vector3(0, 0, -0.85))
		presentation.start_hammer({"collider": wrench, "normal": Vector3.BACK, "position": contact_point})
		presentation._physics_process(0.14)
		check(impacts.is_empty(), "The hammer winds up before making contact")
		presentation.start_hammer({"collider": hammer, "normal": Vector3.UP})
		presentation._physics_process(0.01)
		var wall_angles := presentation.hammer_angles(true)
		var face: MeshInstance3D = hammer.get_node("StrikingFace")
		var face_center := face.transform * (Vector3.DOWN * (face.mesh as CylinderMesh).height * 0.5)
		var face_at_impact := presentation.pose_origin_camera() + actor.camera.global_basis.inverse() * (presentation.presentation_basis() * face_center)
		check(Vector2(face_at_impact.x, face_at_impact.y).length() < 0.005,
			"The physical striking face reaches the target sightline at impact")
		presentation._physics_process(0.18)
		check(impacts == [wrench] and presentation.strike_time == 0,
			"A repeated press during the swing preserves its target and emits one contact")
		presentation.start_hammer({"normal": Vector3.UP})
		presentation._physics_process(0.15)
		var floor_angles := presentation.hammer_angles(true)
		check(floor_angles.y < wall_angles.y - 0.3 and floor_angles.z < wall_angles.z,
			"A floor strike extends the elbow lower and angles the face down")
		presentation._physics_process(0.2)
		presentation.update_pose(0)
		presentation.update_first_person_hand()
	check((presentation.presentation_basis() * Vector3.RIGHT).dot(-actor.camera.global_basis.z) > 0.9,
		"Actual first-person hammer pose puts the flat face forward")
	check(equipment.store_world(wrench).ok and equipment.equip_item(wrench).ok and long.storage.contains(hammer), "Switching returns hammer while drawing Chamber wrench")
	check(workshop.to_satchel(hammer).is_empty() and workshop.store_in(wrench, long).is_empty()
		and long.storage.contains(wrench), "Empty long pouch fits the Chamber wrench with correct orientation")
	check(workshop.choose(4).is_empty() and not workshop.store_in(equipment.held_item(), holster).is_empty(), "Dedicated Uni-Bolt holster rejects ordinary tools")
	check(workshop.choose(1).is_empty(), "Return current equipment")
	check(ui.equipment_readout.row.get_child_count() == 4, "Single equipment row contains configured bindings and hands")
	ui.equipment_readout.size.x = 110
	ui.equipment_readout.refresh()
	check(ui.equipment_readout.row.get_combined_minimum_size().x <= 112.0, "Equipment row compacts for narrower viewports")
	ui.update_location_readout()
	check(ui.location_readout.text.contains("ENGINEERING TEST HALL"), "Hall location matches Otis")
	actor.global_position = Vector3(0, 0.05, 4)
	ui.update_location_readout()
	check(ui.location_readout.text.contains("SYSTEMS TEST CHAMBER"), "Chamber location updates on transition")
	actor.global_position = Vector3(26, 0.05, 4)
	ui.update_location_readout()
	check(ui.location_readout.text.contains("LOCATION UNREGISTERED"), "Unknown spaces have a fallback")

	await exercise_search(bench, search, ui.hud)
	facility.queue_free()
	await process_frame
	print("RD-016B equipment refinement: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func exercise_search(bench: WorkshopEquipmentBench, search: ContainerSearch, hud: Control) -> void:
	var equipment := bench.equipment
	var actor := equipment.actor
	var box := bench.search_fixtures[1] as PhysicalContainer
	var pouch := bench.search_fixtures[3] as WorkshopWearable
	actor.global_position = bench.global_position + Vector3(0, 0.06, 1.80)
	actor.camera.look_at(box.global_position)
	check(not box.opened and box.query_actions().has(&"open_search") and not box.inspection_information().description.contains("Feeler"),
		"Closed exterior inspection exposes ratings without revealing contents")
	check(search.enter(box, hud).is_empty() and box.opened and search.bag.active
		and search.bag.container.definition.interior_style == &"box", "Open a world box with the shared physical view")
	var storage := box.storage
	var gauge := storage.items()[0]
	var cover := storage.items()[1]
	await wait_steps(8)
	var proxy: RigidBody3D = search.bag.interior.proxies[gauge]
	var point := search.bag.camera.unproject_position(proxy.global_position)
	check(search.bag.interior.pick(search.bag.camera, point).get("item") == cover, "Loose plate obscures the gauge from the default camera")
	search.take(gauge)
	check(storage.contains(gauge) and search.feedback.text.begins_with("DENIED"), "Concealed item cannot bypass the extraction gate")
	check(search.bag.interior.begin_drag(cover), "Visible cover can be dragged out of the way")
	search.bag.interior.drag_goal.y = 0.38
	await wait_steps(75)
	check(search.bag.interior.can_extract(cover), "Lift the whole cover through the opening")
	var gross := box.mass
	search.take(cover)
	check(equipment.held_item() == cover and cover.storage_owner == null and not storage.contains(cover)
		and is_equal_approx(box.mass, gross - cover.mass), "Retrieval preserves ownership and adjusts gross mass")
	proxy = search.bag.interior.proxies[gauge]
	point = search.bag.camera.unproject_position(proxy.global_position)
	check(search.bag.interior.pick(search.bag.camera, point).get("item") == gauge, "Removing the cover reveals the same gauge")
	search.store_held()
	check(storage.contains(cover) and equipment.held_item() == null and is_equal_approx(box.mass, gross), "Place held item back into the open box")
	search.leave()
	check(not box.opened and storage.items().size() == 2 and actor.controls_enabled, "Closing restores controls and preserves contents")
	check(equipment.pick_up(box).ok, "Portable loaded box can be carried")
	check(search.enter(box, hud).is_empty() and storage.contains(gauge), "Carried box opens with its original contents")
	search.leave()
	check(equipment.stow().ok and equipment.container.contains(box), "The loaded physical box can be placed in satchel if it fits")
	check(search.enter(box, hud).is_empty(), "Search a stored box without unpacking it")
	search.leave()
	check(equipment.pick_up(pouch).ok and search.enter(pouch, hud).is_empty()
		and search.bag.container.definition.interior_style == &"pouch" and pouch.storage.items().size() == 1,
		"Search a detached loaded pouch while held")
	var trim := search.bag.interior.find_child("PouchWebbing", true, false)
	check(trim != null and trim.get_child(0).mesh == pouch.webbing_visual.get_child(0).mesh
		and trim.get_parent().material_override == pouch.fabric, "Flexible search uses its own pouch's canvas and webbing")
	search.leave()
	check(equipment.stow().ok and search.enter(pouch, hud).is_empty(), "Search the same loaded pouch while in the satchel")
	search.leave()
	check(not pouch.storage.admission(box, null, equipment.container).is_empty(), "Nested containers are refused")
	actor.global_position += Vector3(0, 0, 8)
	check(not search.enter(bench.search_fixtures[2], hud).is_empty(), "World container reach is enforced")
