extends RefCounted
## Test-only assembly from individually dispensed catalog stock. The working
## coordinates are fixture placement targets; every joint uses the live Uni-Bolt ray.
var facility: Node
var origin := Vector3.ZERO
var parts: Array[InteractableObject] = []
var bolts: Array[InstalledFastener] = []
var error := ""
var timings := []
var fastener: FasteningSystem
var stocks := {}
var groups := {}
var exercise_grip := false
var original_poses := {}

func present(part: InteractableObject) -> void:
	part.global_transform = original_poses[part]
	fastener.sync_body_transform(part)

func collect(id: String, point: Vector3, orientation := Basis.IDENTITY) -> InteractableObject:
	if not error.is_empty(): return null
	var row: Dictionary = stocks[id]
	await facility.get_tree().physics_frame
	var response: Dictionary = facility.scrap_supply.request_delivery(row.index,1,"single",row.vehicle)
	if not response.ok:
		error = id+" delivery: "+response.error
		return null
	var part: InteractableObject = response.parts[0]
	part.freeze = true
	part.lock_rotation = false
	original_poses[part] = Transform3D(orientation,origin+point)
	part.global_transform = Transform3D(orientation,origin+Vector3(0,4+parts.size(),0))
	fastener.sync_body_transform(part)
	parts.append(part)
	return part

func connect_parts(a: InteractableObject,b: InteractableObject,at: Vector3,direction := Vector3.DOWN) -> InstalledFastener:
	if not error.is_empty(): return null
	var start := Time.get_ticks_usec()
	var ray := origin+at
	var hit := fastener.probe(ray,direction,0.15)
	if hit.issue!="" or hit.a!=a or hit.b!=b:
		error = "%s / %s probe at %s: %s (%s / %s)"%[a.name,b.name,at,hit.issue,hit.get("a"),hit.get("b")]
		return null
	var bolt := fastener.create_round(FasteningTool.GRADES[1])
	error = fastener.install(bolt,ray,direction,0.15)
	timings.append(Time.get_ticks_usec()-start)
	if not error.is_empty(): return null
	bolts.append(bolt)
	return bolt

func approach(actor: OtisController, target: Vector3) -> void:
	actor.camera.look_at(target)
	actor.placement.distance = actor.camera.global_position.distance_to(target)
	for step in 50:
		if not actor.placement.is_active(): break
		actor.placement._physics_process(1.0/60.0)

func handle_battery(battery: InteractableObject) -> void:
	var actor: OtisController = facility.get_node("Otis")
	var before := actor.global_transform
	var view_before := actor.camera.transform
	actor.global_position = origin+Vector3(0,0,1.55)
	battery.global_transform = Transform3D(Basis(Vector3.RIGHT,PI),origin+Vector3(0,.43,.83))
	fastener.sync_body_transform(battery)
	actor.camera.look_at(battery.global_position-Vector3.UP*.04)
	var acquired := actor.placement.begin_world(battery)
	groups.grip = acquired
	if acquired:
		groups.active_save_blocked = not WorldPersistence.capture(facility).ok
		approach(actor,origin+Vector3(0,.44,.24))
		approach(actor,origin+Vector3(0,.72,.24))
		groups.blocked_height = battery.global_position.y-origin.y
		groups.blocked_z = battery.global_position.z-origin.z
		actor.global_position = origin+Vector3(0,0,2.0)
		if not actor.placement.is_active():
			actor.camera.look_at(battery.global_position-Vector3.UP*.04)
			groups.regripped_after_yield = actor.placement.begin_world(battery)
		approach(actor,origin+Vector3(0,.43,.95))
		if not actor.placement.is_active():
			actor.camera.look_at(battery.global_position-Vector3.UP*.04)
			groups.regripped_after_yield = actor.placement.begin_world(battery)
			if actor.placement.is_active():
				approach(actor,origin+Vector3(0,.42,1.14))
		groups.withdrawn_z = battery.global_position.z-origin.z
		actor.placement.cancel()
		groups.released = not actor.placement.is_active() and battery.collision_mask!=0
	actor.global_transform = before
	actor.camera.transform = view_before

