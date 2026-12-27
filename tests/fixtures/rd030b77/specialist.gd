extends "res://tests/fixtures/shop_build/collection.gd"
## Scripted workpiece delivery to open jaws. Live VC, power, pilot, wrist,
## force-limited cargo couplings and retainer graph throughout.
const Bay := preload("res://scripts/scrap/service_department.gd")
const Ability := preload("res://scripts/robotics/arm_capability.gd")
const Keys := preload("res://scripts/robotics/oem_actions.gd")
var world: Node
var supply: ScrapSupply
var view: OemOptics
var pilot: OemPilot
var stock := {}
var parts: Array

func ticks(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	supply = world.scrap_supply
	view = world.optics
	pilot = view.pilot
	await ticks(12)
	for row in supply.catalog+supply.oem_catalog+supply.equipment_catalog: stock[row.recipe] = row
	var plan := Bay.plan(supply)
	plan.resize(9)
	plan[2].entry = stock.oem_arm_pa1_left
	plan[4].entry = stock.oem_arm_ma1_right
	var kit := OemPlatform.assemble_plan(supply,plan,Bay.BOUNDS,[PI])
	check(kit.ok,"PA-1 / MA-1 shop fixture "+kit.error)
	if kit.ok:
		parts = kit.parts
		await ticks(80)
		await handle()
		await reach()
	world.queue_free()
	await process_frame
	print("Specialists · %d assertions · %d failures" % [checks,failures])
	quit(int(failures>0))

func tap(code: Key) -> void:
	key(view,code)
	key(view,code,false)

func feed(id: String,gap: float) -> InteractableObject:
	var palm: Marker3D = pilot.arm.get_meta(&"oem_rig").datum
	var item := supply.create_article(stock[id],supply.next_id,palm.global_transform.translated_local(Vector3.UP*gap))
	item.lock_rotation = false
	world.fastening.sync_body_transform(item)
	return item

func handle() -> void:
	check(pilot.start(parts[6]).is_empty() and Ability.family(pilot.arm)=="PA-1","Pilot precision jaw")
	tap(KEY_M)
	var heavy := feed("solid_block_130mm",.068)
	tap(KEY_G)
	await ticks(1)
	check(pilot.held==null and pilot.status.contains("limit"),"Reject %.2f kg · "%heavy.mass+pilot.status)
	heavy.queue_free()
	await ticks(2)
	var rod := feed("steel_rod_350mm",.036)
	tap(KEY_G)
	await ticks(10)
	var grip = pilot.grips[pilot.arm]
	check(pilot.held==rod and grip.precision and not rod.freeze and not rod.fastened,"Fine hold %.2f kg · "%rod.mass+pilot.status)
	var start := rod.global_position
	key(view,KEY_J)
	await ticks(24)
	key(view,KEY_J,false)
	print("PA · travel ",rod.global_position.distance_to(start)," m · ",grip.load_n," N")
	check(pilot.held==rod and rod.global_position.distance_to(start)>.005 and grip.limit_n<=29.44,"Load-limited jog")
	tap(KEY_G)
	rod.queue_free()
	tap(KEY_TAB)
	check(Ability.family(pilot.arm)=="MA-1","Selected magnet")
	var tool := feed("equip_tool",.03)
	tap(KEY_G)
	await ticks(1)
	check(not pilot.held and pilot.status.contains("steel"),"Reject non-stock Uni-Bolt · "+pilot.status)
	tool.queue_free()
	await ticks(2)
	var block := feed("solid_block_130mm",.068)
	tap(KEY_G)
	await ticks(12)
	check(pilot.held==block and not block.freeze and not block.fastened,"Magnet supports free %.2f kg · "%block.mass+pilot.status)
	var demand: Dictionary = world.machines.describe(parts[6])
	check(demand.oem_demand>=310. and pilot.working(),"Powered pickup")
	tap(KEY_G)
	await ticks(1)
	check(not pilot.held,"Switch off")
	block.queue_free()
	await ticks(3)
	tap(KEY_M)
	check(Keys.change(&"magnet_switch",KEY_B)=="","Bind B")
	var bar := feed("flat_bar_320mm",.031)
	tap(KEY_B)
	await ticks(7)
	check(pilot.held==bar,"Normal mode B contact · "+pilot.status)
	Keys.change(&"magnet_switch",KEY_G)
	var height := bar.global_position.y
	var charge: float = parts[8].charge_wh
	parts[8].charge_wh = 0.
	await ticks(18)
	check(not pilot.held and not pilot.control and height-bar.global_position.y>.12,"Magnetic hold releases under gravity on outage")
	parts[8].charge_wh = charge
	bar.queue_free()
	await ticks(24)

func reach() -> void:
	# Use the same fastener again on a real right-side Reach cartridge.
	var old := parts[4] as VehicleModule
	var graph: FasteningSystem = world.fastening
	var bolt := graph.between(old,parts[0]).bolts[0]
	var pose := old.global_transform
	check(graph.remove(bolt),"Unbolt MA-1")
	old.queue_free()
	await ticks(4)
	pose = parts[0].global_transform*Transform3D(Basis(Vector3.UP,Vector3.RIGHT,Vector3.FORWARD),Vector3(.25,.4712,0))
	var arm := supply.create_article(stock.oem_arm_ra1_right,supply.next_id,pose) as VehicleModule
	graph.sync_body_transform(arm)
	var error := graph.install(bolt,arm.to_global(Vector3(.0624,.026,-.0624)),-pose.basis.y,.1)
	check(error.is_empty(),"Physical Reach installation "+error)
	if error: return
	await ticks(35)
	check(pilot.start(parts[6])=="","Link restored")
	tap(KEY_TAB)
	check(pilot.arm==arm and not Ability.tool(arm),"RA-1 only, no ghost magnet or tool")
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	key(view,KEY_I)
	await ticks(34)
	check(pilot.working() and rig.extension>.12,"I drives real guide · "+pilot.readout())
	tap(KEY_M)
	key(view,KEY_I,false)
	var stroke: float = rig.extension
	await ticks(20)
	check(absf(stroke-rig.extension)<.025,"Mode change arrests travel")
	tap(KEY_M)
	key(view,KEY_I)
	await ticks(120)
	key(view,KEY_I,false)
	await ticks(12)
	print("RA · ",600.*rig.extension," mm · ",arm.rated_capacity_kg," kg")
	check(rig.extension>.95 and arm.rated_capacity_kg<4.5,"Physical extension and derating")
	var snapshot := WorldPersistence.capture(world)
	var problem: String = WorldPersistence.validate(snapshot.data) if snapshot.ok else snapshot.error
	check(problem.is_empty(),"Extended save "+problem)
	if not problem:
		var record: Dictionary = snapshot.data.entities.records[WorldEntities.id_for(arm)]
		record.oem.extension = 0.
		check(WorldPersistence.validate(snapshot.data)!="","Reject mismatched wrist record")
	tap(KEY_M)
	var heavy := feed("solid_block_130mm",.068)
	tap(KEY_G)
	await ticks(1)
	check(not pilot.held and pilot.status.contains("limit"),"Reject extended overload · "+pilot.status)
	heavy.queue_free()
	await ticks(2)
	var rod := feed("steel_rod_350mm",.036)
	tap(KEY_G)
	await ticks(8)
	check(pilot.held==rod,"Retrieve %.2f kg · "%rod.mass+pilot.status)
	tap(KEY_M)
	key(view,KEY_K)
	await ticks(48)
	key(view,KEY_K,false)
	check(pilot.held==rod and rig.extension<.85,"Retract with load · "+pilot.status)
	view.finish()
	check(not pilot.held,"Disconnect clears all live grips")
