extends Node
## Linux graphical restart acceptance driver. Installed as an autoload only in
## the test's disposable copy. Real menu and terminal buttons own save/load.
const LOCKER := "99067a5f1e59612450e2360676c29aec"
const TERMINAL_SPOT := Vector3(0, 0.01, -4.1)
var failures: Array[String] = []
var checks := 0
var stage := OS.get_environment("RD_RESTART_STAGE")
var evidence := OS.get_environment("RD_RESTART_EVIDENCE")
var scene: Node3D

func _ready() -> void:
	if not stage.is_empty():
		run.call_deferred()

func frames(count: int) -> void:
	for index in count:
		await get_tree().physics_frame

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures.append(message)
		push_error(message)
	return ok

func button(parent: Node, title: String) -> Button:
	for child in parent.find_children("*", "Button", true, false):
		if child.text.to_upper() == title.to_upper():
			return child
	return null

func press(parent: Node, title: String) -> bool:
	var control := button(parent, title)
	if not check(control != null and not control.disabled, "Available button: " + title):
		return false
	if DisplayServer.get_name() == "headless":
		control.pressed.emit()
	else:
		var point := control.get_global_rect().get_center()
		var motion := InputEventMouseMotion.new()
		motion.position = point
		control.get_viewport().push_input(motion, true)
		for down in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = point
			click.pressed = down
			control.get_viewport().push_input(click, true)
	return true

func entity(id: String) -> InteractableObject:
	for child in scene.find_children("*", "RigidBody3D", true, false):
		if child is InteractableObject and child.definition != null and String(child.definition.object_id) == id:
			return child
	return null

func locker() -> LayoutPlaceholder:
	return scene.get_node("InteractionUI").layout_editor.workspace.items[LOCKER]

func service() -> ServicePanel:
	return (entity("RD-GEN-PANEL") as MechanicalComponent).service_panel

func stock(title: String, point: Vector3) -> InteractableObject:
	var supply: ScrapSupply = scene.scrap_supply
	for i in supply.catalog.size():
		if supply.catalog[i].title == title:
			var item := supply.dispense(i)
			if check(item != null, "Dispense " + title):
				scene.get_node("Otis").equipment.restore_world(item, Transform3D(Basis.IDENTITY, point), false)
			return item
	check(false, "Catalog includes " + title)
	return null

func setup_session() -> void:
	# Build the physical fixture at normal simulation steps before taking screenshots.
	RenderingServer.render_loop_enabled = false
	var actor: OtisController = scene.get_node("Otis")
	var shop := actor.equipment.workshop
	var bench: WorkshopEquipmentBench = scene.equipment_bench
	check(shop.wear(bench.packed_belt, true).is_empty(), "Wear utility belt")
	var pouch := bench.registry[bench.LARGE] as WorkshopWearable
	check(shop.detach(pouch, true).is_empty(), "Detach loaded hammer pouch")
	check(shop.assign(8, bench.registry[bench.WRENCH_HOLSTER]).is_empty(), "Bind wrench to 8")
	check(shop.choose(8).is_empty(), "Draw the wrench from the custom binding")
	bench.registry[bench.WRENCH].definition.condition = "Witness mark 019"
	var case_item := entity("RD017-TOOLS") as PhysicalContainer
	check(case_item.storage.insert(bench.registry[&"RD016-GAUGE"]).is_empty(), "Place inspection gauge in toolbox")
	var donor := entity("RD016B-FITTINGS")
	var source := donor.storage_owner
	if check(case_item.storage.admission(donor, null, source).is_empty(), "Add fittings to toolbox"):
		source.commit_remove(donor)
		case_item.storage.commit_insert(donor)
		source.changed.emit()
		case_item.storage.changed.emit()
	# The shim pack is turned onto a different floor space inside the case.
	for entry in case_item.storage.records():
		if entry.body.definition.object_id == &"RD017-SHIMS":
			entry.internal_pose = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.105, 0.014, 0.025))
			entry.packed = true
	var furniture := locker()
	actor.equipment.restore_world(pouch, Transform3D(furniture.global_basis, furniture.to_global(Vector3(-0.25, 0.71, 0) * furniture._base_size)), false)
	furniture.doors[0].toggle()
	var panel := service()
	panel.configure(3)
	check(panel.strike_corner(panel.flange.to_global(Vector3(-0.037, 0.037, -0.003))), "Partially straighten bent cover")
	for i in 360:
		panel.bolts[1].turn(1.0 / 60.0, 1.0)
	panel.update_geometry()
	var probe: AuroraProbe = scene.aurora
	probe.global_position = Vector3(1.7, 1.65, 12.9)
	probe.linear_velocity = Vector3.ZERO
	probe.command(&"wait_here")
	var crane: BridgeCrane = scene.overhead_crane
	var floor_point := crane.to_global(Vector3(-2.02, 0.13, 8))
	var rod := stock("Long steel rod", floor_point)
	if rod == null:
		return
	await frames(65)
	var plate_at := rod.global_position + Vector3(-0.14, 0.061, 0)
	var plate := stock("Medium flat plate", plate_at)
	if plate == null:
		return
	await frames(18)
	var bolt: InstalledFastener = scene.fastening.create_round(FasteningTool.GRADES[0])
	var install: String = scene.fastening.install(bolt, plate_at + Vector3.UP * 0.5, Vector3.DOWN, 1.0)
	check(install.is_empty() and rod.fastened and plate.fastened, "Join rod to plate: " + install)
	var kinds := ["Short angle iron", "Flat Bar — 20 ft", "Round Bar — 20 ft", "Wide-Flange Beam — 30 ft", "Machinery Test Block — 5 t"]
	for index in kinds.size():
		var drop := crane.to_global(Vector3(0, 0.47, 12.0 + 1.3 * index))
		stock(kinds[index], drop)
		await frames(5)
	crane.adjust_hook_steps(-48, false)
	await frames(465)
	var rig := crane.attach_load(rod, rod.to_global(Vector3(0.52, 0.012, 0)))
	check(rig.is_empty(), "Rig the assembled stock: " + rig)
	crane.adjust_hook_steps(23, false)
	await frames(360)
	actor.global_position = TERMINAL_SPOT
	actor.camera.look_at(scene.get_node("Terminal").global_position)
	await frames(8)

