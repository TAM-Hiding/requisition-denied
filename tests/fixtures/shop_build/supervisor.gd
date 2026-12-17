extends SceneTree
const SAVE := "user://supervisor-experiment.json"
var failures := 0
var parts: Array[InteractableObject] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures += 1

func run() -> void:
	var f := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(f)
	current_scene = f
	while not f.world_ready: await physics_frame
	for i in 12: await physics_frame
	var panel: ScrapPanel = f.robotics_session.scrap_panel
	# Exercise a mid-deposition denial without changing any persistent world
	# limits: the jig must not leave half a frame or bogus fracture records.
	var before_serial: int = f.scrap_supply.next_id
	var before_connections: int = f.fastening.connections.size()
	var before_failures: int = f.fastening.failed_welds.size()
	var before_weld: int = f.fastening.next_weld
	f.fastening.next_weld = WorldWelding.MAX_SEGMENTS-1
	var denied: Dictionary = preload("res://scripts/scrap/unsolicited_supervisor.gd").new().order(f.scrap_supply)
	check(not denied.ok and not f.scrap_supply.reference_building,"Mid-deposition denial releases fixture")
	check(f.scrap_supply.next_id==before_serial and f.fastening.connections.size()==before_connections
		and f.fastening.failed_welds.size()==before_failures and f.fastening.next_weld==WorldWelding.MAX_SEGMENTS-1,
		"Denied build rolls back parts, seams and serials")
	f.fastening.next_weld = before_weld
	for i in 4: await physics_frame
	f.scrap_supply.delivered.connect(func(part): parts.append(part))
	panel._tabs[3].pressed.emit()
	panel.select_stock(4)
	panel.dispense_button.pressed.emit()
	print(panel.feedback.text)
	check(parts.size()==8,"Eight real catalog pieces delivered")
	if parts.size()!=8:
		quit(1)
		return
	var system: FasteningSystem = f.fastening
	var base := parts[0]
	var head := parts[7] as VehicleModule
	var groups := []
	var length := 0.0
	var bolt_count := 0
	for group in system.connections:
		if group.a in parts and group.b in parts:
			groups.append(group)
			bolt_count += group.bolts.size()
			for segment in group.welds:
				length += segment.start.distance_to(segment.end)
	check(groups.size()==9,"Six welded connections, three bolted modules")
	check(absf(length-.72)<.001,"720 mm of physical weld")
	check(bolt_count==3,"Three independently removable service modules")
	check(system.connected_members(base).size()==8,"One compound rigid island")
	panel.dispense_button.pressed.emit()
	check(parts.size()==8,"Same-frame duplicate refused")
	for i in 120: await physics_frame
	check(system.connected_members(base).size()==8,"Assembly survived settling")
	check(not base.assembly_root().freeze,"Free physical body")
	print("Assembly mass ",base.assembly_root().mass)
	var machine: Dictionary = f.machines.describe(head)
	check(machine.oem_powered and machine.available_w==400,"Powered OEM optics")
	check(head.oem_label=="Unsolicited Supervisor" and head.oem_primary,"Named primary camera")
	var shelf := parts[4]
	var stock: Dictionary
	for entry in f.scrap_supply.catalog:
		if entry.recipe=="solid_block_130mm": stock=entry
	var specimen: InteractableObject = f.scrap_supply.create_article(stock,f.scrap_supply.next_id,
		shelf.global_transform.translated_local(Vector3(.06,.10,.12)))
	specimen.lock_rotation = false
	for i in 90: await physics_frame
	var local := shelf.to_local(specimen.global_position)
	check(absf(local.y-(.009+.0425))<.02 and absf(local.x)<.20 and absf(local.z)<.20,
		"Steel specimen settles on the welded shelf")
	var view: OemOptics = f.optics
	check(view.pilot.start(head).is_empty(),"Enter native powered pilot")
	if view.active():
		view.tilt(1600)
		for i in 32: await physics_frame
		var axle := head.get_node("Azimuth/Elevation") as Node3D
		check(absf(axle.rotation.x+OemOptics.PITCH)<.005,"Native pitch reaches downward stop")
		check(view.camera.is_position_in_frustum(specimen.global_position),"Specimen in camera field of view")
		view.finish()
	check(f.robotics.request_pose(head,1).is_empty(),"Request native pan")
	for i in 85: await physics_frame
	check(absf(head.get_node("Azimuth").rotation.y-deg_to_rad(70))<.01,"Powered pan reaches 70 degrees")

	var saved := WorldPersistence.save(f,SAVE)
	check(saved.ok,"Native checkpoint saves: "+saved.get("error",""))
	if saved.ok:
		var loaded := WorldPersistence.load_candidate(SAVE)
		check(loaded.ok,"Native checkpoint validates")
	var pack_bolt: InstalledFastener
	for group in groups:
		for bolt in group.bolts:
			if bolt.a==parts[5] or bolt.b==parts[5]: pack_bolt=bolt
	check(pack_bolt!=null and system.remove(pack_bolt),"Battery unbolts")
	check(not f.machines.describe(head).oem_powered,"Disconnected battery cuts optics")
	check(system.connected_members(base).size()==7,"Seven parts remain connected")
	for suffix in ["",".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE+suffix))
	var base_id := WorldEntities.id_for(base)
	var head_id := WorldEntities.id_for(head)
	f.queue_free()
	for i in 4: await physics_frame
	if saved.ok:
		var restored := preload("res://scenes/facility.tscn").instantiate()
		restored.pending_world = saved.data
		root.add_child(restored)
		current_scene = restored
		while not restored.world_ready: await physics_frame
		for i in 12: await physics_frame
		var restored_base := WorldEntities.resolve(restored,base_id)
		var restored_head := WorldEntities.resolve(restored,head_id)
		check(is_instance_valid(restored_base) and restored.fastening.connected_members(restored_base).size()==8,
			"Checkpoint restores eight connected members")
		check(is_instance_valid(restored_head) and restored.machines.describe(restored_head).oem_powered,
			"Restored optics have power")
		check(restored_head.oem_label=="Unsolicited Supervisor","Camera name survives save")
		restored.queue_free()
		for i in 4: await physics_frame
	quit(int(failures>0))
