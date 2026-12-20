extends "res://tests/fixtures/rd030b7/camera.gd"
## Project fixed chassis datums through the real camera. B.7 camera tests
## separately check collision recovery, heading retention and optical loss.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = 317
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for id in [4,1,11,14,12,15]:
		await chase(id)
	world.queue_free()
	await process_frame
	print("B.7.3 framing · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func shoulder() -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_C
	event.shift_pressed = true
	event.pressed = true
	world.optics.route(event)
	event.pressed = false
	world.optics.route(event)

func chase(id: int) -> void:
	for i in 12: await physics_frame
	var kit := OemPlatform.assemble(world.scrap_supply,id)
	check(kit.ok,"Build %d "%id + kit.error)
	if not kit.ok: return
	for i in 30: await physics_frame
	var data: Dictionary = world.machines.describe(kit.parts[0])
	var base := kit.parts[0] as Node3D
	var view: OemOptics = world.optics
	var camera := view.camera
	check(view.pilot.start(data.cluster).is_empty(),"Pilot")
	key(KEY_C)
	for i in 30: await physics_frame
	for extent in [Vector2i(1280,720),Vector2i(1280,800)]:
		root.size = extent
		for i in 6: await physics_frame
		var size := root.get_visible_rect().size
		var deck := camera.unproject_position(base.global_position)/size
		print("Chase kit ",id," at ",size," deck ",deck," range m ",camera.global_position.distance_to(view._focus))
		check(absf(deck.x-.5)<.03 and deck.y>.18 and deck.y<.75,"Centered chassis %d "%id+str(deck))
		for leg in data.roles.get(&"leg",[]):
			var datum: Marker3D = leg.get_meta(&"oem_rig").datum
			var foot := camera.unproject_position(datum.global_position)/size
			check(Rect2(.035,.035,.93,.93).has_point(foot),"Sole within frame "+str(foot))
	# Compare the same sampled machine, removing the accessory and moving
	# links only from the query. Nothing is detached from the actual body.
	var filtered := data.duplicate()
	filtered.roles = data.roles.duplicate()
	filtered.roles.erase(&"battery")
	filtered.members = data.members.filter(func(m): return not m.has_meta(&"oem_cartridge") and m not in data.batteries)
	check(view._chase_frame(filtered)==view._chase_frame(data),"Weight and link positions do not reframe")
	shoulder()
	for i in 6: await physics_frame
	check(view.external and view.shoulder_view and camera.unproject_position(base.global_position).x<root.get_visible_rect().size.x*.40,"Deliberate shoulder")
	if id==15:
		# The blocker lies off the centered boom. A sweep that ignores
		# the shoulder offset would let the lens pass through the box.
		var far := camera.global_position.distance_to(view._focus)
		var point := view._focus.lerp(camera.global_position,.72)
		var wall: Node3D = world.box(world,"ShoulderBlocker",Vector3.ONE*.18,point,null,true)
		for i in 3: await physics_frame
		var near := camera.global_position.distance_to(view._focus)
		check(near>.1 and near<far*.72,"Offset lens retracts")
		wall.queue_free()
		for i in 4: await physics_frame
		var partial := camera.global_position.distance_to(view._focus)
		check(partial>near and partial<far,"Offset lens recovers gradually")
	shoulder()
	for i in 6: await physics_frame
	check(view.external and not view.shoulder_view and absf(camera.unproject_position(base.global_position).x/root.get_visible_rect().size.x-.5)<.03,"Return to centered framing")
	key(KEY_C)
	check(not view.external and view.active(),"Return onboard")
	view.finish()
	for part in kit.parts: part.queue_free()
	for i in 4: await physics_frame
