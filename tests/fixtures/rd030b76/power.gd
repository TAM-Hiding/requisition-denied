extends "res://tests/fixtures/rd030b/skis.gd"
## Electrical test bench. The supply and debit paths are production code.
## Each constant load is scripted between physics ticks on a real assembly.
const Flat := preload("res://scripts/robotics/flat_power.gd")
const DT := 1.0 / 60.0
var station := 0

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	graph = world.fastening
	var loads := [400., 1200., 4500., 7000.]
	for index in 4:
		var recipe := VehicleCatalog.SPRINT if index==3 else "veh_battery_%d" % (index+1)
		var deck := bench()
		var cell := stock(recipe, deck.to_global(Vector3.UP*.017)) as VehicleModule
		var size: Vector3 = VehicleCatalog.by_recipe(recipe).size
		bolt(cell, deck, cell.to_global(Vector3(size.x*.5-.016,.019,0)))
		discharge(cell, loads[index])
	for index in 5:
		var cell := seat(index, bench())
		if not cell: break
		check(cell.service_class() == [1,1,2,2,3][index], "Pack class")
		discharge(cell, [400.,1200.,cell.power_w,7000.,4500.][index])
	if failures == 0:
		peak_and_contacts()
		mixed_load()
	world.queue_free()
	for tick in 4: await physics_frame
	print("B.7.6 power · %d checks · %d failures" % [checks, failures])
	quit(int(failures > 0))

func bench() -> InteractableObject:
	station += 1
	return stock("flat_plate_750mm", Vector3(station*2., 30., 0.))

func seat(index: int, deck: InteractableObject, at := Vector3.ZERO) -> VehicleModule:
	var before: float = world.machines.describe(deck).available_w
	var tray := stock(Flat.SOCKETS[index], deck.to_global(at+Vector3.UP*.009)) as VehicleModule
	var size: Vector3 = Flat.MODELS[index][1]
	bolt(tray, deck, tray.to_global(Vector3(size.x*.5+.015,.027,size.z*.5+.013)))
	var cell := stock(Flat.PACKS[index], tray.to_global(Vector3.UP*.046)) as VehicleModule
	check(world.machines.describe(deck).available_w == before, "Empty plate isolated")
	var issue: String = world.robotics.insert(tray,cell)
	check(issue.is_empty(),"Latch "+Flat.PACKS[index]+" "+issue)
	return cell if issue.is_empty() else null

func discharge(cell: VehicleModule, load_w: float) -> void:
	var bank: Dictionary = world.machines.describe(cell)
	var dt := DT if "--ticks" in OS.get_cmdline_user_args() else 1.
	var name := String(cell.get_meta(&"stock_recipe"))
	check(cell.charge_wh == cell.capacity_wh and bank.continuous_w >= load_w and cell.fastened, name+" wired and fully charged")
	var total := 0.
	var elapsed := 0.
	var seconds := cell.capacity_wh * 3600. / load_w
	var steps := ceili(seconds / dt)
	for tick in steps:
		MachinePower.draw(bank,load_w,dt)
		total += bank.power_w * dt / 3600.
		elapsed += dt
		if tick==0 or tick+1==roundi(60./dt) or tick+1==roundi(300./dt) or tick+1==steps:
			print("DISCHARGE ",name," step_s ",dt," t ",elapsed," remaining_Wh ",cell.charge_wh," W ",bank.power_w)
		if bank.power_w <= 0.: break
	check(cell.charge_wh < .00001 and absf(total-cell.capacity_wh)<.00001 and absf(elapsed-seconds)<dt+.0001,
		name+" energy, duration and final partial step")
	MachinePower.draw(bank,load_w,dt)
	check(bank.power_w < .1 and world.machines.describe(cell).available_w == 0., name+" empty cannot drive")

