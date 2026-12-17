extends SceneTree
var failures := 0
var checks := 0
const Collection := preload("res://scripts/scrap/shop_collection.gd")
func _initialize() -> void:
	run.call_deferred()
func check(ok: bool, message: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ")+message)
	if not ok: failures += 1
func run() -> void:
	for id in 4:
		var f := preload("res://scenes/facility.tscn").instantiate()
		root.add_child(f)
		current_scene = f
		while not f.world_ready: await physics_frame
		for i in 12: await physics_frame
		var parts: Array[InteractableObject] = []
		f.scrap_supply.delivered.connect(func(part): parts.append(part))
		var panel: ScrapPanel = f.robotics_session.scrap_panel
		var old_serial: int = f.scrap_supply.next_id
		var old_weld: int = f.fastening.next_weld
		var old_connections: int = f.fastening.connections.size()
		var old_failures: int = f.fastening.failed_welds.size()
		f.fastening.next_weld = WorldWelding.MAX_SEGMENTS-1
		var refused: Dictionary = Collection.new().order_design(f.scrap_supply,id)
		check(not refused.ok and parts.is_empty() and not f.scrap_supply.reference_building,
			"Partial fabrication refused without delivering articles")
		check(f.scrap_supply.next_id==old_serial and f.fastening.connections.size()==old_connections
			and f.fastening.failed_welds.size()==old_failures and f.fastening.next_weld==WorldWelding.MAX_SEGMENTS-1,
			"Partial fabrication rollback preserves existing graph and serials")
		f.fastening.next_weld = old_weld
		for i in 4: await physics_frame
		panel._tabs[3].pressed.emit()
		panel.select_stock(id+5)
		panel.dispense_button.pressed.emit()
		print(Collection.NAMES[id],": ",panel.feedback.text)
		check(parts.size()==Collection.COUNTS[id],"Actual catalog articles delivered")
		if parts.size()!=Collection.COUNTS[id]:
			f.queue_free()
			for i in 4: await physics_frame
			continue
		var system: FasteningSystem = f.fastening
		var base := parts[0]
		var groups := []
		var length := 0.0
		var bolts := 0
		for group in system.connections:
			if group.a in parts and group.b in parts:
				groups.append(group)
				bolts += group.bolts.size()
				for segment in group.welds:
					length += segment.start.distance_to(segment.end)
		print("Group count ",groups.size()," weld m ",length," bolts ",bolts)
		check(absf(length-[2.76,1.56,4.96,.576][id])<.003 and bolts==[10,3,2,0][id],
			"Real weld deposition and module count")
		panel.dispense_button.pressed.emit()
		check(parts.size()==Collection.COUNTS[id],"Same-frame repeat denied")
		check(system.connected_members(base).size()==parts.size(),"One physical rigid assembly")
		for i in 120: await physics_frame
		check(system.connected_members(base).size()==parts.size(),"All parts remain connected after gravity settles")
		print("Mass ",base.assembly_root().mass," base basis ",base.global_basis)
		match id:
			0: await test_mantis(f,parts)
			1: await test_arch(f,parts)
			2: await test_basket(f,parts)
			3: check(base.global_basis.y.dot(Vector3.UP)>.99,"Sculpture still upright")
		check(system.connected_members(base).size()==parts.size(),"No joints lost during exercise")
		var SAVE := "user://shop-collection-%d.json"%id
		var saved := WorldPersistence.save(f,SAVE)
		check(saved.ok,"Checkpoint saves: "+saved.get("error",""))
		if saved.ok: check(WorldPersistence.load_candidate(SAVE).ok,"Checkpoint validates")
		for suffix in ["",".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE+suffix))
		f.queue_free()
		for i in 4: await physics_frame
	await test_exhibition()
	print("Shop collection: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))


func key(view: OemOptics, code: Key, down := true, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.pressed = down
	event.ctrl_pressed = ctrl
	event.physical_keycode = code
	view.route(event)

func specimen(f: Node, pose: Transform3D) -> InteractableObject:
	for entry: Dictionary in f.scrap_supply.catalog:
		if entry.recipe=="solid_block_130mm":
			var block: InteractableObject = f.scrap_supply.create_article(entry,f.scrap_supply.next_id,pose)
			block.lock_rotation = false
			f.fastening.sync_body_transform(block)
			return block
	return null

func test_mantis(f: Node, parts: Array[InteractableObject]) -> void:
	var vc := parts[15] as VehicleModule
	var view: OemOptics = f.optics
	var machine: Dictionary = f.machines.describe(vc)
	check(machine.wheels.size()==4 and machine.roles[&"arm"].size()==2 and machine.oem_powered,
		"Four wheels, two arms and a single powered control graph")
	var issue := view.pilot.start(vc)
	preload("res://tests/fixtures/rd030b71/engineering.gd").enter(view)
	check(issue.is_empty() and view.selected==parts[16],"Pilot enters front camera: "+issue)
	if not view.active(): return
	key(view,KEY_2,true,true)
	check(view.selected==parts[17],"Rear camera switch")
	key(view,KEY_1,true,true)
	var arm := view.pilot.arm
	for i in 2:
		var palm: Marker3D = view.pilot.arm.get_meta(&"oem_rig").datum
		var block := specimen(f,palm.global_transform.translated_local(Vector3.UP*.068))
		key(view,KEY_G)
		await physics_frame
		check(view.pilot.held==block,"Arm %d grasps real steel"%i)
		var start := block.global_position
		key(view,KEY_J)
		for frame in 7: await physics_frame
		key(view,KEY_J,false)
		check(view.pilot.held==block and block.global_position.distance_to(start)>.001,
			"Arm %d moves its held article"%i)
		key(view,KEY_G)
		check(view.pilot.held==null,"Grip release")
		block.queue_free()
		for frame in 3: await physics_frame
		key(view,KEY_TAB)
		if i==0: check(view.pilot.arm!=arm,"Independent second arm")
	var palm: Marker3D = view.pilot.arm.get_meta(&"oem_rig").datum
	var cargo := specimen(f,palm.global_transform.translated_local(Vector3.UP*.068))
	key(view,KEY_G)
	await physics_frame
	check(view.pilot.held==cargo,"Acquire cargo before driving")
	var cargo_start := cargo.global_position
	key(view,KEY_C)
	check(view.external and view.pilot.held==cargo,"Chase preserves actual grip")
	var origin := vc.global_position
	var forward: Vector3 = machine.forward
	key(view,KEY_W)
	for frame in 75: await physics_frame
	key(view,KEY_W,false)
	var distance := forward.dot(vc.global_position-origin)
	print("Mantis forward travel ",distance," total machine mass ",machine.mass_kg)
	check(distance>.10,"Powered rover drives forward")
	check(view.pilot.held==cargo and forward.dot(cargo.global_position-cargo_start)>.10,
		"Rover transports held cargo while driving")
	check(view.external and view.camera.is_position_in_frustum(vc.global_position),"Chase follows moving Mantis")
	key(view,KEY_C)
	check(not view.external and view.pilot.held==cargo,"Return onboard without dropping cargo")
	view.finish()
	cargo.queue_free()
	for frame in 30: await physics_frame

func test_arch(f: Node, parts: Array[InteractableObject]) -> void:
	var head := parts[10] as VehicleModule
	var view: OemOptics = f.optics
	var machine: Dictionary = f.machines.describe(head)
	check(machine.oem_powered and machine.available_w==400,"Power and control cross the full arch")
	var midpoint := (parts[0].global_position+parts[3].global_position)*.5
	var capsule := CapsuleShape3D.new()
	capsule.radius = .28
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY,midpoint+Vector3.UP*.96)
	query.collision_mask = 1
	check(f.get_world_3d().direct_space_state.intersect_shape(query).is_empty(),"Walk-through opening is unobstructed")
	check(view.pilot.start(head).is_empty(),"Enter powered overhead view")
	if view.active():
		view.tilt(1600)
		for frame in 40: await physics_frame
		check(view.camera.global_position.y>2.3 and head.get_node("Azimuth/Elevation").rotation.x<-.9,
			"Elevated optic tilts downward")
		view.finish()

func test_basket(f: Node, parts: Array[InteractableObject]) -> void:
	var base := parts[0]
	check(base.global_basis.y.dot(Vector3.UP)>.99,"Basket stands on floor")
	var block := specimen(f,base.global_transform.translated_local(Vector3(0,.15,0)))
	for frame in 90: await physics_frame
	check(absf(base.to_local(block.global_position).y-.0515)<.025,"Loose cargo settles in basket")
	var crane: BridgeCrane = f.overhead_crane
	var target := crane.to_local(base.global_position)
	crane.adjust_hook_steps(-22,false)
	for frame in 350:
		var dx := target.x-crane.trolley.position
		var dz := target.z-crane.bridge.position
		crane.set_controls(clampf(dx*1.4,-1,1),clampf(dz*1.4,-1,1),false)
		await physics_frame
	crane.set_controls(0,0,false)
	for frame in 120: await physics_frame
	var eye_a := parts[5]
	var eye_b := parts[8]
	var issue := crane.attach_load(eye_a,BridgeCrane.eye_marker(eye_a).global_position,
		eye_b,BridgeCrane.eye_marker(eye_b).global_position)
	check(issue.is_empty(),"Two ordinary LE-15 eyes accept bridle: "+issue)
	if not issue.is_empty(): return
	var start := base.global_position.y
	var cargo_start := block.global_position.y
	crane.adjust_hook_steps(10,false)
	for frame in 300: await physics_frame
	print("Lunchbox lift ",base.global_position.y-start," cargo ",block.global_position.y-cargo_start)
	check(crane.rigged_body()==base.assembly_root() and base.global_position.y>start+.20,"Crane physically lifts basket")
	check(block.global_position.y>cargo_start+.15 and absf(base.to_local(block.global_position).y-.0515)<.06,
		"Loose steel rides in lifted basket")
	crane.adjust_hook_steps(-10,false)
	for frame in 300: await physics_frame
	crane.detach_load()
	for frame in 80: await physics_frame


## Order the entire collection, including the original Supervisor, into
## one ordinary Hall. Reconstruct the resulting checkpoint from stock.
func test_exhibition() -> void:
	var f := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(f)
	current_scene = f
	while not f.world_ready: await physics_frame
	for frame in 12: await physics_frame
	var parts: Array[InteractableObject] = []
	f.scrap_supply.delivered.connect(func(part): parts.append(part))
	var panel: ScrapPanel = f.robotics_session.scrap_panel
	panel._tabs[3].pressed.emit()
	var ids: Array[String] = []
	var expected := [8,18,11,9,8]
	for i in 5:
		var before := parts.size()
		panel.select_stock(i+4)
		panel.dispense_button.pressed.emit()
		check(parts.size()==before+expected[i],"Exhibition order %d beside previous builds"%i)
		if parts.size()!=before+expected[i]:
			print(panel.feedback.text)
			break
		ids.append(WorldEntities.id_for(parts[before]))
		for frame in 60: await physics_frame
	check(parts.size()==54,"All 54 catalog articles coexist")
	for i in ids.size():
		check(f.fastening.connected_members(WorldEntities.resolve(f,ids[i])).size()==expected[i],
			"Exhibition has separate physical island %d"%i)
	var path := "user://shop-exhibition.json"
	var saved := WorldPersistence.save(f,path)
	check(saved.ok,"Entire exhibition checkpoint saves: "+saved.get("error",""))
	f.queue_free()
	for frame in 4: await physics_frame
	if saved.ok:
		var restored := preload("res://scenes/facility.tscn").instantiate()
		restored.pending_world = saved.data
		root.add_child(restored)
		current_scene = restored
		while not restored.world_ready: await physics_frame
		for frame in 12: await physics_frame
		for i in ids.size():
			var anchor := WorldEntities.resolve(restored,ids[i])
			check(is_instance_valid(anchor) and restored.fastening.connected_members(anchor).size()==expected[i],
				"Restored physical island %d"%i)
		restored.queue_free()
		for frame in 4: await physics_frame
	for suffix in ["",".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