func inspect_session() -> Dictionary:
	var actor: OtisController = scene.get_node("Otis")
	var bench: WorkshopEquipmentBench = scene.equipment_bench
	var shop := actor.equipment.workshop
	var pouch := entity(bench.LARGE) as WorkshopWearable
	var case_item := entity("RD017-TOOLS") as PhysicalContainer
	var crane: BridgeCrane = scene.overhead_crane
	var panel := service()
	var furniture := locker()
	var ids := []
	var generated := 0
	for child in scene.find_children("*", "RigidBody3D", true, false):
		if child is InteractableObject and child.definition != null:
			ids.append(String(child.definition.object_id))
			generated += int(child.has_meta(ScrapSupply.PROVENANCE))
	ids.sort()
	check(shop.belt == bench.packed_belt and shop.bindings.get(8) == bench.WRENCH_HOLSTER, "Custom worn belt and hotkey")
	check(shop.thigh_socket.storage.contains(bench.registry[bench.UNI]), "Original thigh tool in its socket")
	var wrench: InteractableObject = bench.registry[bench.WRENCH]
	var holster := bench.registry[bench.WRENCH_HOLSTER] as WorkshopWearable
	check(actor.equipment.held_item() == wrench and shop.hand_origin == holster.storage and wrench.definition.condition == "Witness mark 019", "Wrench retains active hand, marked condition and return holster")
	check(not shop.belt.mounts.has(pouch) and pouch.storage.contains(bench.registry[bench.HAMMER]), "Detached pouch retains original hammer")
	var on_shelf := furniture.to_local(pouch.global_position) / furniture._base_size
	check(absf(on_shelf.x) < 0.5 and absf(on_shelf.z) < 0.5 and on_shelf.y > 0.35, "Loaded pouch remains supported inside locker: " + str(on_shelf))
	check(case_item.storage.items().size() == 3 and case_item.storage.contains(entity("RD016-GAUGE")) and case_item.storage.contains(entity("RD016B-FITTINGS")) and case_item.storage.contains(entity("RD017-SHIMS")), "Toolbox holds its three original contents")
	for entry in case_item.storage.records():
		if entry.body == entity("RD017-SHIMS"):
			check(entry.packed and entry.internal_pose.is_equal_approx(Transform3D(Basis(Vector3.UP, PI / 2), Vector3(-0.105, 0.014, 0.025))), "Custom rotated shim arrangement survived")
	check(absf(furniture.doors[0].rotation.y) > 0.7 and absf(furniture.doors[1].rotation.y) < 0.02, "Open left and closed right locker doors")
	check(generated == 7, "Exactly seven generated objects")
	check(scene.fastening.connections.size() == 1 and scene.fastening.connections[0].bolts.size() == 1, "One joined physical assembly and one bolt")
	var rod := entity("RD-SCRAP-1")
	check(rod != null and rod.fastened and crane.rigged_body() == rod.assembly_root() and rod.global_position.y > 0.25, "Joined load remains suspended on original rig")
	check(panel.bend > 0 and panel.bolts[1].condition == ServiceFastener.Condition.BROKEN and panel.studs[1].visible, "Bent service panel retains broken stud")
	check(scene.aurora.waiting and scene.aurora.desired_position.distance_to(Vector3(1.7, 1.65, 12.9)) < 0.2, "Aurora retains waiting station")
	check(actor.global_position.distance_to(TERMINAL_SPOT) < 0.2, "Otis remains at the administrative terminal")
	return {"ids": ids, "bend": panel.bend, "shelf": [on_shelf.x,on_shelf.y,on_shelf.z], "toolbox_kg":case_item.mass, "load_y":rod.global_position.y if rod != null else -1.0, "bolt_grade":String(scene.fastening.connections[0].bolts[0].grade.title) if not scene.fastening.connections.is_empty() else "", "save_directory":ProjectSettings.globalize_path("user://")}

