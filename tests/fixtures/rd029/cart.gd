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
	check(cart.mass == 120 and cart.parked and absf(cart.position.y) < .01, "Cart settles on its wheels")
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
	print("Cart push %.3f m, pull %.3f m, turn %.1f deg, parked drift under 80 N %.4f m" % [pushed,pulled,rad_to_deg(turn),shift])
	print("RD-029 welder cart: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