func peak_and_contacts() -> void:
	var plate := bench()
	var small := seat(1,plate,Vector3(-.199,0,0))
	var large := seat(2,plate,Vector3(.142,0,0))
	if not small or not large: return
	var bank: Dictionary = world.machines.describe(plate)
	check(bank.continuous_w==4900. and bank.peak_w==7000. and bank.peak_s==5., "Unequal wired bank")
	var unrelated := stock("veh_battery_2",Vector3(-3,30,0))
	bank.batteries.append(small)
	bank.batteries.append(unrelated)
	MachinePower.sample(bank,DT)
	check(bank.capacity_wh==2750. and bank.available_w==7000., "Duplicate and unrelated references cannot increase output")
	var initial := small.charge_wh
	MachinePower.draw(bank,NAN,DT)
	check(bank.power_w==0. and small.charge_wh==initial, "Non-finite demand cannot corrupt charge")
	small.peak_used_s = -1.
	check(MachinePower.limit(small,DT)==0., "Invalid burst state disables supply")
	small.peak_used_s = 0.
	MachinePower.draw(bank,4900.,1.)
	check(absf(small.charge_wh - initial + 1400./3600.)<.000001 and small.peak_used_s==0., "Continuous share does not heat")
	for tick in 300:
		MachinePower.draw(bank,9000.,DT)
		if tick in [0,149,299]:
			print("BOOST tick ",tick+1," W ",bank.power_w," Wh ",small.charge_wh+large.charge_wh," reserve ",small.peak_s-small.peak_used_s)
	check(absf(bank.power_w-7000.)<.001 and is_equal_approx(large.peak_used_s,5.),"Five seconds bounded at peak")
	MachinePower.draw(bank,9000.,DT)
	check(absf(bank.power_w-4900.)<.001,"Continuous output after boost")
	var used := small.peak_used_s
	for tick in 10: world.machines.describe(plate)
	check(small.peak_used_s==used, "No cooldown from inspection")
	MachinePower.draw(bank,0.,10.)
	check(is_equal_approx(small.peak_used_s,4.), "Ten seconds at idle restore one boost second")
	MachinePower.draw(bank,9000.,2.)
	check(absf(bank.power_w-5950.)<.001 and is_equal_approx(small.peak_used_s,5.), "Partial peak interval conserves burst budget")
	var old := small.charge_wh
	var hot := small.peak_used_s
	var tray: VehicleModule = world.robotics.latch(small).a
	check(world.robotics.withdraw(small).is_empty(), "Open contacts")
	MachinePower.draw(bank,9000.,DT)
	check(bank.power_w==0. and old==small.charge_wh, "Stale topology refuses draw")
	check(world.machines.describe(plate).available_w==3500., "Remaining pack still hot")
	check(world.robotics.insert(tray,small).is_empty() and small.peak_used_s==hot and old==small.charge_wh, "Swapping preserves thermal state")
	bank = world.machines.describe(plate)
	var original := tray.definition.condition
	tray.definition.condition = "Broken"
	MachinePower.draw(bank,9000.,DT)
	check(bank.power_w==3500. and small.charge_wh==old, "Failed receiver does not feed a cached bank")
	tray.definition.condition = original
	small.charge_wh = .001
	MachinePower.draw(bank,9000.,DT)
	check(small.charge_wh<1.e-9 and is_equal_approx(bank.power_w,3716.), "Last partial Wh bounds individual cell")
	check(world.machines.describe(plate).available_w==3500., "Healthy peer keeps working")

func mixed_load() -> void:
	var plate := bench()
	var cell := seat(0,plate,Vector3(-.220,0,.121))
	if not cell: return
	var vc := stock("veh_cluster",plate.to_global(Vector3(-.220,.017,-.086))) as VehicleModule
	bolt(vc,plate,vc.to_global(Vector3(-.108,.019,0)))
	var frame := stock("oem_frame_1",plate.to_global(Vector3(.16,.009,0))) as VehicleModule
	bolt(frame,plate,frame.to_global(Vector3(.142,.027,.103)))
	var arm := stock("oem_arm_3_right",frame.to_global(Vector3.UP*.390)) as VehicleModule
	bolt(arm,frame,arm.to_global(Vector3(.0858,.030,-.0858)))
	var bank: Dictionary = world.machines.describe(vc)
	check(arm.service_class()==3 and frame.service_class()==1 and cell.service_class()==1 and arm in bank.members and bank.controlled,
		"Class III attachment works on a Class I cradle and bank")
	check(bank.idle_w==4. and bank.rated_w==554. and arm.rated_capacity_kg==110., "Idle, load and structure are independent")
	MachinePower.sample(bank,DT,arm)
	check(bank.oem_scale==1., "Peak reserve can drive the full MA-3")
	MachinePower.draw(bank,cell.peak_w,cell.peak_s)
	MachinePower.sample(bank,DT,arm)
	check(bank.oem_demand==550. and bank.oem_w==496. and bank.oem_scale<1., "No continuous overdraw")
	check(not world.robotics.request_pose(arm,1.).is_empty() and arm.pose_goal==0., "Insufficient output vetoes full pose")
	var readout: String = world.vehicle_operation.diagnostics(arm)
	print(readout)
	check("Class III" in readout and "-54 W" in readout and "110.0 kg" in readout, "Diagnostic margin and structural rating")
