extends "res://tests/fixtures/rd030b71/carrier.gd"
const Bay := preload("res://scripts/scrap/walking_bay.gd")
var ids: Array[String] = []
var leg_id: String
var serial: int

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 15: await physics_frame
	var order := Bay.new().order(world.scrap_supply)
	check(order.ok,order.error)
	if order.ok:
		parts.assign(order.parts)
		for item in parts: ids.append(WorldEntities.id_for(item))
		await play()
	world.queue_free()
	await process_frame
	if not saved.is_empty(): await restore()
	print("B.7.3 Continue · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func play() -> void:
	for i in 65: await physics_frame
	var pilot: OemPilot = world.optics.pilot
	var machine: Dictionary = world.machines.describe(parts[0])
	check(pilot.start(machine.cluster).is_empty(),"Pilot N")
	if not pilot.control: return
	serial = parts[Bay.GUN].rounds.back().id
	tap(KEY_M)
	tap(KEY_P)
	check(is_instance_valid(pilot._leg),"Select leg with P")
	if not pilot._leg: return
	leg_id = WorldEntities.id_for(pilot._leg)
	press(KEY_9,true)
	for i in 6: await physics_frame
	press(KEY_9,false)
	for i in 6: await physics_frame
	var rig: Dictionary = pilot._leg.get_meta(&"oem_rig")
	check(rig.has("leg_angles") and rig.leg_angles.y< -1.,"Yaw via manual jog")
	var snapshot := WorldPersistence.capture(world)
	var issue := WorldPersistence.validate(snapshot.data) if snapshot.ok else String(snapshot.error)
	check(issue.is_empty(),"Capture walking bay "+issue)
	if issue: return
	saved = JSON.parse_string(JSON.stringify(snapshot.data,"",false,true))
	var malformed := saved.duplicate(true)
	malformed.entities.records[leg_id].oem.leg_angles = [0,180,0]
	check(not WorldPersistence.validate(malformed).is_empty(),"Reject out-of-stop yaw")
	malformed.entities.records[leg_id].oem.leg_angles = [0,0]
	check(not WorldPersistence.validate(malformed).is_empty(),"Reject incomplete triplet")
	tap(KEY_ESCAPE)

func restore() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.pending_world = saved
	root.add_child(world)
	current_scene = world
	var issue: String = await world.world_restored
	check(issue.is_empty(),"Restore N "+issue)
	if issue.is_empty():
		check(not world.optics.active(),"No stale pilot")
		for id in ids:
			var item := WorldEntities.resolve(world,id)
			check(is_instance_valid(item),"Recovered "+id)
			if item and item.has_meta(&"oem_rig"):
				check(item.fastened,"Installed "+id)
				for link in item.get_meta(&"oem_rig").joints:
					check(saved.entities.records.has(WorldEntities.id_for(link)),"Same pivot identity")
		for i in [Bay.BRACKET,Bay.PANEL]:
			check(WorldEntities.resolve(world,ids[i]).has_node("BayMarks"),"Restored mark")
		var gun := WorldEntities.resolve(world,ids[Bay.GUN]) as FasteningTool
		check(gun.rounds.back().id==serial,"Saved magazine")
		var leg := WorldEntities.resolve(world,leg_id) as VehicleModule
		check(leg.get_meta(&"oem_rig").has("leg_angles"),"Restored multi-axis joint")
		for i in 60: await physics_frame
		check(world.optics.pilot.start(world.machines.describe(leg).cluster).is_empty(),"Pilot restored walker")
		tap(KEY_ESCAPE)
	world.queue_free()
	await process_frame
