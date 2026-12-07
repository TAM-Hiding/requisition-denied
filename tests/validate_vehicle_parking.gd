extends "res://tests/validate_vehicle_drive.gd"
## Actual Jolt chassis, relative wheel contacts and physical coupler trials.
var baseline:=false
var towing_cluster: VehicleModule

class WalkingInput extends OtisLocomotion:
	func input_active() -> bool:
		return actor.controls_enabled

func run() -> void:
	baseline="--baseline" in OS.get_cmdline_user_args()
	facility=preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed=22
	root.add_child(facility)
	current_scene=facility
	while not facility.world_ready:
		await physics_frame
	drive=facility.vehicle_drive
	reference=VehicleReference.build(facility.scrap_supply)
	check(reference.ok,"Real bolted reference assembled")
	if reference.ok:
		cluster=reference.cluster
		chassis=drive.configuration(cluster).root
		await frames(70)
		home=chassis.global_transform
		if not baseline:
			check(cluster.get("parking_brake") and drive.configuration(cluster).operating_state=="Parked","Freshly commissioned reference selects Park")
		await force_trials()
		await push_by_player()
		if not baseline:
			await transitions()
			await contacts_and_tip()
			await moving_support()
			await tow()
			await lift()
			await custom_frame()
			await disconnect_during_braking(cluster,false)
			await disconnect_during_braking(towing_cluster,true)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--metrics="):
			var file:=FileAccess.open(arg.trim_prefix("--metrics="),FileAccess.WRITE)
			file.store_string(JSON.stringify(metrics,"  ")+"\n")
	facility.queue_free()
	await frames(3)
	print("RD-022C parking: %d checks, %d failures"%[checks,failures])
	quit(int(failures>0))

func select(park: bool) -> void:
	if not baseline:
		check(drive.call("set_parking_brake",cluster,park),"Parking control recognizes connected cluster")

func force_trials() -> void:
	for direction in [Vector3.FORWARD,Vector3.RIGHT]:
		var name: String="forward" if direction==Vector3.FORWARD else "side"
		for force: float in [120.0,600.0,1600.0]:
			for park in [false,true]:
				if baseline and park:
					continue
				select(false)
				await reset()
				select(park)
				await frames(10)
				var row:=await external_force(direction*force,55)
				metrics["%s_%s_%d"%["park" if park else "neutral",name,force]]=row
				check(row.grounded>=2 and (force>=600 or row.grounded==4),"Only supported wheels oppose the load")
				if park:
					check(row.force_n<=row.capacity_n+.1 and row.force_n>10,"Patch loads bound measured holding force")
					if force==120:
						check(row.displacement_m<0.012,"Low sustained load held in "+name)
					if force==1600:
						check(row.displacement_m>0.1 and row.slip>0,"Large tow load skids "+name)

func external_force(force: Vector3, ticks: int) -> Dictionary:
	var at:=center_of(chassis)
	var resistance:=0.0
	var capacity:=0.0
	var slip:=0.0
	for tick in ticks:
		chassis.apply_central_force(force)
		await physics_frame
		var c:=drive.configuration(cluster)
		resistance=maxf(resistance,c.get("parking_force_n",0.0))
		capacity=maxf(capacity,c.get("parking_capacity_n",0.0))
		slip=maxf(slip,c.get("parking_slip",0.0))
	return {"displacement_m":(center_of(chassis)-at).slide(Vector3.UP).length(),"speed_mps":chassis.linear_velocity.slide(Vector3.UP).length(),"force_n":resistance,"capacity_n":capacity,"slip":slip,"grounded":drive.configuration(cluster).grounded}

func transitions() -> void:
	select(false)
	await reset()
	select(true)
	await frames(2)
	check(drive.configuration(cluster).operating_state=="Parked","Parking state latched near rest")
	for i in 80:
		drive.command(cluster,Vector2.DOWN,0)
		await physics_frame
	check(chassis.linear_velocity.length()>0.4 and drive.configuration(cluster).operating_state=="Drive","Motion command releases mechanical latch")
	var entry:=chassis.linear_velocity.length()
	select(true)
	await frames(2)
	check(drive.configuration(cluster).operating_state=="Braking" and not cluster.get("parking_brake"),"At speed Park requests controlled deceleration")
	var ticks:=0
	while drive.configuration(cluster).operating_state!="Parked" and ticks<360:
		ticks+=1
		await physics_frame
	check(ticks<360 and chassis.linear_velocity.length()<0.20,"Finite braking leads to parked state at safe engagement speed")
	metrics["dynamically_parked"]={"entry_mps":entry,"seconds":ticks/60.0,"latch_mps":chassis.linear_velocity.length()}
	select(false)
	await frames(2)
	check(drive.configuration(cluster).operating_state=="Neutral","Neutral releases hold")
	await reset()
	select(true)
	var cell: VehicleModule=reference.batteries[0]
	cell.charge_wh=0
	var row:=await external_force(Vector3.RIGHT*120.0,60)
	check(row.displacement_m<0.012 and drive.configuration(cluster).power_w==0,"Mechanical hold survives depletion")
	cell.charge_wh=cell.capacity_wh