func build(world: Node, floor_point: Vector3) -> Dictionary:
	facility = world
	fastener = world.fastening
	origin = floor_point
	for vehicle: bool in [false,true]:
		var catalog: Array = world.scrap_supply.vehicle_catalog if vehicle else world.scrap_supply.catalog
		for i in catalog.size(): stocks[catalog[i].recipe] = {"index":i,"vehicle":vehicle}
	var wheels := []
	var beams := []
	var rails := []
	var plates := []
	var eyes := []
	var across := Basis(Vector3.RIGHT,PI/2)
	var along := Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP)
	for z: float in [-0.43,0.43]:
		beams.append(await collect("flat_bar_650mm",Vector3(0,.509,z),across))
		for x: float in [-.285,.285]:
			wheels.append(await collect("veh_wheel_2_"+("left" if signf(x)==signf(z) else "right"),Vector3(x,.23,z)))
	for x: float in [-.235,.235]:
		rails.append(await collect("flat_bar_1250mm",Vector3(x,.527,0),along))
	# The third crossmember supports the central deck and ties the rails together.
	var mid := await collect("flat_bar_650mm",Vector3(0,.509,0),across)
	for z: float in [-.43,0,.43]:
		plates.append(await collect("flat_plate_750mm",Vector3(0,.545,z)))
	var battery := await collect("veh_battery_2",Vector3(0,.562,-.43))
	var seat := await collect("veh_seat",Vector3(0,.562,0))
	var cluster := await collect("veh_cluster",Vector3(.14,.562,-.43))
	for x: float in [-.292,.292]:
		eyes.append(await collect("veh_eye",Vector3(x,.562,0)))
	var spare := await collect("veh_wheel_2_left",Vector3(-.285,.23,-.43))
	if not error.is_empty(): return {"ok":false,"error":error}
	for beam in beams: present(beam)
	for wheel in wheels: present(wheel)
	for part in parts: part.freeze = false
	for i in 4:
		var p: Vector3 = wheels[i].global_position-origin
		connect_parts(beams[i/2],wheels[i],Vector3(p.x,.525,p.z))
	if bolts.size()==4:
		var old: InteractableObject = wheels[0]
		var removed: InstalledFastener = bolts[0]
		fastener.remove(removed)
		bolts.erase(removed)
		old.global_position = origin+Vector3(1.8,.23,-1.0)
		fastener.sync_body_transform(old)
		present(spare)
		wheels[0] = spare
		connect_parts(beams[0],spare,Vector3(-.285,.525,-.43))
		groups.old_wheel = WorldEntities.id_for(old)
	for rail in rails: present(rail)
	present(mid)
	groups.wheel_pairs = beams[0].assembly_root()!=beams[1].assembly_root()
	for i in 2:
		for j in 2:
			connect_parts(rails[i],beams[j],Vector3(-.235 if i==0 else .235,.543,-.43 if j==0 else .43))
		connect_parts(rails[i],mid,Vector3(-.235 if i==0 else .235,.543,0))
	if error.is_empty():
		var mid_bolts := []
		for bolt in bolts:
			if bolt.a==mid or bolt.b==mid: mid_bolts.append(bolt)
		for bolt in mid_bolts:
			fastener.remove(bolt)
			bolts.erase(bolt)
		groups.detached_member = not mid.fastened
		for i in 2: connect_parts(rails[i],mid,Vector3(-.235 if i==0 else .235,.543,0))
	for plate in plates: present(plate)
	for i in 3:
		for x: float in [-.235,.235]:
			connect_parts(plates[i],rails[0 if x<0 else 1],Vector3(x,.567,(i-1)*.43+.06))
	if error.is_empty():
		var rear_bolts := []
		for bolt in bolts:
			if bolt.a==plates[2] or bolt.b==plates[2]: rear_bolts.append(bolt)
		for bolt in rear_bolts:
			fastener.remove(bolt)
			bolts.erase(bolt)
		groups.detached_deck = not plates[2].fastened
		for i in 2: connect_parts(plates[2],rails[i],Vector3(-.235 if i==0 else .235,.567,.49))
	present(battery)
	var top := connect_parts(battery,plates[0],Vector3(-.184,.58,-.43))
	if top:
		fastener.remove(top)
		bolts.erase(top)
		if exercise_grip: handle_battery(battery)
		# Upside-down battery hangs below rear deck, clear of both side rails
		# and offset from the transverse member.
		battery.global_transform = Transform3D(Basis(Vector3.RIGHT,PI),origin+Vector3(0,.528,.233))
		fastener.sync_body_transform(battery)
		connect_parts(battery,plates[2],Vector3(-.181,.509,.259),Vector3.UP)
	present(seat)
	present(cluster)
	for eye in eyes: present(eye)
	connect_parts(seat,plates[1],Vector3(-.175,.58,-.158))
	connect_parts(cluster,plates[0],Vector3(.248,.58,-.392))
	for i in 2: connect_parts(eyes[i],plates[1],Vector3((-.292 if i==0 else .292)+.055,.58,-.033))
	return {"ok":error.is_empty(),"error":error,"parts":parts,"bolts":bolts,"frame":rails+beams+[mid],"plates":plates,"wheels":wheels,"eyes":eyes,"seat":seat,"cluster":cluster,"batteries":[battery],"groups":groups,"install_usec":timings}
