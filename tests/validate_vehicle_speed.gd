extends "res://tests/validate_vehicle_drive.gd"
## Long clear test slab, measured Jolt velocities, genuine bolted reference.
## --baseline measures the previous revision with unchanged acceptance limits elsewhere.
const TRACK_OFFSET := Vector3(150,0,0)
const HZ := 60.0
var baseline := false

func run() -> void:
	baseline = "--baseline" in OS.get_cmdline_user_args()
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 22
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	drive = facility.vehicle_drive
	reference = VehicleReference.build(facility.scrap_supply)
	check(reference.ok,"Real reference assembled on delivery pad")
	if reference.ok:
		cluster = reference.cluster
		chassis = drive.configuration(cluster).root
		await frames(70)
		home = chassis.global_transform
		var slab := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(180,0.4,180)
		collision.shape = box
		slab.add_child(collision)
		facility.add_child(slab)
		slab.global_position = Vector3(home.origin.x,-0.2,home.origin.z) + TRACK_OFFSET
		await frames(2)
		await trials()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--metrics="):
			var file := FileAccess.open(arg.trim_prefix("--metrics="), FileAccess.WRITE)
			file.store_string(JSON.stringify(metrics,"  ")+"\n")
	facility.queue_free()
	await frames(3)
	print("RD-022C speed: %d checks, %d failures" % [checks,failures])
	quit(int(failures > 0))

func trials() -> void:
	await reset(TRACK_OFFSET)
	var dry := await sample_run("unoccupied",Vector2.DOWN,0,660)
	await sample_stop("unoccupied_top_stop")
	var rider_mass: float = facility.get_node("Otis").supporting_load_kg()
	drive.set_operator(reference.seat,rider_mass)
	await reset(TRACK_OFFSET)
	var normal := await sample_run("seated_forward",Vector2.DOWN,0,900)
	await sample_stop("seated_top_stop")
	for axis: Array in [["seated_reverse",Vector2.UP],["seated_strafe",Vector2.RIGHT]]:
		await reset(TRACK_OFFSET)
		var row := await sample_run(axis[0],axis[1],0,660)
		check(row.mean_last_second_mps > normal.mean_last_second_mps*0.91,"Comparable settled axis speed "+axis[0])
	await reset(TRACK_OFFSET)
	var spin := await sample_run("seated_yaw",Vector2.ZERO,1,180)
	await reset(TRACK_OFFSET)
	var turn := await sample_run("seated_precision_yaw",Vector2.ZERO,0.25,180)
	check(turn.final_yaw_rate_radps > spin.final_yaw_rate_radps*0.19 and turn.final_yaw_rate_radps < spin.final_yaw_rate_radps*0.31,"Fine yaw response")
	await reset(TRACK_OFFSET)
	await sample_run("seated_combined",Vector2(0.65,0.55),0.45,180)
	await reset(TRACK_OFFSET)
	var fine := await sample_run("seated_quarter_command",Vector2.DOWN*0.25,0,300)
	var up := await sample_run("fine_to_full",Vector2.DOWN,0,180)
	var down := await sample_run("full_to_fine",Vector2.DOWN*0.25,0,360)
	check(up.end_mps>fine.end_mps+0.35 and down.end_mps<up.end_mps-0.30 and maxf(up.peak_delta_mps,down.peak_delta_mps)<0.09,"Both command transitions accelerate through patch forces")
	await reset(TRACK_OFFSET)
	await approach_then_stop("seated_matched_stop")
	await approach_then_stop("seated_1p8_stop",1.8)
	var rear: InteractableObject = reference.plates[2]
	var cargo := new_module("veh_battery_2",rear,REAR_PACK_OFFSET)
	await frames(65)
	var relative := rear.to_local(cargo.global_position)
	await approach_then_stop("cargo_matched_stop")
	metrics.cargo_matched_stop.cargo_kg = cargo.mass
	metrics.cargo_matched_stop.cargo_drift_m = relative.distance_to(rear.to_local(cargo.global_position))
	check(not cargo.fastened and metrics.cargo_matched_stop.cargo_drift_m<0.2,"Loose Stage II cargo remains on the physical rear deck")
	await approach_then_stop("cargo_1p8_stop",1.8)
	var loaded := await sample_run("cargo_cruise",Vector2.DOWN,0,900)
	await sample_stop("cargo_top_stop")
	metrics.cargo_top_stop.cargo_drift_m = relative.distance_to(rear.to_local(cargo.global_position))
	check(loaded.mean_last_second_mps < normal.mean_last_second_mps and metrics.cargo_top_stop.cargo_drift_m<0.20,
		"Loose cargo stays aboard during a full-power run and service stop")
	var anchor := bolt_at(cargo,Vector3(0.17,0.025,0.085),cargo,rear)
	if anchor != null:
		cargo.charge_wh = 0.0
		await frames(60)
		await approach_then_stop("secured_matched_stop")
		metrics.secured_matched_stop.cargo_kg = cargo.mass
		metrics.secured_matched_stop.supply_w = drive.configuration(cluster).available_w
		var dry_stop: Dictionary = metrics.seated_matched_stop
		var secured: Dictionary = metrics.secured_matched_stop
		check(secured.distance_m/pow(secured.entry_mps,2) > 1.035*dry_stop.distance_m/pow(dry_stop.entry_mps,2),
			"Bolted inert cargo increases matched-speed braking distance")
	await stage_two(rider_mass)
	await independent_chassis(rider_mass)
	if not baseline:
		check(normal.mean_last_second_mps>=3.05 and normal.mean_last_second_mps<=3.38 and dry.mean_last_second_mps>=3.4,"Actual Stage I normal speed on clear level ground")
		check(fine.mean_last_second_mps>=1.28 and fine.mean_last_second_mps<=VehicleDrive.MAX_SPEED*0.25,"Precision approaches quarter-speed through contact forces")
		check(absf(metrics.cargo_matched_stop.entry_mps-metrics.seated_matched_stop.entry_mps)<0.025,
			"Loose cargo and unladen braking runs share the approach speed")
		check(metrics.cargo_matched_stop.launch_seconds>metrics.seated_matched_stop.launch_seconds,"Physical cargo increases launch time")
		check(normal.limited_ticks>0 and normal.peak_w<=VehicleCatalog.BATTERY_W[0]+0.01,"A single seated cart draws finite catalog power")