func lift() -> void:
	select(false)
	await reset()
	select(true)
	var crane: BridgeCrane=facility.overhead_crane
	var hall: Node3D=facility.get_node("EngineeringTestHall")
	var left: VehicleModule=reference.eyes[0]
	var right: VehicleModule=reference.eyes[1]
	var center:=BridgeCrane.eye_marker(left).global_position.lerp(BridgeCrane.eye_marker(right).global_position,0.5)
	var position:=hall.to_local(center)+Vector3.UP*1.05
	crane.trolley.position=position.x
	crane.bridge.position=position.z
	crane.suspension.height=position.y
	crane.suspension.request_height(position.y)
	var pose:=Transform3D(hall.global_basis,hall.to_global(position))
	stage(crane.hook,pose)
	await frames(12)
	var issue:=crane.attach_load(left,left.global_position,right,right.global_position)
	check(issue.is_empty(),"Real two-leg bridle can pick up parked cart "+issue)
	if not issue.is_empty():
		return
	var y0:=chassis.global_position.y
	crane.adjust_hook_steps(15.0,false)
	await frames(265)
	var cfg:=drive.configuration(cluster)
	metrics["parked_lift"]={"rise_m":chassis.global_position.y-y0,"grounded":cfg.grounded,"holding_n":cfg.parking_force_n,"state":cfg.operating_state}
	check(chassis.global_position.y>y0+0.9 and cfg.grounded==0 and cfg.parking_force_n==0 and not chassis.freeze,"Parked rig lifts without ground adhesion")

func push_by_player() -> void:
	var actor:=facility.get_node("Otis") as OtisController
	var saved:=actor.global_transform
	if DisplayServer.get_name()=="headless":
		actor.remove_child(actor.locomotion)
		actor.locomotion.free()
		actor.locomotion=WalkingInput.new()
		actor.add_child(actor.locomotion)
	for park in [false,true]:
		if park and baseline:
			continue
		select(false)
		await reset()
		select(park)
		var center:=center_of(chassis)
		actor.global_transform=Transform3D(Basis.IDENTITY,Vector3(center.x,0.02,center.z+1.20))
		actor.velocity=Vector3.ZERO
		await frames(6)
		Input.action_press("move_forward")
		await frames(85)
		Input.action_release("move_forward")
		var travel:=(center_of(chassis)-center).slide(Vector3.UP).length()
		metrics["player_parked" if park else "player_neutral"]={"travel_m":travel,"speed_mps":chassis.linear_velocity.length()}
		if not baseline:
			check(travel<0.04 if park else travel>0.10,"Actual walking contact respects wheel state")
		actor.global_transform=saved
		actor.velocity=Vector3.ZERO
		await frames(5)

func tow() -> void:
	select(false)
	await reset(Vector3.BACK*1.8)
	var tug:=VehicleReference.build(facility.scrap_supply)
	check(tug.ok,"Build separate powered tow vehicle")
	if not tug.ok:
		return
	towing_cluster=tug.cluster
	var master:=drive.configuration(tug.cluster).root as RigidBody3D
	await frames(45)
	var drawbar:=PinJoint3D.new()
	drawbar.position=facility.to_local(center_of(chassis).lerp(center_of(master),0.5))
	drawbar.node_a=master.get_path()
	drawbar.node_b=chassis.get_path()
	facility.add_child(drawbar)
	var start:=center_of(chassis)
	var tug_start:=center_of(master)
	for tick in 100:
		drive.command(tug.cluster,Vector2.DOWN,0)
		await physics_frame
	var dist:=(center_of(chassis)-start).slide(Vector3.UP).length()
	var tug_dist:=(center_of(master)-tug_start).slide(Vector3.UP).length()
	var cfg:=drive.configuration(cluster)
	metrics["drawbar_tow"]={"trailer_travel_m":dist,"tractor_travel_m":tug_dist,"trailer_mps":chassis.linear_velocity.length(),"trailer_motor_n":cfg.applied_n,"trailer_hold_n":cfg.parking_force_n}
	check(dist>0.45 and absf(tug_dist-dist)<0.15 and cfg.operating_state=="Neutral" and cfg.applied_n==0 and cfg.parking_force_n==0,"Powered tractor tows an independent neutral vehicle through a Jolt drawbar")
	drawbar.queue_free()
	await physics_frame
	stage(master,master.global_transform.translated(Vector3.RIGHT*4.0))
	drive.clear_command(tug.cluster)
	await frames(3)

