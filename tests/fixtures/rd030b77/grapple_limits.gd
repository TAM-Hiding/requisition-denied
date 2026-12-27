extends "res://tests/fixtures/rd030b77/grapple.gd"
const Keys := preload("res://scripts/robotics/oem_actions.gd")
const Line := preload("res://scripts/robotics/grapple_line.gd")

func exercise() -> void:
	tap(KEY_Z)
	var graph: FasteningSystem = world.fastening
	var bin: RigidBody3D = parts[8]
	var arm: VehicleModule = parts[2]
	await aim(bin.global_position)
	Keys.assign(&"grapple_fire",KEY_B)
	tap(KEY_G)
	await ticks(2)
	check(line.lines.is_empty() and not view.pilot.held,"No universal grip after launch remap")
	tap(KEY_B)
	Keys.assign(&"grapple_fire",KEY_G)
	await ticks(2)
	check(line.lines.has(arm) and line.lines[arm].target==bin,"Rebound deployment")
	if not line.lines.has(arm): return
	tap(KEY_I)
	tap(KEY_TAB)
	await ticks(10)
	check(line.working(arm) and bin.linear_velocity.length()>.35,"Other cartridge command survives selection")
	tap(KEY_F)
	check(line.lines.has(arm),"Emergency disconnect addresses only selected hand")
	tap(KEY_TAB)
	var velocity := bin.linear_velocity
	tap(KEY_F)
	check(not line.lines.has(arm) and bin.linear_velocity.is_equal_approx(velocity),"Disconnect at speed adds zero impulse")
	await ticks(24)
	await aim(bin.global_position)
	tap(KEY_G)
	await ticks(2)
	check(line.lines.has(arm),"Reattach after emergency")
	if not line.lines.has(arm): return
	var cable = line.lines[arm]
	var paid: float = cable.paid
	var fairlead: Node3D = arm.get_meta(&"oem_rig").fairlead
	var midway := fairlead.global_position.lerp(bin.global_position,.5)
	var screen := Bay._solid(world,"Screen",world.to_local(midway),Vector3(.44,.38,.082),&"slate")
	tap(KEY_I)
	await ticks(2)
	check(not line.lines.has(arm) and cable.paid==paid and bin.linear_velocity.length()<.1,"Obstruction opens line before work")
	screen.queue_free()
	await ticks(3)
	tap(KEY_G)
	await ticks(2)
	check(line.lines.has(arm),"Clear path restored")
	bin.queue_free()
	await ticks(3)
	check(line.lines.is_empty(),"Target removal releases")
	var source: ScrapSupply = world.scrap_supply
	var far_bin := source.create_article(source.equipment_catalog[2],source.next_id,lane.translated_local(Vector3(-5,.058,-6.9)))
	graph.sync_body_transform(far_bin)
	await aim(far_bin.global_position)
	var hit := view.aim_hit(9.)
	tap(KEY_G)
	await ticks(2)
	check(hit.get("collider")==far_bin and line.lines.is_empty() and fairlead.global_position.distance_to(far_bin.global_position)>8.,
		"Visible SB-4 beyond eight metres refused")
	await free_bodies()
	await cart()
	await aim(lane*(Bay.BEAM+Vector3(-.355,-.125,.04)))
	tap(KEY_G)
	await ticks(2)
	check(line.lines.has(arm),"Fixed support before removal")
	if not line.lines.has(arm): return
	check(graph.remove(graph.incident(arm)[0].bolts[0]),"Remove shoulder through stock bolt")
	await ticks(3)
	check(line.lines.is_empty() and not line.working(arm) and view.pilot.arm!=arm,"Removed cartridge loses command and anchor")

func cart() -> void:
	var order := VehicleReference.build(world.scrap_supply)
	check(order.ok,"Build four-wheel heavy cart "+order.error)
	if not order.ok: return
	var seat: VehicleModule = order.seat
	var target: RigidBody3D = world.fastening.physics_root(seat)
	var carrier: RigidBody3D = world.fastening.physics_root(frame)
	# Stage the assembled cart in the adjoining aisle, outside the walker's own shoulder silhouette.
	var side := signf((lane.affine_inverse()*seat.global_position).x)
	target.global_position += lane.basis*Vector3(side*1.32,0,-1.56)
	world.fastening.sync_body_transform(target)
	await ticks(42)
	if side>0.: tap(KEY_TAB)
	await aim(seat.global_position+Vector3.UP*.41)
	tap(KEY_G)
	await ticks(2)
	check(line.lines.has(view.pilot.arm),"Strike heavy cart")
	if line.lines.has(view.pilot.arm):
		var cable = line.lines[view.pilot.arm]
		var previous := target.global_position
		check(world.fastening.physics_root(cable.target)==target and target.mass>150.,"Actual struck member on heavy chassis")
		tap(KEY_I)
		await ticks(12)
		print("Cart ",target.mass," kg vs ",carrier.mass," kg · ",target.global_position.distance_to(previous)," m · ",cable.tension," N · root v ",carrier.linear_velocity)
		check(cable.tension>10. and cable.tension<=Line.RATING_N and carrier.linear_velocity.length()>.05,"Heavy cart transfers bounded tension back to operator")
		tap(KEY_F)
	if view.pilot.arm!=parts[2]: tap(KEY_TAB)
	await ticks(22)

func free_bodies() -> void:
	# Matched loose steel, in flight. Check the pure two-point solver
	# independently of ground contacts and the articulated walk cycle.
	var a := specimen(world,lane.translated_local(Vector3(2.,2.,-.9)))
	var b := specimen(world,lane.translated_local(Vector3(3.,2.,-.9)))
	await ticks(1)
	var cable := Line.new()
	cable.paid = 1.
	cable.motor = -1
	var dt := 1./60.
	var along := a.global_position.direction_to(b.global_position)
	cable.solve(a,b,a.global_position,b.global_position,1000.,dt)
	await ticks(1)
	var av := a.linear_velocity.dot(along)
	var bv := b.linear_velocity.dot(along)
	print("Free pair ",a.mass," kg · ",av," vs ",bv," m/s · charge-limited speed ",cable.speed)
	check(av>.15 and bv<-.15 and absf(av+bv)<.002 and absf(cable.speed+.375)<.001,"Equal free bodies respond oppositely at half supply")
	cable.paid = 1.4
	cable.brake()
	cable.solve(a,b,a.global_position,b.global_position,0.,dt)
	check(cable.tension==0.,"No compressive slack force")
	cable.display(a,a.global_position,b.global_position,.08)
	check(cable.visual.mesh.get_surface_count()==1,"Draw slack line from current anchors")
	cable.detach()
	a.queue_free()
	b.queue_free()
	var entry: Dictionary = world.scrap_supply.catalog.filter(func(row): return row.recipe=="industrial_casting_5t").front()
	var casting: RigidBody3D = world.scrap_supply.create_article(entry,world.scrap_supply.next_id,lane.translated_local(Vector3(3.,4.,-1.)))
	world.fastening.sync_body_transform(casting)
	await ticks(2)
	var support := world.get_node("GrappleLane/RecoveryBeam") as StaticBody3D
	var point := support.global_position
	cable.paid = point.distance_to(casting.global_position)
	cable.motor = -1
	cable.solve(support,casting,point,casting.global_position,2000.,dt)
	print("Overload ",casting.mass," kg · ",cable.tension," N · paid ",cable.paid)
	check(cable.tension==Line.RATING_N and cable.slipping and not cable.motor and cable.paid>=point.distance_to(casting.global_position),
		"5 t overload slips, bounds tension and stores no shortening")
	casting.queue_free()
