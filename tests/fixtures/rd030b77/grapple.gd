extends "res://tests/fixtures/shop_build/collection.gd"
const Bay := preload("res://scripts/scrap/grapple_bay.gd")
var world: Node
var parts: Array
var view: OemOptics
var line
var lane: Transform3D
var frame: VehicleModule

func run() -> void:
	root.size = Vector2i(1280,720)
	world = preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = 0
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await ticks(12)
	lane = Bay.pose(world)
	var result := assemble()
	check(result.ok,"Assemble RF-II "+result.error)
	if result.ok:
		parts = result.parts
		frame = parts[0]
		line = world.robotics.grapples
		await ticks(80)
		view = world.optics
		var problem := view.pilot.start(frame)
		check(problem.is_empty(),"Pilot GA-1 "+problem)
		if not problem: await exercise()
		view.finish()
	world.queue_free()
	await ticks(4)
	print("GA-1 · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func assemble() -> Dictionary:
	return preload("res://scripts/scrap/handling_jig.gd").new().order(world.scrap_supply,18)

func ticks(count: int) -> void:
	for i in count: await physics_frame

func tap(code: Key) -> void:
	key(view,code)
	key(view,code,false)

func aim(point: Vector3) -> void:
	for count in [34,3]:
		var direction := view.selected.global_basis.inverse()*(point-view.camera.global_position)
		var event := InputEventMouseMotion.new()
		var target := Vector2(atan2(-direction.x,-direction.z),asin(direction.normalized().y))
		event.relative = (Vector2(view._yaw_target,view._pitch_target)-target)/view.actor.mouse_sensitivity
		event.screen_relative = event.relative
		view.route(event)
		await ticks(count)
	var hit := view.aim_hit(9.)
	print("Aim ",point," camera ",view.camera.global_position," hit ",hit)

func observe() -> void:
	var reading := ""
	for hand in line.lines:
		var spool = line.lines[hand]
		reading += " | %.2f m × %.0f N motor %d"%[spool.paid,spool.tension,spool.motor]
	print("AT ",lane.affine_inverse()*frame.global_position," up ",snappedf(frame.global_basis.y.y,.01)," ",reading," · ",view.pilot._notice)

func pair(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.shift_pressed = true
	event.pressed = true
	view.route(event)
	event.pressed = false
	view.route(event)

func recover(bin: PhysicsBody3D,stage := false) -> void:
	check(view.pilot.arm==parts[2],"Left GA-1 selected")
	tap(KEY_Z)
	check(view.steering.label()=="Independent","Independent steering")
	var start := bin.global_position
	check(not Bay.deliver(world),"Occupied SB-4 mark rejects a duplicate")
	await aim(bin.global_position)
	tap(KEY_G)
	await ticks(2)
	check(line.lines.size()==1 and line.lines[parts[2]].target==bin,"Free SB-4 reticle hit")
	if line.lines.size()!=1: return
	var retrieval = line.lines[parts[2]]
	var initial: float = retrieval.paid
	var local_hit: Vector3 = retrieval.local
	tap(KEY_I)
	await ticks(48)
	observe()
	print("Case ",lane.affine_inverse()*bin.global_position," travel ",start.distance_to(bin.global_position))
	check(not bin.freeze and start.distance_to(bin.global_position)>.75 and retrieval.local==local_hit and retrieval.tension>5.,
		"Struck local anchor follows rotating and translating stock")
	check(absf(initial-retrieval.paid-.60)<.002,"0.75 m/s drum")
	tap(KEY_X)
	await ticks(8)
	check(line.lines.is_empty(),"X unloads and releases slack")
	await aim(lane*Vector3(0,1.62,-2.))
	key(view,KEY_W)
	for i in 380:
		if stage and i%80==79:
			key(view,KEY_W,false)
			await ticks(45)
			observe()
			key(view,KEY_W)
		if (lane.affine_inverse()*frame.global_position).z< -2.03: break
		await physics_frame
	key(view,KEY_W,false)
	await ticks(55)
	observe()
	check((lane.affine_inverse()*frame.global_position).z< -2. and frame.global_basis.y.y>.95,"Approach under own power")

func exercise() -> void:
	await recover(parts[8])
	for side: float in [-1.,1.]:
		await aim(lane*(Bay.BEAM+Vector3(side*.355,-.125,.04)))
		tap(KEY_G)
		await ticks(2)
		observe()
		tap(KEY_TAB)
	check(line.lines.size()==2,"Two anchors")
	if line.lines.size()!=2: return
	var left = line.lines[parts[2]]
	var right = line.lines[parts[4]]
	check(left.upper and right.upper and left.target==world.get_node("GrappleLane/RecoveryBeam") and left.target==right.target \
		and left.local.distance_to(right.local)>.66,"Separate points under the actual beam")
	var paid: float = left.paid
	tap(KEY_K)
	tap(KEY_TAB)
	tap(KEY_E)
	await ticks(8)
	check(left.motor==1 and right.motor==0 and is_zero_approx(left.tension) and left.paid>paid+.09,"Tab preserves peer payout / independent brake")
	tap(KEY_TAB)
	tap(KEY_I)
	await ticks(8)
	tap(KEY_E)
	var before: float = parts[5].charge_wh
	pair(KEY_I)
	check(is_equal_approx(world.machines.describe(frame).oem_demand,4726.),"Both winches, optics and legs billed once")
	await ticks(54)
	observe()
	check(frame.global_position.y>1.30 and left.tension+right.tension>900. and before-parts[5].charge_wh>1.1,
		"Dual lift clears the 260 mm landing using battery Wh")
	pair(KEY_E)
	await ticks(80)
	observe()
	check(not line.working(parts[2]) and not line.working(parts[4]) and frame.global_position.y>1.30,"Static brake holds without motor demand")
	await outage()
	await resume()
	if line.lines.size()!=2 or not view.active(): return
	pair(KEY_X)
	await ticks(145)
	observe()
	var foot: RigidBody3D = parts[1].get_meta(&"oem_rig").joints.back()
	var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
	var stand := false
	for i in state.get_contact_count():
		if state.get_contact_collider_object(i)==world.get_node("GrappleLane/Landing"): stand = true
	check(stand and line.lines.is_empty() and frame.global_basis.y.y>.98 and frame.global_position.y>1.2,
		"Lower, release both and stand unaided on real deck contact")
	view.finish()
	var first: int = world.scrap_supply.next_id
	var panel: ScrapPanel = world.robotics_session.scrap_panel
	panel._tabs[3].pressed.emit()
	panel.select_stock(18)
	panel.dispense_button.pressed.emit()
	var fresh: Node3D = world.get_node_or_null("Scrap_%d"%(first+8))
	check(fresh and fresh.get_meta(&"stock_recipe")=="equip_bin" and fresh!=parts[8] \
		and fresh.global_position.distance_to(lane*Bay.CASE)<.001,"Hall S redelivery resets the case without replacing the first kit")

func outage() -> void:
	var pack: VehicleModule = parts[5]
	pair(KEY_K)
	await ticks(2)
	var remaining := pack.charge_wh
	pack.charge_wh = 0.
	await ticks(36)
	observe()
	check(not view.active() and line.lines.size()==2 and not line.working(parts[2]) and frame.global_position.y>1.27,
		"Last source lost during payout · passive brakes arrest descent")
	pack.charge_wh = remaining

func resume() -> void:
	var snapshot := WorldPersistence.capture(world)
	var error := String(WorldPersistence.validate(snapshot.data)) if snapshot.ok else String(snapshot.error)
	check(error.is_empty(),"Suspended capture "+error)
	if error: return
	var ids := []
	for item in parts: ids.append(WorldEntities.id_for(item))
	var checkpoint: Dictionary = JSON.parse_string(JSON.stringify(snapshot.data,"",false,true))
	var expected: Dictionary = checkpoint.entities.records[ids[2]].oem.line
	var bad := checkpoint.duplicate(true)
	bad.entities.records[ids[2]].oem.line.paid = 9.
	check(not WorldPersistence.validate(bad).is_empty(),"Reject impossible saved drum length")
	world.queue_free()
	await ticks(4)
	world = preload("res://scenes/facility.tscn").instantiate()
	world.pending_world = checkpoint
	root.add_child(world)
	current_scene = world
	error = await world.world_restored
	check(error.is_empty(),"Continue "+error)
	view = world.optics
	line = world.robotics.grapples
	if error: return
	for i in ids.size(): parts[i] = WorldEntities.resolve(world,ids[i])
	frame = parts[0]
	await ticks(30)
	observe()
	check(line.lines.size()==2 and line.lines[parts[2]].motor==0 and line.lines[parts[4]].motor==0 and \
		is_equal_approx(line.lines[parts[2]].paid,expected.paid) and line.lines[parts[2]].local.is_equal_approx(WorldEntities.vector(expected.point)) \
		and frame.global_position.y>1.26,"Same anchors and passive suspension after reload")
	check(view.pilot.start(frame).is_empty(),"Reconnect after power recovery")