func contacts_and_tip() -> void:
	select(false)
	await reset()
	var slick:=StaticBody3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(4,0.12,4)
	var collision:=CollisionShape3D.new()
	collision.shape=box
	slick.add_child(collision)
	var surface:=PhysicsMaterial.new()
	surface.friction=0.025
	slick.physics_material_override=surface
	facility.add_child(slick)
	slick.global_position=Vector3(home.origin.x,0.14,home.origin.z)
	await reset(Vector3.UP*0.20)
	select(true)
	var ice:=await external_force(Vector3.RIGHT*120.0,45)
	metrics.slick=ice
	check(ice.displacement_m>0.08 and ice.force_n<70,"Low-friction wheel patches slide under an ordinary side load")
	slick.queue_free()
	await frames(2)
	select(false)
	await reset()
	select(true)
	# Applied above the assembly COM. The finite wheel forces can dissipate
	# the translation but cannot supply an adhesive overturning moment.
	chassis.apply_impulse(Vector3.RIGHT*175,center_of(chassis)-chassis.global_position+Vector3.UP*1.0)
	var lean:=0.0
	var fewest:=4
	for i in 38:
		await physics_frame
		lean=maxf(lean,rad_to_deg(cluster.global_basis.y.angle_to(Vector3.UP)))
		fewest=mini(fewest,drive.configuration(cluster).grounded)
	metrics.tipping={"peak_deg":lean,"fewest_contacts":fewest}
	check(lean>15 and fewest<=2,"A high off-center impulse unloads wheels and tips a parked chassis")

func custom_frame() -> void:
	var kit=preload("res://tests/fixtures/rd022b/custom_vehicle.gd").new()
	var hall: Node3D=facility.get_node("EngineeringTestHall")
	var built: Dictionary=await kit.build(facility,hall.to_global(Vector3(2,0.015,5)))
	check(built.ok,"Assemble the non-catalog Stage II frame: "+built.error)
	if not built.ok:
		return
	cluster=built.cluster
	chassis=drive.configuration(cluster).root
	await frames(70)
	select(true)
	var parked:=await external_force(Vector3.FORWARD*180,60)
	select(false)
	var neutral:=await external_force(Vector3.FORWARD*180,60)
	metrics.custom_parked=parked
	metrics.custom_neutral=neutral
	check(parked.displacement_m<0.015 and neutral.displacement_m>0.15,"Nonstandard Stage II frame holds and rolls under the same pull")

func moving_support() -> void:
	select(false)
	await reset()
	var platform:=RigidBody3D.new()
	var collider:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(4,0.25,4)
	collider.shape=shape
	platform.add_child(collider)
	platform.mass=300.0
	platform.gravity_scale=0
	platform.lock_rotation=true
	platform.axis_lock_linear_y=true
	facility.add_child(platform)
	platform.global_position=Vector3(home.origin.x,1.0,home.origin.z)
	await reset(Vector3.UP*1.125)
	select(true)
	var start:=center_of(chassis)
	var platform_start:=platform.global_position
	platform.apply_central_impulse(Vector3.RIGHT*80.0)
	await frames(55)
	var cart_travel:=(center_of(chassis)-start).x
	var support_travel:=(platform.global_position-platform_start).x
	metrics.moving_support={"cart_travel_m":cart_travel,"platform_travel_m":support_travel,"cart_mps":chassis.linear_velocity.x,"platform_mps":platform.linear_velocity.x}
	check(cart_travel>0.08 and absf(cart_travel-support_travel)<0.026 and platform.linear_velocity.x<0.25,"Parked wheels follow the translating support and return a reaction impulse")
	platform.queue_free()
	await frames(2)

func disconnect_during_braking(control: VehicleModule, remove_wheels: bool) -> void:
	var cfg:=drive.configuration(control)
	var root_body:=cfg.root as RigidBody3D
	drive.set_parking_brake(control,false)
	root_body.apply_central_impulse(Vector3.FORWARD*root_body.mass)
	await physics_frame
	drive.set_parking_brake(control,true)
	check(drive.parking_requested(control) and not control.parking_brake,"Moving vehicle has an unlatched Park request before separation")
	var parts: Array=cfg.wheels.duplicate() if remove_wheels else [control]
	for part: VehicleModule in parts:
		for edge: FastenerConnection in facility.fastening.incident(part).duplicate():
			for bolt: InstalledFastener in edge.bolts.duplicate():
				check(facility.fastening.remove(bolt),"Remove installed fastener while stopping")
	# Saving can run before the next drive tick. It must reconcile the new
	# topology and return a valid checkpoint with no stale service-brake job.
	var checkpoint:=WorldPersistence.capture(facility)
	check(checkpoint.ok,"Capture on the disconnection tick: "+str(checkpoint.get("error","")))
	if checkpoint.ok:
		var row: Dictionary=checkpoint.data.entities.records[WorldEntities.id_for(control)]
		check(not row.has("park_after_stop") and not row.parking_brake,"Published detached controller or wheel-less chassis has no parking request")
		check(WorldPersistence.validate(checkpoint.data).is_empty(),"Disconnected vehicle checkpoint passes world validation")
	check(not drive._park_after_stop.has(control),"Drive drops the pending request during topology reconciliation")
	await frames(45)
	check(not control.parking_brake and drive.configuration(control).operating_state=="Neutral","A disconnected brake request cannot latch later")
