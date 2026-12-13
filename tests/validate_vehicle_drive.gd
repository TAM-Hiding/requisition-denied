extends SceneTree
# The Stage II battery flange needs 2.75 mm beyond the middle seat's
# footprint. Place it 10 mm aft of the rear plate center for 7.25 mm clearance.
const REAR_PACK_OFFSET := Vector3(0,0.023,0.010)

## Production bolt graph, tire contacts, moving support, cargo, power and fault tests.
var facility: Node3D
var drive: VehicleDrive
var reference: Dictionary
var cluster: VehicleModule
var chassis: RigidBody3D
var home: Transform3D
var checks := 0
var failures := 0
var metrics := {}

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	drive = facility.vehicle_drive
	reference = VehicleReference.build(facility.scrap_supply)
	check(reference.ok,"Real catalog stock and Uni-Bolt reference: "+reference.error)
	if reference.ok:
		cluster = reference.cluster
		chassis = drive.configuration(cluster).root
		await frames(80)
		home = chassis.global_transform
		await movement()
		await loads()
		await contacts()
		await modules_and_cargo()
		await changes()
	for path in OS.get_cmdline_user_args():
		if path.begins_with("--metrics="):
			var file := FileAccess.open(path.trim_prefix("--metrics="),FileAccess.WRITE)
			file.store_string(JSON.stringify(metrics,"  ")+"\n")
	facility.queue_free()
	await frames(4)
	print("RD-022 vehicle drive: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func reset(offset := Vector3.ZERO, yaw := 0.0) -> void:
	drive.clear_command(cluster)
	var pose := Transform3D(Basis(Vector3.UP,yaw)*home.basis,home.origin+offset)
	stage(chassis,pose)
	await frames(50)

func stage(body: RigidBody3D, pose: Transform3D) -> void:
	body.global_transform = pose
	body.sleeping = false
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	PhysicsServer3D.body_set_state(body.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,pose)
	PhysicsServer3D.body_set_state(body.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,Vector3.ZERO)
	PhysicsServer3D.body_set_state(body.get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,Vector3.ZERO)

func travel(label: String, translation: Vector2, yaw: float, count := 100, brake := false) -> Dictionary:
	var start := center_of(chassis)
	var orientation := cluster.global_basis.orthonormalized()
	var start_charge := cluster_charge()
	var old_v := chassis.linear_velocity
	var peak_accel := 0.0
	var peak_power := 0.0
	var peak_force := 0.0
	var budget := 0.0
	var slip := 0.0
	for i in count:
		drive.command(cluster,translation,yaw,brake,"test")
		await physics_frame
		var d := drive.configuration(cluster)
		peak_accel = maxf(peak_accel,(chassis.linear_velocity-old_v).slide(Vector3.UP).length()*60.0)
		peak_power = maxf(peak_power,d.power_w)
		peak_force = maxf(peak_force,d.applied_n)
		budget += float(d.power_w)/(60.0*3600.0)
		slip = maxf(slip,d.slip)
		old_v = chassis.linear_velocity
	var displacement := orientation.inverse()*(center_of(chassis)-start)
	var difference := -orientation.z
	var heading := -cluster.global_basis.z
	var row := {"x_m":displacement.x,"forward_m":-displacement.z,"yaw_deg":-rad_to_deg(difference.signed_angle_to(heading,Vector3.UP)),
		"speed_mps":chassis.linear_velocity.length(),"peak_accel_mps2":peak_accel,"peak_w":peak_power,"peak_force_n":peak_force,
		"consumed_wh":start_charge-cluster_charge(),"meter_wh":budget,"slip":slip}
	metrics[label] = row
	return row

func center_of(body: RigidBody3D) -> Vector3:
	return body.to_global(PhysicsServer3D.body_get_direct_state(body.get_rid()).center_of_mass_local)

func cluster_charge() -> float:
	var total := 0.0
	for b: VehicleModule in drive.configuration(cluster).batteries:
		total += b.charge_wh
	return total

func movement() -> void:
	var cfg := drive.configuration(cluster)
	check(cfg.wheels.size()==4 and cfg.grounded==4 and cfg.batteries.size()==1 and cfg.seats.size()==1
		and cfg.status=="READY" and cfg.mass_kg>100,"Connected installed components and live tire supports")
	for axis: Array in [["forward",Vector2.DOWN,0.0],["reverse",Vector2.UP,0.0],["right",Vector2.RIGHT,0.0],
			["left",Vector2.LEFT,0.0],["clockwise",Vector2.ZERO,1.0],["counterclockwise",Vector2.ZERO,-1.0]]:
		await reset()
		var row := await travel(axis[0],axis[1],axis[2])
		if axis[2] != 0.0:
			check(row.yaw_deg*axis[2] > 25.0 and Vector2(row.x_m,row.forward_m).length()<0.30,"Yaw at actual contact arms "+axis[0])
		else:
			var vector := Vector2(row.x_m,row.forward_m)
			check(vector.dot(axis[1])>0.14 and absf(vector.cross(axis[1]))<0.18,"Controller-relative movement "+axis[0])
			check(row.peak_accel_mps2>0.1 and row.peak_accel_mps2<4.0,"Bounded physical acceleration "+axis[0])
		check(row.peak_w<=VehicleCatalog.BATTERY_W[0]+0.01 and row.consumed_wh>0.0 and absf(row.consumed_wh-row.meter_wh)<0.0005,"Battery power envelope and energy integration "+axis[0])
	await reset(Vector3.ZERO,0.70)
	var combined := await travel("combined",Vector2(0.3,0.5),0.4)
	check(combined.yaw_deg>6.0 and Vector2(combined.x_m,combined.forward_m).length()>0.14,"Rotated cluster combines turning and translation")
	var braking := await travel("braking",Vector2.ZERO,0.0,100,true)
	check(braking.speed_mps<0.035 and braking.peak_accel_mps2<9.0,"Finite contact braking settles the chassis")

func loads() -> void:
	await reset()
	var light := await travel("unoccupied_early",Vector2.DOWN,0.0,16)
	await reset()
	var dry_mass := chassis.mass
	drive.set_operator(reference.seat,88.0)
	await frames(30)
	var loaded := await travel("occupied_early",Vector2.DOWN,0.0,16)
	check(is_equal_approx(chassis.mass,dry_mass+88) and loaded.speed_mps<light.speed_mps*0.90,
		"Equal propulsion accelerates the occupied physical chassis more slowly")
	var lifted := LiftMassProperties.new().resolve(cluster)
	check(lifted.is_liftable() and is_equal_approx(lifted.mass_kg,chassis.mass),"Crane mass snapshot counts operator ballast once")
	drive.set_operator(reference.seat,0.0)
	check(is_equal_approx(chassis.mass,dry_mass),"Dismount removes one rider mass exactly")
	await reset()
	var pack := reference.batteries[0] as VehicleModule
	pack.charge_wh = 0.0005
	var almost_empty := await travel("depletion",Vector2.DOWN,0.0,20)
	check(pack.charge_wh<=0.0000001 and almost_empty.consumed_wh<=0.000501 and drive.configuration(cluster).status=="BATTERY DEPLETED",
		"Final fraction of a Wh cannot create extra work")
	var powerless := await travel("depleted",Vector2.DOWN,0.0,25)
	check(powerless.peak_force_n==0,"Depleted vehicle remains an ordinary rolling body")
	pack.charge_wh=pack.capacity_wh

func contacts() -> void:
	await reset()
	var elevated := home
	elevated.origin += Vector3.UP*1.5
	stage(chassis,elevated)
	await frames(2)
	var airborne := await travel("airborne",Vector2.RIGHT,0.0,9)
	check(drive.configuration(cluster).grounded==0 and airborne.peak_force_n==0 and absf(airborne.x_m)<0.002,"Suspended wheels cannot push through air")
	await reset()
	var material := PhysicsMaterial.new()
	material.friction=0.012
	var slick := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=Vector3(3,0.16,3)
	collider.shape=shape
	slick.add_child(collider)
	slick.physics_material_override=material
	facility.add_child(slick)
	slick.global_position = Vector3(home.origin.x,0.16,home.origin.z)
	await reset(Vector3.UP*0.24)
	var ice := await travel("low_grip",Vector2.DOWN,0.0,80)
	check(ice.slip>0.75 and ice.forward_m < metrics.forward.forward_m*0.45,"Low friction caps patch force and permits slip")
	slick.queue_free()
	await frames(2)
	await reset()
	var wall := StaticBody3D.new()
	var block := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size=Vector3(2.6,1.2,0.12)
	block.shape=box
	wall.add_child(block)
	facility.add_child(wall)
	wall.global_position=home.origin+Vector3(0,0.45,-1.05)
	var blocked := await travel("obstruction",Vector2.DOWN,0.0,210)
	check(absf(wall.to_local(cluster.global_position).z)>0.06 and center_of(chassis).z>wall.global_position.z+0.30 and blocked.speed_mps<0.09,"Jolt blocks a powered collision without teleporting through the wall")
	wall.queue_free()
	await frames(2)

func changes() -> void:
	await reset(Vector3(0,0,-2.4))
	var second := VehicleReference.build(facility.scrap_supply)
	check(second.ok,"Second independently assembled vehicle "+second.error)
	if not second.ok:
		return
	var cluster_b: VehicleModule = second.cluster
	var other := drive.configuration(cluster_b).root as RigidBody3D
	await frames(50)
	var start_a:=chassis.global_position
	var start_b:=other.global_position
	for i in 75:
		drive.command(cluster,Vector2.RIGHT,0)
		drive.command(cluster_b,Vector2.LEFT,0)
		await physics_frame
	check(chassis.global_position.x>start_a.x+0.12 and other.global_position.x<start_b.x-0.12,
		"Two independently powered controllers generate opposing movements simultaneously")
	var system: FasteningSystem=facility.fastening
	var cell: VehicleModule=second.batteries[0]
	var installed: InstalledFastener = system.incident(cell)[0].bolts[0]
	check(system.remove(installed),"Remove real battery fastening")
	await frames(5)
	check(drive.configuration(cluster_b).status=="NO POWER SOURCE" and drive.configuration(cell).cluster==null,"Loose battery resting at former mount supplies no power")
	# Ordinary local stock can begin rotation-locked. Recognition frees this
	# root while rolling, and persistence retains the preassembly setting.
	chassis.lock_rotation = true
	drive.refresh()
	check(not chassis.lock_rotation and drive.saved_rotation_locked(chassis),"Rolling stock can turn while its prior lock remains saveable")
	var captured := WorldEntities.capture(facility)
	var record: Dictionary = captured.get("records",{}).get(WorldEntities.id_for(chassis),{})
	check(record.get("rotation_locked",false),"Actual world entity capture retains the naturally locked preassembly state")
	var wheel := reference.wheels[0] as VehicleModule
	var count: int = drive.configuration(cluster).wheels.size()
	var connection := system.incident(wheel)[0]
	system.apply_structural_load(wheel,wheel.global_position,Vector3.UP*1e8)
	await frames(3)
	check(not system.connections.has(connection) and drive.configuration(cluster).wheels.size()==count-1,
		"Real sheared wheel connection invalidates only the changed island")
	for remaining: VehicleModule in drive.configuration(cluster).wheels.duplicate():
		system.remove(system.incident(remaining)[0].bolts[0])
	await frames(2)
	check(drive.configuration(cluster).status=="NO DRIVE MODULES" and chassis.lock_rotation,
		"Removing every powered wheel reports a missing drive and returns the original stock lock")


func new_module(recipe: String, part: InteractableObject, local: Vector3, basis := Basis.IDENTITY) -> VehicleModule:
	var supply: ScrapSupply = facility.scrap_supply
	var result := supply.create_article(VehicleCatalog.by_recipe(recipe),supply.next_id,
		part.global_transform*Transform3D(basis,local)) as VehicleModule
	facility.fastening.sync_body_transform(result)
	return result

func bolt_at(part: InteractableObject, local: Vector3, expected: PhysicsBody3D, backing: PhysicsBody3D) -> InstalledFastener:
	var system: FasteningSystem = facility.fastening
	var start := part.to_global(local)
	var down := -part.global_basis.y
	var target := system.probe(start,down,0.15)
	if target.issue!="" or target.get("a")!=expected or target.get("b")!=backing:
		check(false,"Real bolt crossed intended faces: "+str(target.issue))
		return null
	var bolt := system.create_round(FasteningTool.GRADES[1])
	var issue := system.install(bolt,start,down,0.15)
	check(issue=="","Uni-Bolt installation: "+issue)
	return bolt if issue=="" else null

func modules_and_cargo() -> void:
	await reset()
	var rear: InteractableObject = reference.plates[2]
	var fresh:=new_module("veh_battery_2",rear,REAR_PACK_OFFSET)
	await frames(70)
	var cfg := drive.configuration(cluster)
	check(cfg.batteries.size()==1 and fresh.storage_owner==null and not fresh.fastened,
		"An actual loose 24 kg battery rides on the rear deck without an electrical link")
	var loads: Array = cfg.wheel_loads.values()
	var rear_offset := rear.to_local(fresh.global_position)
	var cargo := await travel("loose_cargo_early",Vector2.DOWN,0.0,16)
	cargo.cargo_kg=fresh.mass
	cargo.start_wheel_loads_n=loads
	cargo.relative_drift_m=rear.to_local(fresh.global_position).distance_to(rear_offset)
	check(cargo.speed_mps<metrics.unoccupied_early.speed_mps*0.96 and cargo.relative_drift_m<0.07
		and float(loads.max())-float(loads.min())>30.0,"Loose physical cargo changes inertia and wheel loading while remaining aboard")
	await travel("cargo_stop",Vector2.ZERO,0,90,true)
	var pack_a: VehicleModule=reference.batteries[0]
	var second_bolt:=bolt_at(fresh,Vector3(0.17,0.025,0.085),fresh,rear)
	if second_bolt==null:
		fresh.queue_free()
		await frames(3)
		return
	await frames(25)
	var wa:=pack_a.charge_wh
	var wb:=fresh.charge_wh
	var combined:=await travel("two_packs",Vector2.DOWN,0,45)
	var da:=wa-pack_a.charge_wh
	var db:=wb-fresh.charge_wh
	combined.small_pack_wh=da
	combined.medium_pack_wh=db
	check(drive.configuration(cluster).batteries.size()==2 and combined.peak_w>pack_a.power_w and absf(db/da-fresh.power_w/pack_a.power_w)<0.02,
		"Stage I and II sources deliver a shared load in their rated discharge ratio")
	check(facility.fastening.remove(second_bolt),"Source can be removed under load")
	fresh.queue_free()
	await frames(3)
	await reset()
	var conflict:=new_module("veh_cluster",rear,Vector3(0,0.017,0))
	var dupe:=bolt_at(conflict,Vector3(0.108,0.028,0.059),conflict,rear)
	if dupe:
		await frames(3)
		var bad:=await travel("conflict",Vector2.RIGHT,0,12)
		check(drive.configuration(cluster).status=="CONFLICTING CONTROL CLUSTERS" and bad.peak_force_n==0,
			"Two real installed controllers reject requests from both sides")
		facility.fastening.remove(dupe)
	conflict.queue_free()
	await frames(5)
	check(drive.configuration(cluster).cluster==cluster,"Removing the duplicate recovers original controller")
	# Move one actual wheel along the rear plate and refasten it. The other
	# three wheel locations and their materials are unchanged.
	var shifted := reference.wheels[2] as VehicleModule
	var group: FastenerConnection = facility.fastening.incident(shifted)[0]
	var plate := group.other(shifted) as InteractableObject
	var old_local := plate.to_local(shifted.global_position)
	facility.fastening.remove(group.bolts[0])
	var new_local:=old_local+Vector3(0.11,0,0.045)
	var new_pose:=plate.global_transform*Transform3D(Basis.IDENTITY,new_local)
	stage(shifted,new_pose)
	facility.fastening.sync_body_transform(shifted)
	var new_hole:=Vector3(new_local.x,0.024,new_local.z+0.058)
	var new_bolt:=bolt_at(plate,new_hole,plate,shifted)
	if new_bolt:
		await frames(30)
		var odd:=await travel("asymmetric",Vector2.RIGHT,0.24,65)
		check(drive.configuration(cluster).authority_rank==3 and odd.x_m>0.08 and odd.yaw_deg>3.0,
			"New physical wheel position supports simultaneous translation and turning")
		# Flip the module around its mounting plate and bolt through its plate
		# from the exposed side. The axle now points at the deck.
		facility.fastening.remove(new_bolt)
		var mount:=plate.to_global(new_local+Vector3.UP*(shifted.wheel_radius+0.032))
		var flipped:=plate.global_basis*Basis(Vector3.BACK,PI)
		stage(shifted,Transform3D(flipped,mount-flipped.y*(shifted.wheel_radius+0.032)))
		facility.fastening.sync_body_transform(shifted)
		var wrong:=bolt_at(plate,new_hole+Vector3.RIGHT*0.04,plate,shifted)
		if wrong:
			await frames(2)
			check(drive.configuration(cluster).status=="DRIVE MODULE ORIENTATION INVALID",
				"An inverted real drive module reports its orientation defect")
			facility.fastening.remove(wrong)
		# Restore the serviceable wheel at the adjusted mount for split tests.
		stage(shifted,plate.global_transform*Transform3D(Basis.IDENTITY,new_local))
		facility.fastening.sync_body_transform(shifted)
		bolt_at(plate,new_hole,plate,shifted)
	await frames(5)
