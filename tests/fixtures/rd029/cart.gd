extends SceneTree
## Test operator movement with a repeatable walking path on a real Jolt floor.
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	var floor_body := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20,.2,20)
	slab.shape = box
	slab.position.y = -.1
	floor_body.add_child(slab)
	root.add_child(floor_body)
	var actor := Node3D.new()
	root.add_child(actor)
	var cart := preload("res://scripts/welding/welder_cart.gd").new()
	cart.position.y = .008
	root.add_child(cart)
	await frames(60)
	check(cart.mass == 156 and cart.parked and absf(cart.position.y) < .01, "Cart settles on its wheels")
	check(cart._torch.visible and cart.dock_position().distance_to(cart._torch.to_global(Vector3(0,0,.25))) < .001, "Handpiece tether terminates in dock")
	cart.held = true
	check(not cart._torch.visible, "Withdrawn tool leaves empty rest")
	cart.held = false
	actor.position.z = 1.08
	cart.set_handle(true,actor)
	for i in 120:
		actor.position.z -= .02
		await physics_frame
	await frames(56)
	var pushed := -cart.position.z
	check(cart.handling and not cart.parked and pushed > 1.6, "Manual push releases brake and rolls forward")
	check(absf(cart._wheels[0].rotation.x) > .01 and absf(cart._forks[0].rotation.y)<.001, "Fixed rear wheels roll without steering")
	for i in 90:
		actor.position.z += .02
		await physics_frame
	check(absf(cart._forks[2].rotation.y)>2.5 and absf(cart._forks[3].rotation.y)>2.5,"Front casters reverse their trail")
	await frames(56)
	var pulled := cart.position.z+pushed
	check(cart.handling and pulled > 1.2, "Reverse pull")
	for i in 72:
		actor.position.x += .014
		actor.position.z += .006
		await physics_frame
	var turn := absf(cart.rotation.y)
	check(turn > .2 and cart.handling and cart.global_basis.y.y>.98, "Handle force turns the cart around its rear axle")
	cart.parked = true
	await frames(65)
	check(not cart.handling and cart.linear_velocity.length()<.01, "Brake releases handle and brings cart to rest")
	var start := cart.position
	for i in 60:
		cart.apply_central_force(Vector3(80,0,0))
		await physics_frame
	var shift := cart.position.distance_to(start)
	check(shift < .05,"Park resists incidental contact")
	cart.parked = false
	cart.set_handle(true,actor)
	actor.position += Vector3.RIGHT*5
	await frames(3)
	check(not cart.handling and cart.linear_velocity.length() < .5,"Handle lets go beyond reach without launch")
	# Exercise snap turns while reversing. Keep all input at ordinary walking
	# speed and measure the lowest up vector through the complete maneuver.
	actor.global_transform = Transform3D(cart.global_basis, cart.to_global(Vector3(0,0,1.08)))
	cart.set_handle(true,actor)
	var min_up := 1.0
	var retained := true
	for direction: Vector3 in [Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK]:
		for i in 34:
			actor.position += actor.basis * direction * (1.35/60.0)
			await physics_frame
			min_up = minf(min_up,cart.global_basis.y.y)
			retained = retained and cart.handling
	check(retained and min_up > .99, "Sudden direction changes retain grip and wheel support")
	cart.parked = true
	await frames(90)
	# A lateral impact near the lid must retain the ability to overturn LF-01.
	cart.apply_impulse(cart.global_basis.x*195,cart.global_basis.y*.79)
	var tipped := false
	for i in 180:
		await physics_frame
		tipped = tipped or cart.global_basis.y.y < .20
	check(tipped and absf(cart.global_basis.y.y)<.3,"A sufficient high impact tips the cart onto its housing")
	var slide_start := cart.global_position
	cart.parked = false
	cart.linear_velocity = Vector3.BACK * 2.0
	cart.angular_velocity = Vector3.UP * .75
	await frames(150)
	var travel := cart.global_position.distance_to(slide_start)
	print("Snap turn min up %.4f · grip %s · tipped %s · housing slide %.3f m · end speed %.3f m/s · spin %.3f rad/s · up %.4f" % [min_up,retained,tipped,travel,cart.linear_velocity.length(),cart.angular_velocity.length(),cart.global_basis.y.y])
	check(travel > .05 and travel < 1.0 and cart.linear_velocity.length() < .05 and cart.angular_velocity.length() < .05, "Housing contact slows translation and rotation with brake released")
	# Right the same machine with an external lifting moment. No pose reset.
	cart.apply_torque_impulse(cart.global_basis.y.cross(Vector3.UP).normalized()*114.0)
	await frames(180)
	actor.global_transform = Transform3D(cart.global_basis, cart.to_global(Vector3(0,0,1.08)))
	var origin := cart.global_position
	cart.set_handle(true,actor)
	for i in 80:
		actor.position -= actor.basis.z*.02
		await physics_frame
	check(cart.handling and cart.global_basis.y.y>.98 and (origin-cart.global_position).dot(actor.basis.z) > .8,"Recovered cart rolls normally")
	print("Cart push %.3f m, pull %.3f m, turn %.1f deg, parked drift under 80 N %.4f m" % [pushed,pulled,rad_to_deg(turn),shift])
	print("RD-029A welder cart: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
