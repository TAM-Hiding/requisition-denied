extends "res://tests/fixtures/rd030b/pilot.gd"
## Aim through the live camera on a walking machine, then measure every
## cassette on a bolted rig carrying both kinds of compact camera.
func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	view = world.optics
	await _walk(false)
	await _walk(true)
	for stage in 3:
		await _bench(stage)
	print("RD-030B.1 head pitch · %d checks, %d failures" % [checks,failures])
	world.queue_free()
	await process_frame
	quit(int(failures>0))

func _mouse(x: float,y: float,physical := false) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = Vector2(x,y)
	if physical: event.screen_relative = event.relative
	root.push_input(event)

func _walk(locked: bool) -> void:
	var kit := OemPlatform.assemble(world.scrap_supply,15)
	check(kit.ok,kit.error)
	if not kit.ok: return
	var eye: VehicleModule = kit.parts.back()
	check(eye.module_kind == &"head" and view.pilot.start(eye).is_empty(),"Pilot survey walker")
	if not view.active(): return
	check(view.steering.label()=="Locked","Default walking head")
	if not locked:
		# Reproduce B.7.4 Follow with the same viewport-scaled events.
		# Headless stretches the 60 px delta to 1,200 px (172 degrees).
		# Locked redirects held W with the view, so its forward-travel
		# test supplies the actual 60 px hardware delta instead.
		for i in 2:
			key(KEY_Z)
			key(KEY_Z,false)
		check(view.steering.label()=="Follow","Follow walking head")
	var machine: Dictionary = world.machines.describe(eye)
	var vc: VehicleModule = machine.cluster
	var forward: Vector3 = machine.forward
	var start := vc.global_position
	var shaft := eye.get_node("Azimuth/Elevation") as Node3D
	var peak := 0.
	var lowest := 0.
	var peak_yaw := 0.
	key(KEY_W)
	for tick in 100:
		if tick == 10: _mouse(60,-260,locked)
		if tick == 50:
			_mouse(0,520,locked)
			key(KEY_R)
		if tick == 58: key(KEY_R,false)
		await physics_frame
		peak_yaw = maxf(peak_yaw,view.pilot.yaw)
		var angle := shaft.rotation.x
		peak = maxf(peak,angle)
		lowest = minf(lowest,angle)
	key(KEY_W,false)
	var travel := forward.dot(vc.global_position-start)
	var turn := forward.angle_to(-vc.global_basis.z)
	print(view.steering.label()," · Walk %.3f m · turn %.3f rad · pitch %.1f to %.1f°" % [travel,turn,rad_to_deg(lowest),rad_to_deg(peak)])
	check(peak>.5 and peak<=OemOptics.PITCH+.0001 and lowest<-.5 and lowest>=-OemOptics.PITCH-.0001 and peak_yaw>.1 and turn>.02 and travel>.20,"Steer and walk while looking up and down")
	check(view.active() and vc.global_basis.y.y>.90,"Remain in command and upright")
	key(KEY_ESCAPE)
	for part in kit.parts: part.queue_free()
	for i in 3: await physics_frame

