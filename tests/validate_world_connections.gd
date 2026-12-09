extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func facility() -> Node3D:
	var result := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(result)
	current_scene = result
	return result

func run() -> void:
	var first := facility()
	await frames(4)
	var crane: BridgeCrane = first.overhead_crane
	var system: FasteningSystem = first.fastening
	var anchors: Dictionary = first.get_meta(WorldFixedAnchors.INDEX)
	var listed := 0
	for group: String in WorldFixedAnchors.DATUMS:
		listed += WorldFixedAnchors.DATUMS[group].size()
	check(anchors.size() == listed and anchors.keys().all(func(id: String) -> bool:
		return WorldFixedAnchors.known(id) and WorldEntities.id_for(WorldEntities.resolve(first, id)) == id),
		"Versioned fixed-surface catalog matches every eligible authored collision body")
	var plate := first.get_node("Wrench") as InteractableObject
	var weight := first.get_node("TestWeight") as InteractableObject
	for body: RigidBody3D in [weight, plate]:
		body.freeze = true
	weight.global_position = crane.hook_attachment().origin + Vector3.DOWN * 1.4
	plate.global_position = weight.global_position + Vector3.UP * 0.157
	await frames(3)
	var aim := plate.global_position + Vector3.UP * 0.30
	var old := system.create_round(FasteningTool.GRADES[0])
	var issue := system.install(old, aim, Vector3.DOWN, 0.6)
	check(issue.is_empty(), "Physical setup installs a real Uni-Bolt round: " + issue)
	if not issue.is_empty():
		quit(1)
		return
	system.apply_structural_load(plate, old.head(), Vector3.RIGHT * 5000.0)
	check(system.failed.has(old), "Saved assembly includes a sheared historical fastener")
	plate.freeze = true
	weight.freeze = true
	var saved_bolt := system.create_round(FasteningTool.GRADES[1])
	issue = system.install(saved_bolt, aim + Vector3.FORWARD * 0.06, Vector3.DOWN, 0.6)
	check(issue.is_empty(), "Second grade installs at another attachment point")
	var solver := system.physics_root(weight) as RigidBody3D
	solver.freeze = false
	issue = crane.attach_load(plate, plate.global_position)
	check(issue.is_empty(), "Live rig attaches to a member of a fastened island: " + issue)
	if not issue.is_empty():
		quit(1)
		return
	crane.maintenance.impact_count = 2
	crane.maintenance.component(&"trolley_drive_b").apply_damage(MaintenanceComponent.Condition.BROKEN, "damaged trolley drive")
	crane.adjust_hook_steps(3.0, true)
	await frames(90)
	crane.set_controls(0, 1, false)
	crane.adjust_hook_steps(1.0, false)
	await frames(8)
	var motor_speeds := Vector2(crane.bridge.velocity, crane.suspension.velocity)
	check(motor_speeds.x > 0.05 and motor_speeds.y > 0.05, "Save occurs while both bridge and hoist are moving")
	var rows: Dictionary = JSON.parse_string(JSON.stringify(WorldConnections.capture(first), "", false, true))
	var entities := {"records": {
		WorldEntities.id_for(plate): {"where":"world","pose":InventoryItem.transform_array(plate.global_transform)},
		WorldEntities.id_for(weight): {"where":"world","pose":InventoryItem.transform_array(weight.global_transform)}}}
	check(WorldConnections.validate(rows, entities).is_empty(), "Round-tripped connection data validates")
	if not rows.has("crane"):
		quit(1)
		return
	var before := [plate.global_transform, weight.global_transform, solver.linear_velocity, solver.angular_velocity,
		crane.hook.global_transform, crane.rigging.hook_point(), crane.rigging.load_point(), crane.rigging.length_m,
		crane.hook.linear_velocity, crane.hook.angular_velocity, saved_bolt.local_orientation, old.id, saved_bolt.id,
		crane.suspension.target, crane.bridge.position, crane.trolley.position, crane.rigging.load_mass_kg]
	var bad := rows.duplicate(true)
	bad.bolts.append(bad.bolts[0])
	check(not WorldConnections.validate(bad, entities).is_empty(), "Duplicate serial cannot reconstruct a second constraint")
	bad = rows.duplicate(true)
	bad.bolts[0].a = "missing-body"
	check(not WorldConnections.validate(bad, entities).is_empty(), "Missing workpiece is rejected")
	for missing in ["fixed:RD-GEN-001/999,0,0", "node:Floor/Unknown", "layout:fake/door-0"]:
		bad = rows.duplicate(true)
		bad.bolts[0].b = missing
		check(not WorldConnections.validate(bad, entities).is_empty(), "Missing fixed or layout endpoint is rejected offline")
	bad = rows.duplicate(true)
	bad.crane.strap.length = -0.1
	check(not WorldConnections.validate(bad, entities).is_empty(), "Negative strap length is rejected")
	bad = rows.duplicate(true)
	bad.crane.hook[2] = [0, 0, -1]
	check(not WorldConnections.validate(bad, entities).is_empty(), "Reflected hook pose is rejected")
	var conflict := entities.duplicate(true)
	conflict.records[WorldEntities.id_for(plate)].ammo = {"rounds": [{"id": saved_bolt.id, "grade": 1}], "reserve":[]}
	check(not WorldConnections.validate(rows, conflict).is_empty(), "An installed round cannot also belong to a magazine")
	conflict = entities.duplicate(true)
	conflict.records[WorldEntities.id_for(plate)].where = "hand"
	check(not WorldConnections.validate(rows, conflict).is_empty(), "A fastened item cannot simultaneously be held")
	bad = rows.duplicate(true)
	bad.crane.strap.point = [0, 0, 5]
	check(not WorldConnections.validate(bad, entities).is_empty(), "Forged separated rigging points fail before publication")
	first.free()
	var restored := facility()
	plate = restored.get_node("Wrench")
	weight = restored.get_node("TestWeight")
	plate.global_transform = before[0]
	weight.global_transform = before[1]
	weight.linear_velocity = before[2]
	weight.angular_velocity = before[3]
	system = restored.fastening
	crane = restored.overhead_crane
	issue = WorldConnections.restore(restored, rows)
	check(issue.is_empty(), "Fresh scene restores the graph and suspension before physics advances: " + issue)
	if not issue.is_empty():
		quit(1)
		return
	check(system.installed_count() == 1 and system.connections.size() == 1 and system.failed.size() == 1, "Exactly one retaining and one failed bolt return")
	var live := system.connections[0].bolts[0]
	check(live.id == before[12] and live.grade == FasteningTool.GRADES[1] and live.a == plate and live.b == weight \
		and live.local_orientation.is_equal_approx(before[10]) and system.valid_round(live), "Live round retains serial, grade, endpoints and orientation")
	check(system.failed[0].id == before[11] and system.failed[0].visual.get_node_or_null("ShearedNub") != null, "Failed bolt remains visibly sheared with its serial")
	check(system.create_round(FasteningTool.GRADES[2]).id > live.id, "Future rounds cannot reuse an installed serial")
	check(crane.rigged_body() == weight and crane._rig_target.get_ref() == plate and crane.rigging.load_point().is_equal_approx(before[6]) \
		and crane.rigging.hook_point().is_equal_approx(before[5]) and is_equal_approx(crane.rigging.length_m, before[7]), "Same member, compound root and suspension endpoints return")
	check(crane.hook.global_transform.is_equal_approx(before[4]) and crane.hook.linear_velocity.is_equal_approx(before[8]) \
		and crane.hook.angular_velocity.is_equal_approx(before[9]) and weight.linear_velocity.is_equal_approx(before[2]), "Restoring applies no initial displacement or momentum impulse")
	check(crane.bridge.position == before[14] and crane.trolley.position == before[15] and is_equal_approx(crane.suspension.target,before[13]) \
		and not crane.maintenance.motion_allowed(&"trolley",1) and crane.maintenance.impact_count == 2, "Drive position, pending hoist motion and existing service lockout persist")
	check(motor_speeds.is_equal_approx(Vector2(crane.bridge.velocity, crane.suspension.velocity))
		and crane._bridge_demand == 0.0, "The axes resume their actual speeds with the old held input released")
	await frames(60)
	check(crane.rigging.is_attached() and crane.rigged_body() == weight and absf(weight.global_position.y - before[1].origin.y) < 0.25 \
		and is_equal_approx(crane.rigging.load_mass_kg, before[16]), "Suspended assembly remains supported for a full simulated second")
	crane.detach_load()
	check(system.remove(live) and not plate.fastened and not weight.fastened, "Restored strap and mechanical retention release normally")
	# The rack may later dispose of an unfastened backing. Its historical
	# fracture must not block saves, resurrect the backing or hide the surviving nub.
	weight.free()
	plate.freeze = true
	plate.global_transform = Transform3D(Basis.IDENTITY, Vector3(-4.4, 0.042, 1.2))
	await frames(2)
	var floor_bolt := system.create_round(FasteningTool.GRADES[0])
	issue = system.install(floor_bolt, plate.global_position + Vector3.UP * 0.3, Vector3.DOWN, 0.6)
	check(issue.is_empty() and floor_bolt.b == restored.get_node("Floor"), "Normal gameplay installs a bolt into an authored floor datum")
	var plate_pose := plate.global_transform
	var anchored_data := WorldConnections.capture(restored)
	var anchored_entities := {"records":{"RD-WRENCH-001":{"where":"world","pose":InventoryItem.transform_array(plate_pose)}}, "removed":["RD-WEIGHT-001"]}
	issue = WorldConnections.validate(anchored_data, anchored_entities)
	check(issue.is_empty(), "A missing backing remains valid only for the existing broken fastener: " + issue)
	if not issue.is_empty():
		quit(1)
		return
	restored.free()
	restored = facility()
	restored.get_node("TestWeight").free()
	plate = restored.get_node("Wrench")
	plate.global_transform = plate_pose
	system = restored.fastening
	issue = WorldConnections.restore(restored, anchored_data)
	check(issue.is_empty() and system.physics_root(plate) == restored.get_node("Floor"), "Static anchor resolves to the same floor after restart: " + issue)
	check(system.failed.size() == 1 and system.failed[0].b == null and system.failed[0].a == plate
		and system.failed[0].visual.get_node_or_null("ShearedNub") != null,
		"Restored shear mark survives on its primary workpiece after disposal of the backing")
	check(WorldConnections.validate(WorldConnections.capture(restored), anchored_entities).is_empty(), "A restored historical fracture is safe to resave")
	restored.queue_free()
	await process_frame
	await test_bridle_record()
	print("RD-019 world assemblies and crane: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func test_bridle_record() -> void:
	var world := facility()
	await frames(6)
	var crane: BridgeCrane = world.overhead_crane
	var beam := world.get_node("TestWeight") as InteractableObject
	var plate := world.get_node("Wrench") as InteractableObject
	var system: FasteningSystem = world.fastening
	beam.freeze = true
	plate.freeze = true
	beam.global_position = crane.hook_attachment().origin + Vector3.DOWN * 1.3
	plate.global_position = beam.global_position + Vector3.UP * 0.157
	await frames(3)
	var ray := plate.global_position + Vector3.UP * 0.30
	beam.freeze = false
	plate.freeze = false
	check(crane.attach_load(plate, plate.global_position, beam, beam.global_position).contains("same connected assembly"),
		"Separate loose articles cannot be joined by the bridle")
	beam.freeze = true
	plate.freeze = true
	var bolt := system.create_round(FasteningTool.GRADES[1])
	var issue := system.install(bolt, ray, Vector3.DOWN, 0.6)
	check(issue.is_empty(), "Bridle fixture installs a physical joining bolt")
	beam.freeze = false
	var a := plate.to_global(Vector3(-0.09, 0, 0))
	var b := beam.to_global(Vector3(0.12, 0.1, 0))
	issue = crane.attach_load(plate, a, beam, b, 0.05)
	check(issue.is_empty(), "Two members of the same island accept separate sling points: " + issue)
	if issue.is_empty():
		await frames(90)
		var rig := crane.rigging
		var rows: Dictionary = JSON.parse_string(JSON.stringify(WorldConnections.capture(world), "", false, true))
		var entities := {"records":{}}
		for body: RigidBody3D in [beam, plate]:
			entities.records[WorldEntities.id_for(body)] = {"where":"world", "pose":InventoryItem.transform_array(body.global_transform)}
		check(rows.has("crane") and WorldConnections.validate(rows, entities).is_empty(), "Suspended two-member bridle round trips through JSON")
		if rows.has("crane"):
			var leg: Dictionary = rows.crane.strap.additional_legs[0]
			check(leg.member == WorldEntities.id_for(beam) and is_equal_approx(leg.length, rig.second_length_m),
				"Second member identity and paid length are stored")
			var bad := rows.duplicate(true)
			bad.crane.strap.additional_legs.append(leg)
			check(not WorldConnections.validate(bad,entities).is_empty(), "Duplicate sling constraints are rejected")
			bad = rows.duplicate(true)
			bad.crane.strap.additional_legs[0].length = 0.17
			check(not WorldConnections.validate(bad,entities).is_empty(), "Malformed secondary length is rejected")
			bad = rows.duplicate(true)
			bad.crane.strap.additional_legs[0].hook_point = [0.2,0,0]
			check(not WorldConnections.validate(bad,entities).is_empty(), "Second leg must use its saved common hook throat")
			var beam_pose := beam.global_transform
			var plate_pose := plate.global_transform
			var velocity := beam.linear_velocity
			var spin := beam.angular_velocity
			world.free()
			world = facility()
			beam = world.get_node("TestWeight")
			plate = world.get_node("Wrench")
			beam.global_transform = beam_pose
			plate.global_transform = plate_pose
			beam.linear_velocity = velocity
			beam.angular_velocity = spin
			crane = world.overhead_crane
			issue = WorldConnections.restore(world, rows)
			check(issue.is_empty() and crane._rig_target.get_ref() == plate and crane._second_target.get_ref() == beam,
				"Fresh scene restores both attachments after creating the compound: " + issue)
			if issue.is_empty():
				check(beam.global_transform.is_equal_approx(beam_pose) and beam.linear_velocity.is_equal_approx(velocity)
					and is_equal_approx(crane.rigging.second_length_m,leg.length), "Closing the restored bridle adds no initial impulse")
				await frames(45)
				var again := WorldConnections.capture(world)
				check(again.has("crane") and again.crane.strap.get("additional_legs", []).size() == 1, "Both restored legs stay active and resave")
				system = world.fastening
				system.remove(system.connections[0].bolts[0])
				await frames(2)
				check(crane.rigged_body() == null, "Breaking the only joining bolt releases the incompatible bridle")
	world.free()
	await process_frame
