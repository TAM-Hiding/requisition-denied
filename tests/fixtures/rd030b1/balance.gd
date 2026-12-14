extends "res://tests/fixtures/rd030a/platform.gd"
## Leave one unoccupied biped on the floor while exercising a second bank.
var hall: Node

func wait_ticks(count: int) -> void:
	for i in count: await physics_frame

func run() -> void:
	hall = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(hall)
	current_scene = hall
	while not hall.world_ready: await physics_frame
	await trial()
	hall.queue_free()
	await wait_ticks(3)
	print("Independent idle support · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func trial() -> void:
	var service: RoboticsService = hall.robotics
	var first := OemPlatform.assemble(hall.scrap_supply,10)
	check(first.ok,first.error)
	if not first.ok: return
	await wait_ticks(60)
	var a: Dictionary = hall.machines.describe(first.parts[0])
	var vc: VehicleModule = a.cluster
	var cell: VehicleModule = a.batteries[0]
	var body: RigidBody3D = a.root
	check(hall.optics.pilot.start(vc).is_empty(),"Enter pilot")
	await wait_ticks(60)
	check(not service.balancing(vc),"Pilot owns the stance")
	hall.optics.finish()
	await wait_ticks(90)
	check(service.balancing(vc) and vc.global_basis.y.y>.98,"Standing exit")
	var second := OemPlatform.assemble(hall.scrap_supply,11)
	check(second.ok,second.error)
	if not second.ok: return
	await wait_ticks(90)
	var b: Dictionary = hall.machines.describe(second.parts[0])
	var heavy: VehicleModule = b.cluster
	var start := vc.global_position
	var low := 1.
	var count := 0
	var charge := cell.charge_wh
	var other_charge: float = b.batteries[0].charge_wh
	body.apply_central_impulse(Vector3.RIGHT*a.mass_kg*.18)
	for tick in 300:
		await physics_frame
		if service.balancing(vc) and service.balancing(heavy): count += 1
		low = minf(low,minf(vc.global_basis.y.y,heavy.global_basis.y.y))
	print("Powered together %d/300 · up %.4f · displacement %.4f m · %.2f W and %.2f W" % [count,low,start.distance_to(vc.global_position),(charge-cell.charge_wh)*720.,(other_charge-b.batteries[0].charge_wh)*720.])
	check(count>260 and low>.94,"Both support after a lateral bump")
	check(start.distance_to(vc.global_position)<.15 and body.linear_velocity.length()<.1,"Settle without drifting")
	check(cell.charge_wh<charge and b.batteries[0].charge_wh<other_charge,"Separate pack meters")
	var bare := body.mass
	var unloaded := vc.balance_duty
	body.mass += 60.
	await wait_ticks(90)
	print("Service support duty %.3f unloaded · %.3f with 60 kg" % [unloaded,vc.balance_duty])
	check(service.balancing(vc) and vc.balance_duty>unloaded and vc.global_basis.y.y>.96,"Load-dependent support cost")
	body.mass += 250.
	await wait_ticks(3)
	check(not service.balancing(vc),"Overload prevents active recovery")
	body.mass = bare
	await wait_ticks(10)
	check(service.balancing(vc),"Resume after unloading")
	var leg: VehicleModule = a.roles[&"leg"][0]
	var foot: InteractableObject = leg.get_meta(&"oem_rig").joints.back()
	foot.set_meta(CraneRigging.ATTACHED_META,true)
	await wait_ticks(3)
	check(not service.balancing(vc),"Rigging on any island suspends assistance")
	foot.remove_meta(CraneRigging.ATTACHED_META)
	foot.state = InteractableObject.State.MOVING
	await wait_ticks(2)
	check(not service.balancing(vc),"Supported drag suspends assistance")
	foot.state = InteractableObject.State.WORLD
	await wait_ticks(5)
	check(service.balancing(vc),"Restore after maintenance")
	var saved_charge := cell.charge_wh
	cell.charge_wh = 0.
	await wait_ticks(3)
	check(not service.balancing(vc) and service.balancing(heavy),"Depletion only stops affected machine")
	cell.charge_wh = saved_charge
	await wait_ticks(5)
	check(service.balancing(vc),"Restore after recharge")
	vc.definition.condition = "broken"
	await wait_ticks(3)
	check(not service.balancing(vc) and service.balancing(heavy),"Controller authority required")
	vc.definition.condition = "serviceable"
	await wait_ticks(5)
	check(service.balancing(vc),"Restore after authority returns")
	var bolt: InstalledFastener = hall.fastening.incident(cell)[0].bolts[0]
	check(hall.fastening.remove(bolt),"Remove pack bolt")
	await wait_ticks(3)
	check(not service.balancing(vc) and not hall.machines.describe(vc).controlled,"Split bank leaves passive brakes")
	check(service.balancing(heavy),"Other domain survives graph rebuild")
