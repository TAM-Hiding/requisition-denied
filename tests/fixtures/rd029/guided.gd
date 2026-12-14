extends "res://tests/fixtures/rd029/handpiece.gd"
## Two accessible junctions with the perpendicular seam in plain sight.
## Aim through the real camera, keeping the same trigger down round the corner.
var actor: OtisController
var tool: FusionTool
var hud: TestHUD

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready:
		await physics_frame
	actor = world.get_node("Otis")
	tool = world.fusion
	hud = TestHUD.new()
	root.add_child(hud)
	for label in [hud.prompt,hud.tool_readout,hud.help]:
		hud.add_child(label)
	world.get_node("InteractionUI").set_physics_process(false)
	actor.set_physics_process(false)
	world.welder.freeze = true
	world.welder.global_position = center + Vector3(2,-.5,1.5)
	world.welder.held = true
	var header := article("square_tube_400mm",Vector3(0,-.045,-.045))
	var stem := article("square_tube_400mm",Vector3(0,-.045,.20),Basis(Vector3.UP,-PI/2))
	await physics_frame
	await corner("Square tube T",header,stem,Vector3(.045,0,0),Vector3.DOWN)
	center.z += 2
	var base := article("flat_plate_500mm",Vector3.DOWN*.009)
	var block := article("solid_block_130mm",Vector3.UP*.0425)
	await physics_frame
	await corner("Outside corner",base,block,Vector3(.065,0,.065),Vector3.FORWARD)
	hud.queue_free()
	world.queue_free()
	await physics_frame
	print("RD-029A guided corners: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func aim(at: Vector3) -> void:
	actor.camera.look_at(center+at)
	tool.tick(hud,actor.target_hit(),1.0/60)

func lengths(group: FastenerConnection) -> Vector2:
	var total := Vector2.ZERO
	for bead in group.welds:
		var line := bead.a.global_basis * (bead.end - bead.start)
		total.x += absf(line.x)
		total.y += line.slide(Vector3.RIGHT).length()
	return total * 1000.0

func corner(label: String, first: PhysicsBody3D, second: PhysicsBody3D, end: Vector3, turn: Vector3) -> void:
	actor.camera.global_position = center + Vector3(.65,.64,.65)
	var start := end - Vector3.RIGHT*.072
	tool.route(action("tool_primary"),hud)
	aim(start)
	var group: FastenerConnection = world.fastening.between(first,second)
	check(group != null, label + " first tack " + tool.message)
	if group == null:
		tool.route(action("tool_primary",false),hud)
		return
	check(absf(lengths(group).x-6.0)<.01, label+" starts with a 6 mm horizontal tack")
	await physics_frame
	# The cursor travels 360 mm/s. The credited advance must stay below
	# 50 mm/s even as the cursor rounds the corner after 0.2 s.
	for i in range(1,13):
		aim(start+Vector3.RIGHT*i*.006)
	var fast := lengths(group)
	check(fast.x > 6.0 and fast.x <= 16.01 and fast.y < .01, label+" rapid drag speed "+str(fast))
	for i in range(1,15):
		aim(end+turn*i*.006)
	var turned := lengths(group)
	check(turned.x > fast.x and turned.x <= 27.68 and turned.y < .01, label+" retain original axis "+str(turned))
	for i in 100:
		aim(end+turn*.065)
	var done := lengths(group)
	print(label," mm along/across at 0.2s ",fast,", 0.433s ",turned,", 2.1s ",done)
	check(absf(done.x-75.0)<.1 and done.y < .01, label+" complete only the horizontal run "+tool.message)
	check(tool.terminated and not tool.firing and "SEAM COMPLETE" in tool.message.to_upper(), label+" latch endpoint "+tool.message)
	var before: int = world.fastening.next_weld
	for i in range(1,10):
		aim(end+turn*i*.005)
	check(tool.terminated and not tool.firing and world.fastening.next_weld == before, label+" held trigger cannot transfer")
	tool.route(action("tool_primary",false),hud)
	tool.route(action("tool_primary"),hud)
	aim(end+turn*.04)
	var restarted := lengths(group)
	check(tool.firing and not tool.terminated and absf(restarted.y-6.0)<.01 and absf(restarted.x-done.x)<.01,
		label+" new trigger acquires perpendicular seam "+tool.message+" "+str(restarted))
	tool.route(action("tool_primary",false),hud)
	# Start again on the original tack. Translate the entire assembly
	# and camera together. The stroke remains fixed to the material.
	tool.route(action("tool_primary"),hud)
	aim(start)
	var body: PhysicsBody3D = world.fastening.physics_root(first)
	var shift := Vector3(.04,.015,-.03)
	body.global_position += shift
	world.fastening.sync_body_transform(body)
	actor.camera.global_position += shift
	aim(start+shift)
	check(tool.target.distance_to(center+start+shift)<.0001 and lengths(group).distance_to(restarted)<.01,
		label+" retained material coordinates after motion "+tool.message)
	var other := end.bounce(Vector3.RIGHT)
	for i in 90:
		aim(other+shift)
	var full := lengths(group)
	check(tool.terminated and "SEAM COMPLETE" in tool.message.to_upper(), label+" reverse endpoint "+tool.message)
	check(absf(full.x-end.x*2000.0)<.1 and absf(full.y-restarted.y)<.01,
		label+" both ends covered exactly once "+str(full))
	tool.route(action("tool_primary",false),hud)
