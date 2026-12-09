extends SceneTree

var facility: Node3D
var supply: ScrapSupply
var pad: Transform3D
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(test: bool, note: String) -> void:
	checks += 1
	if not test:
		failures += 1
		push_error(note)

func frames(count := 2) -> void:
	for i in count:
		await physics_frame

func crate(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	body.transform = pad.translated_local(at)
	facility.add_child(body)
	return body

func discard(result: Dictionary) -> void:
	for piece in result.parts:
		piece.queue_free()
	if result.pallet != null:
		result.pallet.queue_free()

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	supply = facility.scrap_supply
	pad = supply.industrial_delivery_hall.global_transform.translated_local(ScrapSupply.INDUSTRIAL_PAD)
	await frames(3)
	var next := supply.next_id
	for bad in [[-1,1,"single"],[0,13,"loose"],[0,0,"loose"],[0,2,"single"],[30,2,"loose"],[0,12,"pallet"]]:
		check(not supply.request_delivery(bad[0],bad[1],bad[2]).ok and supply.next_id == next,
			"Reject invalid quantity, mode or article before allocation")
	var blocker := crate(Vector3(-0.265,0.45,0),Vector3(9.07,0.9,1.55))
	await frames()
	var start := Time.get_ticks_usec()
	var denied := supply.request_delivery(16,12,"loose")
	print("Narrow gap 12 large plates denied / %d queries / %.2f ms" % [denied.probes,(Time.get_ticks_usec()-start)/1000.0])
	check(not denied.ok and denied.parts.is_empty() and supply.next_id == next,"A partial plan in the remaining slot commits no articles or serials")
	var rotated := supply.request_delivery(16,1,"loose")
	check(rotated.ok and absf(rotated.parts[0].global_basis.x.dot(pad.basis.z))>0.98,
		"The same narrow slot fits one large plate across the pad after a quarter turn")
	discard(rotated)
	blocker.queue_free()
	await frames(3)
	var whole := crate(Vector3(0,0.45,0),Vector3(10.2,0.9,1.55))
	await frames()
	start = Time.get_ticks_usec()
	denied = supply.request_delivery(9,12,"loose")
	print("Fully occupied pad 12 round-tube request / %d queries / %.2f ms" % [denied.probes,(Time.get_ticks_usec()-start)/1000.0])
	check(not denied.ok and denied.probes<3000 and not supply.request_delivery(30).ok and not VehicleReference.build(supply).ok,
		"Full obstruction rejects compound stock, 5 t casting and complete reference cart")
	whole.queue_free()
	await frames(3)
	var clutter: Array[StaticBody3D] = []
	for i in 260:
		clutter.append(crate(Vector3(-3.0+(i%65)*0.08,2.0+floori(i/65.0)*0.12,0),Vector3.ONE*0.04))
	await frames()
	next = supply.next_id
	var crowded := supply.request_delivery(3,12,"loose")
	check(not crowded.ok and crowded.probes==4 and supply.next_id==next and crowded.error.contains("CONGESTED"),
		"An exceptionally crowded scan rejects atomically after four physics query pages")
	for obstacle in clutter:
		obstacle.queue_free()
	await frames(3)
	supply.next_id = WorldEntitySchema.MAX_ID-1
	check(not supply.request_delivery(5,4,"loose").ok and not VehicleReference.build(supply).ok,
		"Transactions preserve a representable world serial counter")
	supply.next_id = next
	var probe := WorldEntities.resolve(facility,"RD018-AURORA") as AuroraProbe
	var previous := probe.global_transform
	probe.freeze = true
	probe.global_transform = pad.translated_local(Vector3.UP*0.12)
	facility.fastening.sync_body_transform(probe)
	await frames()
	var around_probe := supply.request_delivery(5,1,"loose")
	check(around_probe.ok and Vector2(around_probe.parts[0].global_position.x-probe.global_position.x,
		around_probe.parts[0].global_position.z-probe.global_position.z).length()>0.19,
		"Aurora's chassis blocks its part of the pad")
	discard(around_probe)
	probe.global_transform = previous
	probe.freeze = false
	facility.fastening.sync_body_transform(probe)
	await frames(3)
	var ids := {}
	var groups := []
	for order in [[3,12,false],[8,12,false],[5,4,true],[4,2,true]]:
		start = Time.get_ticks_usec()
		var result := supply.request_delivery(order[0],order[1],"loose",order[2])
		print("Bulk placement %s/%d / %d queries / %.2f ms including manufacture" % [order[0],order[1],result.probes,(Time.get_ticks_usec()-start)/1000.0])
		check(result.ok and result.parts.size()==order[1],"Adjacent stock and vehicle lots coexist on the marked pad")
		if result.ok:
			check(not supply.request_delivery(order[0],order[1],"loose",order[2]).ok,
				"Same-frame repeated order never commits twice")
			for body: InteractableObject in result.parts:
				var id := WorldEntities.id_for(body)
				check(not ids.has(id) and not body.fastened and not body.freeze and not body.lock_rotation,
					"Each delivered article has independent physical mobility and identity")
				ids[id] = true
			groups.append(result)
		await frames(3)
	await frames(45)
	for group: Dictionary in groups:
		for body: InteractableObject in group.parts:
			check(body.global_position.y > -0.01 and body.linear_velocity.length()<2.0,
				"Loose articles settle without an initial overlap impulse")
		discard(group)
	await frames(3)
	# Test a real closed cabinet with its lower shelf above the delivery height.
	var cabinet: LayoutPlaceholder = facility.get_node("InteractionUI").layout_editor.workspace.items["38f33e02505932a9643f49bc0aebf5ff"]
	var old := cabinet.global_transform
	cabinet.global_transform = pad
	await frames(3)
	var order := supply.request_delivery(0,1,"loose")
	var local := cabinet.to_local(order.parts[0].global_position) if order.ok else Vector3.ZERO
	check(order.ok and (absf(local.x)>cabinet._base_size.x*0.5 or absf(local.z)>cabinet._base_size.z*0.5),
		"Closed hollow cabinet retains its inside volume while clear exterior stock sites remain")
	discard(order)
	cabinet.global_transform = old
	await frames(3)
	var cart := VehicleReference.build(supply)
	await frames(10)
	var around := supply.request_delivery(4,1,"single",true)
	check(cart.ok and around.ok and absf((pad.affine_inverse()*around.parts[0].global_position).x)>0.45,
		"A module cannot appear beneath the assembled cart deck or within its wheelbase")
	discard(around)
	# Set up a stationary test hook over the marked pad and let the production
	# tension solver suspend the unmodified industrial beam.
	var beam: InteractableObject = supply.create_article(supply.catalog[29],supply.next_id,pad.translated_local(Vector3(0,1.8,0)))
	var hook := RigidBody3D.new()
	hook.gravity_scale = 0
	hook.mass = 225.0
	hook.axis_lock_linear_x = true
	hook.axis_lock_linear_y = true
	hook.axis_lock_linear_z = true
	hook.transform = pad.translated_local(Vector3(0,2.7,0))
	facility.add_child(hook)
	var sling := CraneRigging.new()
	facility.add_child(sling)
	var attach := sling.attach(hook,hook.global_position,beam,beam.global_position,beam.mass,Vector3.ZERO)
	for i in 25:
		sling.step(1.0/60.0)
		await physics_frame
	var alongside := supply.request_delivery(5,1,"loose")
	check(attach.is_empty() and sling.is_attached() and beam.global_position.y>1.4 and alongside.ok
		and absf((pad.affine_inverse()*alongside.parts[0].global_position).z)>0.14,
		"An intact suspended beam reserves its footprint while delivery succeeds in an adjacent lane")
	sling.detach()
	facility.queue_free()
	await frames(3)
	print("RD-022A material delivery: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