# Keep the mounting faces flush on a longer wheel. The reference fabrication
# path still drills and installs every production joint.
class LargerWheelJig extends VehicleReference:
	func make_part(recipe: String, offset: Vector3, orientation := Basis.IDENTITY) -> InteractableObject:
		if recipe.begins_with("veh_wheel_1"):
			recipe = recipe.replace("veh_wheel_1","veh_wheel_2")
			offset.y -= 0.06
		return super.make_part(recipe,offset+Vector3.UP*0.12,orientation)

	func drill(first: InteractableObject, second: InteractableObject, origin: Vector3) -> void:
		super.drill(first,second,origin+Vector3.UP*0.12)

func stage_two(rider_mass: float) -> void:
	drive.set_operator(null,0)
	var second := LargerWheelJig.new().assemble(facility.scrap_supply)
	check(second.ok,"Stage II wheel mounting jig: "+second.error)
	if not second.ok:
		return
	cluster = second.cluster
	chassis = drive.configuration(cluster).root
	await frames(65)
	home = chassis.global_transform
	var offset := TRACK_OFFSET+Vector3.RIGHT*9
	drive.set_operator(second.seat,rider_mass)
	await reset(offset)
	var first := await sample_run("stage_ii_wheels_stage_i_cell",Vector2.DOWN,0,540)
	await reset(offset)
	var rear: InteractableObject = second.plates[2]
	var extra := new_module("veh_battery_2",rear,Vector3(0,0.023,0))
	var bore := Vector3(0.17,0.025,0.085)
	if not baseline:
		# The bore is over clear deck, but the front rim already intersects
		# the OS-1 seat on a different member of this same chassis.
		var system: FasteningSystem = facility.fastening
		var pose := extra.global_transform
		var round := system.create_round(FasteningTool.GRADES[1])
		var blocked := system.install(round,extra.to_global(bore),-extra.global_basis.y,0.15)
		check(blocked.begins_with("SEATING BLOCKED") and not extra.fastened
			and round.state==InstalledFastener.State.RECOVERED and extra.global_transform.is_equal_approx(pose),
			"Stage II battery seating rejects an intersecting seat flange without moving the pack")
	extra.global_transform = rear.global_transform.translated_local(REAR_PACK_OFFSET)
	facility.fastening.sync_body_transform(extra)
	if bolt_at(extra,bore,extra,rear)==null:
		return
	await frames(50)
	var strong := await sample_run("stage_ii_wheels_dual_cells",Vector2.DOWN,0,540)
	await sample_stop("stage_ii_dual_top_stop")
	check(strong.mean_last_second_mps > VehicleDrive.MAX_SPEED*0.93,"Better-powered build approaches the 5.70 m/s setpoint")
	check(strong.first_second_accel_mps2>first.first_second_accel_mps2*1.15 and strong.peak_w>first.peak_w*1.25,
		"Higher-rated dual-pack physical assembly accelerates faster than the same wheels on the small pack")