func _bench(index: int) -> void:
	var kit := VehicleReference.build(world.scrap_supply)
	check(kit.ok,kit.error)
	if not kit.ok: return
	var deck: InteractableObject = kit.plates[2]
	var supply: ScrapSupply = world.scrap_supply
	var graph: FasteningSystem = world.fastening
	var eyes: Array[VehicleModule] = []
	for id in [2+index,0,1]:
		var recipe: Dictionary = OemOptics.entries()[id]
		var x := 0. if id>1 else (-.31 if id==0 else .31)
		var pose := deck.global_transform.translated_local(Vector3(x,.009,.06))
		var part := supply.create_article(recipe,supply.next_id,pose) as VehicleModule
		graph.sync_body_transform(part)
		var pad := float(recipe.size.z)*.5-.016
		var issue := graph.install(graph.create_round(FasteningTool.GRADES[0]),part.to_global(Vector3(pad,.023,pad)),-part.global_basis.y,.12)
		check(issue.is_empty(),"Fit "+recipe.recipe+" "+issue)
		eyes.append(part)
		world.robotics.assign(part,"View %d" % eyes.size(),eyes.size(),id>1)
	var head := eyes[0]
	_measure(head)
	OemCatalog.pose(head,.4)
	var pan: Basis = head.get_node("Azimuth").basis
	var axle := head.get_node("Azimuth/Elevation") as Node3D
	var pupil := head.get_node(OemOptics.AXIS) as Node3D
	var cassette := axle.get_node("Cassette") as MeshInstance3D
	var before := head.to_local(pupil.global_position)
	check(view.pilot.start(eyes[2]).is_empty() and view.selected==head,"Pilot entry through designated head")
	if view.active():
		for sign_y: float in [1.,-1.]:
			var start := axle.rotation.x
			_mouse(0,-sign_y*1600.)
			await physics_frame
			check(absf(axle.rotation.x-start)<.1,"Slew limited")
			for i in 42: await physics_frame
			await process_frame
			var pitch := sign_y*OemOptics.PITCH
			var expected := head.global_basis*pan*Basis(Vector3.RIGHT,pitch)
			check(is_equal_approx(axle.rotation.x,pitch) and cassette.global_basis.is_equal_approx(expected),"Cassette stops at %.0f°" % rad_to_deg(pitch))
			check(head.to_local(pupil.global_position).distance_to(before)>.075,"Pupil moves with its housing")
			check(view.camera.global_transform.is_equal_approx(pupil.global_transform) and view.camera.fov==pupil.get_meta(&"vfov"),"True pupil and field")
			check(head.get_node("Azimuth").basis.is_equal_approx(pan),"Preserve pan")
		for n in [1,2]:
			view.route(press(KEY_1+n))
			_mouse(0,-1600.)
			for tick in 20: await physics_frame
			await process_frame
			check(view.selected==eyes[n] and view.status.contains(eyes[n].oem_label),"Assigned compact view %d" % n)
			check(view.camera.global_basis.is_equal_approx(eyes[n].global_basis*Basis(Vector3.RIGHT,OemOptics.PITCH)),"Pitch on compact camera")
		view.route(press(KEY_TAB))
		check(view.selected==head and is_equal_approx(axle.rotation.x,-OemOptics.PITCH),"Primary resumes physical angle")
		_mouse(0,-1000.)
		key(KEY_ESCAPE)
		check(not view.active() and view.pilot.start(head).is_empty(),"Exit and re-enter")
		for tick in 20: await physics_frame
		check(is_equal_approx(axle.rotation.x,-OemOptics.PITCH),"Drop pending motion on exit")
		view.finish()
	for part in eyes+kit.parts: part.queue_free()
	for i in 3: await physics_frame

func _measure(head: VehicleModule) -> void:
	# Every vertex stays within its radius about the X pivot at every
	# pitch. The spatial radius also bounds horizontal sweep for all pan.
	var carrier := head.get_node("Azimuth") as Node3D
	var shell := carrier.get_node("Elevation/Cassette") as MeshInstance3D
	var mesh := shell.mesh
	var vertical := 0.
	var radius := 0.
	for surface in mesh.get_surface_count():
		for point: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			vertical = maxf(vertical,Vector2(point.y,point.z).length())
			radius = maxf(radius,point.length())
	var gap := carrier.position.y*.725-vertical
	var sweep: CylinderShape3D
	for child in head.get_children():
		if child is CollisionShape3D and child.shape is CylinderShape3D:
			if sweep == null or child.shape.height>sweep.height: sweep = child.shape
	print("OH-%d · yoke gap >= %.2f mm · radial bound %.2f mm · sweep %.2f mm" % [head.stage,gap*1000.,radius*1000.,sweep.radius*1000.])
	check(gap>.001,"Objective clears the yoke crossbar")
	check(vertical<=sweep.height*.5 and radius<=sweep.radius,"Moving housing within sweep")
