extends "res://tests/validate_vehicle_drive.gd"
## No cache invalidation calls in this fixture. Bolt changes must affect the
## very next observation, even when the two parts still touch at the old hole.
const MOTION := "Ground locomotion"
var system: FasteningSystem
var frame: InteractableObject
var frame_id: String

func describe(part: PhysicsBody3D) -> Dictionary:
	return facility.machines.describe(part)

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 28
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	system = facility.fastening
	drive = facility.vehicle_drive
	reference = VehicleReference.build(facility.scrap_supply)
	check(reference.ok, "Hall jig assembles real stock: " + reference.error)
	if reference.ok:
		frame = reference.spine
		cluster = reference.cluster
		frame_id = describe(frame).machine_id
		check(not frame_id.is_empty(), "Structural frame has an identity")
		progressive_build()
		if failures == 0:
			await split_and_join()
	facility.queue_free()
	await frames(4)
	print("RD-028 machine network: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func remove_module(part: VehicleModule) -> void:
	var joints := system.incident(part)
	check(joints.size() == 1 and system.remove(joints[0].bolts[0]), "Remove " + WorldEntities.id_for(part))

func progressive_build() -> void:
	var battery: VehicleModule = reference.batteries[0]
	var front: InteractableObject = reference.plates[0]
	var serial := WorldEntities.id_for(cluster)
	for part in reference.parts:
		if part is VehicleModule:
			remove_module(part)
	var passive := describe(frame)
	check(passive.machine_id == frame_id and passive.members.size() == 4, "Removing all modules preserves the four-member frame")
	check(not passive.powered and not passive.controlled and passive.capabilities.is_empty(), "Bare stock has no commands")
	check(passive.batteries.is_empty() and passive.wheels.is_empty() and passive.clusters.is_empty(),
		"Nothing resting against its old mount participates")
	if not bolt_at(battery, Vector3(-.129,.028,0), battery, front): return
	var supply := describe(frame)
	check(supply.machine_id == frame_id and supply.powered and not supply.controlled and supply.cluster == null,
		"Connected energy without a command source")
	check(supply.available_w == battery.power_w and supply.charge_wh == battery.charge_wh and supply.capacity_wh == battery.capacity_wh,
		"The structural member sees its own supply")
	if not bolt_at(cluster, Vector3(.108,.028,0), cluster, front): return
	var control := describe(battery)
	check(control.cluster == cluster and control.cluster_id == serial and control.controlled, "Controller retains its physical serial")
	check(control.capabilities.has("Control") and not control.capabilities.has(MOTION), "Control and power alone cannot propel the frame")
	var condition := battery.definition.condition
	battery.definition.condition = "Broken"
	var failed_supply := describe(frame)
	check(not failed_supply.powered and failed_supply.charge_wh > 0 and failed_supply.available_w == 0,
		"Stored energy is distinct from usable output on a broken pack")
	battery.definition.condition = condition
	condition = cluster.definition.condition
	cluster.definition.condition = "Broken"
	check(not describe(frame).controlled and describe(frame).powered, "Broken cluster revokes control without erasing power")
	cluster.definition.condition = condition
	for i in 4:
		var plate: InteractableObject = reference.plates[0 if i < 2 else 2]
		var wheel: VehicleModule = reference.wheels[i]
		var hole := Vector3(plate.to_local(wheel.global_position).x, .014, .038)
		if not bolt_at(plate, hole, plate, wheel): return
		check(describe(frame).wheels.size() == i + 1, "Discover each actuator exactly once")
		if i == 0:
			remove_module(wheel)
			var idle := describe(frame)
			check(idle.controlled and idle.wheels.is_empty() and not idle.capabilities.has(MOTION),
				"Removing the last actuator preserves only control")
			if not bolt_at(plate, hole, plate, wheel): return
			check(describe(frame).wheels == [wheel], "Remount the same actuator at its original interface")
	check(describe(frame).capabilities.has(MOTION), "Powered wheel assembly reports locomotion")
	var actuator: VehicleModule = reference.wheels[0]
	condition = actuator.definition.condition
	actuator.definition.condition = "Broken"
	var degraded := describe(frame)
	check(degraded.controlled and not degraded.capabilities.has(MOTION) and "OFFLINE" in degraded.status,
		"An offline drive module suppresses propulsion even though the cluster is healthy")
	drive.refresh()
	drive.set_parking_brake(cluster, true)
	drive.command(cluster, Vector2.DOWN, 0.0)
	check(not drive.configuration(cluster).powered and cluster.parking_brake, "Invalid drive cannot release Park during rebuild")
	actuator.definition.condition = condition
	var healthy := cluster.definition.condition
	cluster.definition.condition = "Broken"
	drive.refresh()
	check(drive.configuration(cluster).cluster == null, "Rebuilt island excludes failed controller")
	cluster.definition.condition = healthy
	check(drive.configuration(cluster).powered, "Repaired cluster regains authority without rebolting")
	drive.command(cluster, Vector2.DOWN, 0.0)
	remove_module(cluster)
	var orphan := describe(frame)
	check(orphan.powered and not orphan.controlled and orphan.cluster_id.is_empty() and not orphan.capabilities.has(MOTION),
		"Removing only control revokes motion while leaving energy available")
	var loose := describe(cluster)
	check(not loose.controlled and loose.owner == "None" and loose.machine_id != frame_id, "Loose controller cannot own its old machine")
	if not bolt_at(cluster, Vector3(.108,.028,0), cluster, front): return
	check(describe(frame).cluster_id == serial and describe(frame).machine_id == frame_id, "Reinstall restores controller and frame identity")
	remove_module(battery)
	var empty := describe(cluster)
	check(not empty.powered and not empty.controlled and empty.available_w == 0 and empty.charge_wh == 0,
		"Removing a live battery cuts all supply without a settling tick")
	check(not empty.capabilities.has(MOTION) and not empty.status.is_empty(), "Loss of power is diagnosable")
	if not bolt_at(battery, Vector3(-.129,.028,0), battery, front): return
	check(describe(frame).capabilities.has(MOTION), "Reinstalling power restores the viable drive")
	check(drive.configuration(cluster).translation.is_zero_approx(), "Prior translation does not revive on reconnection")

func split_and_join() -> void:
	var primary: VehicleModule = reference.batteries[0]
	var rear: InteractableObject = reference.plates[2]
	var secondary := new_module("veh_battery_1", rear, Vector3(-.169,.017,0))
	secondary.charge_wh = secondary.capacity_wh * .25
	var other := new_module("veh_cluster", rear, Vector3(.149,.017,0))
	if not bolt_at(secondary, Vector3(-.129,.028,0), secondary, rear): return
	if not bolt_at(other, Vector3(.108,.028,0), other, rear): return
	var both := describe(rear)
	check(both.machine_id == frame_id and both.cluster == null and both.clusters.size() == 2 and not both.controlled,
		"Merging two controllers inhibits both deterministically")
	check(both.owner == "None" and both.cluster_id.is_empty() and "CONFLICT" in both.status, "Conflict exposes no owner or assigned controller")
	check(both.available_w == primary.power_w + secondary.power_w and both.charge_wh == primary.charge_wh + secondary.charge_wh,
		"Both packs counted once during controller conflict")
	await frames(40)
	for part: VehicleModule in [cluster, other]:
		drive.command(part, Vector2.DOWN, 0)
		await frames(2)
		check(drive.configuration(part).applied_n == 0.0, "Neither controller can move the shared actuators")
	var bridge := system.between(rear, frame)
	if not bridge or not system.remove(bridge.bolts[0]):
		check(false, "Unbolt rear deck")
		return
	var a := describe(frame)
	var b := describe(rear)
	check(a.machine_id != b.machine_id and a.cluster == cluster and b.cluster == other and a.controlled and b.controlled,
		"Both isolated physical machines recover their own command authority")
	check(a.batteries == [primary] and b.batteries == [secondary] and a.wheels.size() == 2 and b.wheels.size() == 2,
		"Each side controls only its own wheels and pack")
	check(a.available_w + b.available_w == both.available_w and is_equal_approx(a.charge_wh + b.charge_wh, primary.charge_wh + secondary.charge_wh),
		"Splitting the frame conserves available power and stored energy")
	if not bolt_at(rear, Vector3(.017,.014,.08), rear, frame): return
	var joined := describe(other)
	check(joined.machine_id == frame_id and joined.batteries.size() == 2 and joined.wheels.size() == 4 and not joined.controlled,
		"Rejoining restores the same machine identity and conflict")
	remove_module(other)
	await frames(8)
	var start := primary.charge_wh + secondary.charge_wh
	var primary_start := primary.charge_wh
	var metered := 0.0
	var peak := 0.0
	var within_budget := true
	var read_only := true
	for tick in 30:
		drive.command(cluster, Vector2.DOWN, 0.0)
		await physics_frame
		var state := describe(frame)
		metered += state.power_w / (3600.0 * Engine.physics_ticks_per_second)
		peak = maxf(peak, state.power_w)
		within_budget = within_budget and state.demand_w >= state.power_w - .001 and state.power_w <= state.available_w + .001
		read_only = read_only and describe(secondary).charge_wh == state.charge_wh
	var used := start - primary.charge_wh - secondary.charge_wh
	check(absf(primary_start - primary.charge_wh - used * .5) < .00001, "Equal-rated packs share demand despite differing state of charge")
	check(read_only, "Inspection does not consume energy")
	check(peak > MachinePower.STANDBY_W and within_budget, "Real propulsion draws bounded power from the rejoined assembly")
	check(absf(used - metered) < .00001, "The physical cells discharge exactly once per tick")
	var wheel: VehicleModule = reference.wheels[0]
	system.apply_structural_load(wheel, wheel.global_position, Vector3.UP * 1.0e8)
	var damaged := describe(frame)
	check(damaged.wheels.size() == 3 and not damaged.wheels.has(wheel) and damaged.machine_id == frame_id,
		"Shearing a wheel changes actuator count without reidentifying the machine")
	check(not describe(wheel).powered and not describe(wheel).controlled, "Sheared actuator loses supply and command")