func independent_chassis(rider_mass: float) -> void:
	drive.set_operator(null,0)
	var hall: Node3D = facility.get_node("EngineeringTestHall")
	var custom: Dictionary = await preload("res://tests/fixtures/rd022b/custom_vehicle.gd").new().build(
		facility,hall.to_global(Vector3(2,0.015,6)))
	check(custom.ok,"Individually dispensed and bolted custom vehicle "+str(custom.error))
	if not custom.ok: return
	cluster = custom.cluster
	chassis = drive.configuration(cluster).root
	await frames(60)
	home = chassis.global_transform
	drive.set_operator(custom.seat,rider_mass)
	await reset(TRACK_OFFSET+Vector3.RIGHT*17)
	var row := await sample_run("custom_occupied",Vector2.DOWN,0,900)
	await sample_stop("custom_stop")
	if not baseline:
		check(row.mean_last_second_mps>4.9 and row.peak_w<=1200.01,"Custom Stage II cart reaches speed within its pack rating")

func approach_then_stop(label: String, entry_mps := 0.80) -> void:
	var ticks := 0
	while chassis.linear_velocity.slide(Vector3.UP).length()<entry_mps and ticks<600:
		drive.command(cluster,Vector2.DOWN,0)
		await physics_frame
		ticks+=1
	if not baseline:
		check(ticks<600,"Reached matched entry speed "+label)
	await sample_stop(label)
	metrics[label].reached_requested_speed = ticks<600
	metrics[label].launch_seconds=ticks/HZ

func sample_stop(label: String) -> void:
	var start := center_of(chassis)
	var initial := chassis.linear_velocity.slide(Vector3.UP).length()
	var ticks := 0
	while chassis.linear_velocity.slide(Vector3.UP).length()>0.05 and ticks<720:
		drive.command(cluster,Vector2.ZERO,0,true)
		await physics_frame
		ticks+=1
	metrics[label]={"entry_mps":initial,"distance_m":start.distance_to(center_of(chassis)),"seconds":ticks/HZ}
	check(ticks<720 and start.distance_to(center_of(chassis))>0.15,"Finite controlled braking "+label)

func sample_run(label: String, axes: Vector2, yaw: float, count: int) -> Dictionary:
	var start := center_of(chassis)
	var initial := chassis.linear_velocity.slide(Vector3.UP)
	var previous := initial
	var peak_step := 0.0
	var tail := 0.0
	var watts := 0.0
	var limited := 0
	var start_wh:=cluster_charge()
	var meter_wh:=0.0
	var one_second := 0.0
	for i in count:
		drive.command(cluster,axes,yaw)
		await physics_frame
		var velocity:=chassis.linear_velocity.slide(Vector3.UP)
		peak_step=maxf(peak_step,velocity.distance_to(previous))
		previous=velocity
		if i==59:
			one_second=velocity.length()-initial.length()
		if i>=count-60:
			tail+=velocity.length()/60.0
		var cfg:=drive.configuration(cluster)
		watts=maxf(watts,cfg.power_w)
		meter_wh+=float(cfg.power_w)/(HZ*3600.0)
		limited+=int(cfg.power_limited)
	var row := {"seconds":count/HZ,"mass_kg":chassis.mass,"distance_m":center_of(chassis).distance_to(start),
		"end_mps":previous.length(),"first_second_accel_mps2":one_second,"mean_last_second_mps":tail,
		"final_yaw_rate_radps":absf(chassis.angular_velocity.y),"peak_delta_mps":peak_step,
		"peak_w":watts,"limited_ticks":limited,"last_w":drive.configuration(cluster).power_w,
		"consumed_wh":start_wh-cluster_charge(),"meter_wh":meter_wh}
	metrics[label]=row
	check(absf(row.consumed_wh-meter_wh)<0.00001,"Per-tick Wh integration "+label)
	return row