func photograph(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	check(image != null and image.save_webp(evidence.path_join(title + ".webp"), false, 0.86) == OK, "Capture " + title)

func detail_photos() -> void:
	var previous := get_viewport().get_camera_3d()
	var gameplay_ui := scene.get_node("InteractionUI") as CanvasLayer
	var ui_was_visible := gameplay_ui.visible
	gameplay_ui.hide()
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.make_current()
	var furniture := locker()
	camera.global_position = furniture.to_global(Vector3(-0.72, 1.10, -2.8) * furniture._base_size)
	camera.look_at(furniture.to_global(Vector3(0,0.54,0) * furniture._base_size))
	await photograph(stage + "-locker")
	var panel := service()
	camera.global_position = panel.to_global(Vector3(0.15, 0.23, 1.34))
	camera.look_at(panel.global_position)
	await photograph(stage + "-panel")
	var rod := entity("RD-SCRAP-1")
	if rod != null:
		camera.global_position = rod.global_position + Vector3(-1.40, 0.62, -1.72)
		camera.look_at(rod.global_position + Vector3.UP * 0.25)
		await photograph(stage + "-assembly")
	previous.make_current()
	gameplay_ui.visible = ui_was_visible
	camera.queue_free()

func terminal_save() -> void:
	var terminal: TerminalInteraction = scene.terminal_session
	var actor: OtisController = scene.get_node("Otis")
	actor.camera.look_at(scene.get_node("Terminal").global_position)
	await frames(4)
	if not check(terminal.enter(), "Enter administrative CRT via its reach and visibility checks"):
		return
	await frames(24)
	var screen := terminal.screen_ui
	if not press(screen, "Checkpoint"):
		return
	await frames(2)
	if press(screen, "SAVE FACILITY STATE"):
		await frames(10)
		check(screen.detail.text.begins_with("FACILITY STATE SAVED"), "Terminal confirms the write: " + screen.detail.text)
		await photograph(stage + "-terminal")
	terminal.leave()

func run() -> void:
	await frames(4)
	var menu := get_tree().current_scene
	if stage in ["desktop", "terminal", "recover", "legacy"]:
		await photograph(stage + "-menu")
	var menu_action := "Continue saved world"
	if stage in ["create", "fixture", "fresh"]:
		menu_action = "Engineering Test Hall"
	elif stage == "recover":
		check(button(menu, "Continue saved world").disabled, "Damaged primary disables Continue")
		menu_action = "Recover previous world"
	elif stage == "legacy":
		check(button(menu, "Continue saved world").disabled, "Legacy checkpoint is not advertised as a saved world")
		menu_action = "Import legacy equipment"
	if not press(menu, menu_action):
		finish({})
		return
	for i in 180:
		await frames(1)
		if get_tree().current_scene is Node3D:
			break
	scene = get_tree().current_scene as Node3D
	var issue := ""
	if scene == null and is_instance_valid(menu) and menu.get("status") != null:
		issue = menu.status.text
	if not check(scene != null, "Menu opens Facility: " + issue):
		finish({})
		return
	await frames(10)
	if stage in ["desktop", "terminal", "recover", "legacy"]:
		for tick in 240:
			if scene.get("world_ready") == true:
				break
			await frames(1)
		if not check(scene.get("world_ready") == true, "Continued Facility finished restoration"):
			finish({})
			return
	if stage == "fresh":
		check(scene.equipment_bench.equipment.workshop.belt == null, "Fresh Hall starts with a bench belt")
		finish({})
		return
	if stage == "legacy":
		var actor: OtisController = scene.get_node("Otis")
		check(actor.equipment.workshop.belt != null and actor.equipment.workshop.bindings.get(8) == WorkshopEquipmentBench.UNI_HOLSTER, "Fresh Facility imported original legacy belt bindings")
		actor.global_position = TERMINAL_SPOT
		await frames(5)
		await terminal_save()
		finish({})
		return
	if stage in ["create", "fixture"]:
		await setup_session()
		RenderingServer.render_loop_enabled = true
	var snapshot := inspect_session()
	if OS.get_environment("RD_PLANT_RESTART") == "1":
		var expected_on := stage == "terminal"
		for id in [&"extractor", &"coolant", &"generator"]:
			var machine: Node3D = scene.plant[id]
			var required := not expected_on if id == &"generator" else expected_on
			check(machine.commanded == required, "Restored " + String(id) + " command")
			if stage == "desktop":
				machine.toggle_machine()
				check(machine.commanded != required, "Operated " + String(id) + " switch")
		var witness: Dictionary = {}
		for id in [&"extractor", &"coolant", &"generator"]:
			witness[id] = scene.plant[id].commanded
		snapshot.plant = witness
		if stage == "terminal":
			await frames(24)
			var cues: Array = []
			for voice: AudioStreamPlayer3D in scene.find_children("*", "AudioStreamPlayer3D", true, false):
				if voice.playing and voice.bus == &"Machinery":
					cues.append({"voice":str(voice.get_path()),"position":str(voice.global_position)})
			snapshot.machinery_voices = cues
			for id in [&"extractor", &"coolant", &"generator"]:
				var voice := scene.get_node_or_null("FacilityAudio/" + String(id)) as AudioStreamPlayer3D
				if id == &"generator":
					check(voice == null or not voice.playing, "Restored disabled generator stays silent")
				else:
					var motor: Node3D = scene.plant[id].moving_part
					check(voice != null and voice.playing and voice.global_position.distance_to(motor.global_position) < 0.01, "Restored spatial voice at " + String(id) + " motor")
	if stage in ["desktop", "terminal", "recover"]:
		var load_body: RigidBody3D = scene.overhead_crane.rigged_body()
		if load_body != null:
			var at := load_body.global_position
			var peak_motion := 0.0
			var peak_speed := 0.0
			for tick in 120:
				await frames(1)
				peak_motion = maxf(peak_motion, at.distance_to(load_body.global_position))
				peak_speed = maxf(peak_speed, load_body.linear_velocity.length())
			snapshot["load_excursion_m"] = peak_motion
			snapshot["load_peak_mps"] = peak_speed
			check(peak_motion < 0.15 and peak_speed < 0.5, "Suspended load remained stable over two simulation seconds")
	if DisplayServer.get_name() != "headless":
		await detail_photos()
	if stage in ["create", "desktop"]:
		if stage == "desktop":
			var marker := scene.equipment_bench.equipment.workshop as WorkshopEquipment
			check(marker.assign(9, marker.thigh_socket).is_empty(), "Desktop session changes socket binding")
		await terminal_save()
	if stage == "recover":
		check(not scene.equipment_bench.equipment.workshop.bindings.has(9), "Backup restored first revision before desktop change")
	if stage == "terminal":
		check(scene.equipment_bench.equipment.workshop.bindings.get(9) == WorkshopEquipmentBench.UNI_HOLSTER, "Terminal launch restored desktop's second save")
	finish(snapshot)

func finish(snapshot: Dictionary) -> void:
	var report := {"stage":stage, "pid": OS.get_process_id(), "display":DisplayServer.get_name(), "desktop": OS.get_environment("RD_DESKTOP_LAUNCH") == "1", "checks":checks, "failures":failures, "snapshot":snapshot}
	var output := FileAccess.open(evidence.path_join(stage + ".json"), FileAccess.WRITE)
	output.store_string(JSON.stringify(report, "\t"))
	output.close()
	print("World restart ", stage, ": ", checks, " checks; ", failures)
	get_tree().quit(0 if failures.is_empty() else 1)
