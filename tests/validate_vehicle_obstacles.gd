extends SceneTree
## Vehicle travel is observed through real solver positions and contact events.
var failures := 0
var checks := 0
var facility: Node3D
var actor: OtisController
var op: VehicleOperation
var rig: Dictionary
var cluster: VehicleModule
var chassis: RigidBody3D
var observer: Camera3D
var impact := false
var output := OS.get_environment("RD022A_VEHICLE_FRAMES")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(count: int) -> void:
	for i in count: await physics_frame

func new_cart() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	facility.chassis_seed = 22
	facility.load_approved_layout = false
	root.add_child(facility)
	current_scene = facility
	actor = facility.get_node("Otis")
	op = facility.vehicle_operation
	await frames(6)
	rig = VehicleReference.build(facility.scrap_supply)
	check(rig.ok, "Reference delivery: " + str(rig.error))
	if rig.ok:
		cluster = rig.cluster
		chassis = facility.fastening.physics_root(cluster)
		await frames(25)

func finish_cart() -> void:
	facility.queue_free()
	await process_frame
	await process_frame

func article(recipe: String, position: Vector3) -> InteractableObject:
	var supply: ScrapSupply = facility.scrap_supply
	for row in supply.catalog:
		if row.recipe == recipe:
			var body := supply.create_article(row,supply.next_id,Transform3D(Basis.IDENTITY,position))
			facility.fastening.sync_body_transform(body)
			return body
	return null

func screenshot(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name() == "headless": return
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.save_webp(output.path_join(label+".webp"), false,0.88)
	RenderingServer.render_loop_enabled = false

func test_route(bolted: bool, fast := false) -> void:
	await new_cart()
	if not rig.ok: return
	var start := cluster.global_position
	var obstacle_at := Vector3(start.x,0,start.z+(8.0 if fast else 3.65))
	var goal := Vector3(start.x,0,start.z+(12.1 if fast else 7.40))
	op.assign(cluster,"go",goal)
	# Introduce the stock after a physical run-up. Refreshing geometry only
	# at command time would drive straight into this obstacle.
	await frames(160 if fast else 55)
	var approach := chassis.linear_velocity.length()
	check(approach > (2.0 if fast else 0.40),"The route is underway before the stock is introduced.")
	var obstacle: InteractableObject
	if bolted:
		obstacle = article("industrial_casting_5t",obstacle_at+Vector3.UP*0.4)
		var plate := article("flat_plate_750mm",obstacle_at+Vector3.UP*0.809)
		var edge: String = facility.fastening.install(facility.fastening.create_round(FasteningTool.GRADES[1]),plate.global_position+Vector3.UP*0.07,Vector3.DOWN,0.25)
		check(edge.is_empty() and plate.assembly_root() == obstacle.assembly_root(),"An ordinary Uni-Bolt joins the plate and casting across the route: "+edge)
	else:
		# Real 20 ft stock, with its near end crossing the direct centerline.
		obstacle = article("industrial_flat_20ft",obstacle_at+Vector3(2.25,0.00635,0))
	var obstacle_root := facility.fastening.physics_root(obstacle) as RigidBody3D
	obstacle_root.contact_monitor = true
	obstacle_root.max_contacts_reported = 12
	impact = false
	obstacle_root.body_entered.connect(func(body:Node)->void:
		if body == chassis: impact = true)
	await frames(20)
	var origin := obstacle_root.global_position
	var detour := false
	var lateral := 0.0
	var peak := 0.0
	var stopped := false
	var label := "fast-assembly" if fast else ("assembly" if bolted else "bar")
	if not output.is_empty():
		observer = Camera3D.new()
		facility.add_child(observer)
		observer.fov = 48
		observer.global_position = obstacle_at+Vector3(-4.6,6.8,-5.2)
		observer.look_at(obstacle_at+Vector3.UP*0.12)
		observer.make_current()
		facility.get_node("InteractionUI").hide()
		await screenshot(label+"-start")
	for frame in 2100:
		await physics_frame
		var state: String = op.assignments[cluster].status
		detour = detour or state == "Avoiding obstruction"
		lateral = maxf(lateral,absf(cluster.global_position.x-start.x))
		peak = maxf(peak,chassis.linear_velocity.length())
		if frame % 10 == 0 and detour and absf(cluster.global_position.z - obstacle_at.z)<1.0 and not stopped:
			stopped = true
			await screenshot(label+"-pass")
		if state == "Destination reached": break
	await frames(35)
	var range_m := Vector2(cluster.global_position.x-goal.x,cluster.global_position.z-goal.z).length()
	var moved := origin.distance_to(obstacle_root.global_position)
	print("%s route: range %.2f m, initial %.2f m/s, peak %.2f m/s, lateral %.2f m, obstacle displacement %.4f m, actual contact %s, state %s" % [label,range_m,approach,peak,lateral,moved,impact,op.assignments[cluster].status])
	check(detour and lateral > 0.60 and not impact and moved < 0.055, label+" is detected and bypassed without striking or pushing it.")
	check(range_m < 0.62 and chassis.linear_velocity.length() < 0.16,label+" route ends within stopping distance at rest.")
	await screenshot(label+"-finish")
	await finish_cart()

func follow_standoff() -> void:
	await new_cart()
	if not rig.ok: return
	var start := cluster.global_position
	actor.global_position = Vector3(start.x,0.04,start.z+11.0)
	op.assign(cluster,"follow",Vector3.ZERO)
	var peak := 0.0
	var nearest := INF
	for tick in 1200:
		await physics_frame
		peak = maxf(peak,chassis.linear_velocity.slide(Vector3.UP).length())
		nearest = minf(nearest,actor.global_position.slide(Vector3.UP).distance_to(cluster.global_position.slide(Vector3.UP)))
		if op.assignments[cluster].status == "Holding follow distance" and tick > 300 and chassis.linear_velocity.length()<0.05:
			break
	print("Follow: %.2f m/s peak; %.3f m closest cluster-to-Otis; final %.3f m/s, %s" % [peak,nearest,chassis.linear_velocity.length(),op.assignments[cluster].status])
	check(peak>2.0 and nearest>1.30 and nearest<2.2 and chassis.linear_velocity.length()<0.08 and op.assignments[cluster].status=="Holding follow distance",
		"Fast follow settles short of the standing operator")
	await finish_cart()

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	root.push_input(event,true)

func driving_frames() -> void:
	await new_cart()
	if not rig.ok: return
	var seat: VehicleModule = rig.seat
	actor.global_position = seat.global_position+Vector3(1.0,0,0.1)
	actor.global_position.y = 0.03
	actor.camera.look_at(seat.to_global(seat.seat_point))
	check(op.mount(seat).is_empty(),"On-foot targeting reaches the seat for the driving pass.")
	op.look = Vector2(2.35,-0.30)
	await frames(5)
	key(KEY_S,true)
	await frames(255)
	print("Normal driving speed %.3f m/s" % chassis.linear_velocity.length())
	await screenshot("normal-drive")
	key(KEY_SHIFT,true)
	await frames(150)
	print("Precision driving speed %.3f m/s" % chassis.linear_velocity.length())
	await screenshot("precision-drive")
	key(KEY_S,false)
	key(KEY_SHIFT,false)
	await finish_cart()

func run() -> void:
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		RenderingServer.render_loop_enabled = false
		await driving_frames()
	await test_route(false)
	await test_route(true)
	await test_route(true,true)
	await follow_standoff()
	print("RD-022C dynamic route clearance: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
