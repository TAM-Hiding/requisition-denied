extends "res://tests/fixtures/rd029/seam.gd"
## Exercise normal key routing, camera and nozzle casts. Headless display
## servers cannot capture the mouse, so supply that single HUD gate here.
class TestHUD extends CanvasLayer:
	var prompt := Label.new()
	var tool_readout := Label.new()
	var help := Label.new()
	var menu_open := false
	var feedback := ""
	func gameplay_input_allowed() -> bool: return true
	func show_feedback(text: String) -> void: feedback = text
	func cancel_hold() -> void: pass

func action(name: StringName, down := true) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = name
	event.pressed = down
	return event

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready:
		await physics_frame
	var actor: OtisController = world.get_node("Otis")
	var cart: WelderCart = world.welder
	var tool: FusionTool = world.fusion
	var hud := TestHUD.new()
	root.add_child(hud)
	for label in [hud.prompt,hud.tool_readout,hud.help]:
		hud.add_child(label)
	var ui := world.get_node("InteractionUI")
	ui.set_physics_process(false)
	actor.set_physics_process(false)
	actor.global_position = cart.global_position + Vector3(0,0,1.2)
	actor.camera.look_at(cart.to_global(Vector3(0,.6,0)))
	check(tool.route(action("interact"),hud) and cart.held, "Retrieve handpiece from the parked cart")
	tool.release()
	var grip := InputEventKey.new()
	grip.physical_keycode = KEY_G
	grip.pressed = true
	check(tool.route(grip,hud) and cart.handling and not cart.parked, "Take the handle, brake off")
	tool.route(action("interact"),hud)
	check(not cart.held and not cart.handling and not cart.parked, "Release handle independently")
	check(tool.route(action("interact"),hud) and cart.held and not cart.parked,"Take tool immediately, no automatic brake")
	tool.route(action("tool_secondary_aim"),hud)
	actor._physics_process(.1)
	check(actor.fusion_aiming and is_equal_approx(actor.camera.fov,actor.camera_fov-10.0),"RMB uses precision FOV transition")
	actor._physics_process(.1)
	check(is_equal_approx(actor.camera.fov,actor.tool_aim_fov),"Reach Uni-Bolt precision FOV")
	tool.route(action("tool_secondary_aim",false),hud)
	actor._physics_process(.2)
	check(not actor.precision_aiming and is_equal_approx(actor.camera.fov,actor.camera_fov),"RMB release restores ordinary view")
	tool.route(action("tool_secondary_aim"),hud)
	center = actor.camera.global_position + Vector3(.9,-.85,0)
	var left := article("flat_plate_500mm",Vector3(-.25,-.009,0))
	var right := article("flat_plate_500mm",Vector3(.25,-.009,0))
	await physics_frame
	var dt := 1.0/60
	var system: FasteningSystem = world.fastening
	actor.camera.look_at(center + Vector3.RIGHT*.004)
	tool.tick(hud,actor.target_hit(),dt)
	check(system.between(left,right)==null and tool.fx._guide.visible, "Guide alone deposits nothing")
	tool.route(action("tool_primary"),hud)
	tool.tick(hud,actor.target_hit(),dt)
	var group := system.between(left,right)
	check(group != null and tool.firing, "Tack by crosshair: "+tool.message)
	if group:
		var tack := group.welds[0].strength()*WeldSegment.INCH/100.0
		print("First tack %.6f mm" % (tack*1000))
		check(group.welds.size()==1 and absf(tack-.006)<.000005, "A tack deposits 6 mm within 5 microns")
		for i in 12:
			tool.tick(hud,actor.target_hit(),dt)
		check(group.welds.size()==1, "Stationary handpiece adds no deposit")
		for i in range(1,11):
			actor.camera.look_at(center+Vector3(.004,0,i*.005))
			tool.tick(hud,actor.target_hit(),dt)
		check(absf(tool.last.cursor - tool.last.requested) < .051 and not tool.terminated, "Rapid movement retains a bounded target")
		for i in 55:
			tool.tick(hud,actor.target_hit(),dt)
		var length := 0.0
		for bead in group.welds:
			length += bead.start.distance_to(bead.end)
		check(absf(length-.053)<.0002,"Continuous stroke is clipped to uncovered material %.5f" % length)
		tool.route(action("tool_primary",false),hud)
		actor.camera.look_at(center+Vector3(.004,0,.12))
		tool.tick(hud,actor.target_hit(),dt)
		check(not tool.firing and tool.last.is_empty(), "Release interrupts fusion")
		var serial := system.next_weld
		tool.route(action("tool_primary"),hud)
		tool.tick(hud,actor.target_hit(),dt)
		check(system.next_weld == serial+1, "Restart deposits a separate tack")
	check(actor.fusion_aiming and not cart.parked, "Weld and re-tack zoomed without brake")
	ui.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(not tool.trigger and not actor.precision_aiming and not tool.fx._active,"Focus loss resets arc and zoom")
	ui.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	tool.route(action("tool_secondary_aim"),hud)
	check(FusionTool.in_range(Vector3.ZERO, Transform3D(Basis.IDENTITY,Vector3(0,0,5.849))), "Just inside 6.10 m")
	check(not FusionTool.in_range(Vector3.ZERO, Transform3D(Basis.IDENTITY,Vector3(0,0,5.851))), "Just outside 6.10 m")
	actor.global_position += Vector3.RIGHT*8
	tool.tick(hud,actor.target_hit(),dt)
	check(not actor.fusion_aiming and not cart.held and not tool.trigger and not tool.firing and "Whip limit" in hud.feedback,"Whip limit docks and disarms")
	# Follow the Hall trial. Approach the outside lip with a real view ray
	# on a commissioned vehicle, then withdraw its original mounting bolt.
	var jig := VehicleReference.build(world.scrap_supply)
	check(jig.ok, "Deliver the reference vehicle: "+jig.error)
	if jig.ok:
		for i in 24:
			await physics_frame
		var vc: VehicleModule = jig.cluster
		var deck: PhysicsBody3D = jig.plates[0]
		var contact := vc.to_global(Vector3(.125,-.008,-.038))
		cart.global_position = vc.to_global(Vector3(2,-.40,.2))
		await physics_frame
		await physics_frame
		actor.camera.global_position = contact + vc.global_basis * Vector3(.68,.74,0)
		actor.camera.look_at(cart.to_global(Vector3(0,.6,0)))
		check(tool.route(action("interact"),hud) and cart.held, "Retrieve tool beside powered assembly")
		actor.camera.look_at(contact + vc.global_basis.x*.005)
		tool.route(action("tool_primary"),hud)
		tool.tick(hud,actor.target_hit(),dt)
		var mount := system.between(vc,deck)
		check(tool.firing and mount.welds.size()==1, "Fuse VC-1 lip on commissioned reference cart: "+tool.message)
		tool.route(action("interact"),hud)
		check(not cart.held and not tool.trigger, "Manual return to dock")
		check(system.remove(mount.bolts[0]) and world.machines.describe(deck).cluster==vc, "Weld alone retains controller")
	hud.queue_free()
	world.queue_free()
	await physics_frame
	print("RD-029 handpiece: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
