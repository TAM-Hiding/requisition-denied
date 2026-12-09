extends SceneTree
## Exercise the event boundary between G and Escape with real articles and physics.
class HeadlessLocomotion extends OtisLocomotion:
	func input_active() -> bool:
		return actor.controls_enabled

var f: Node3D
var otis: OtisController
var placement: PrecisionPlacement
var ui: Node
var failures := 0
var checks := 0
var metrics := {}
var filming := false
var caption: Label
const CENTER := Vector3(2, 0.65, 2)

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)

func article(recipe: Dictionary, position: Vector3) -> InteractableObject:
	var supply: ScrapSupply = f.scrap_supply
	var body := supply.create_article(recipe, supply.next_id, Transform3D(Basis.IDENTITY, position))
	body.gravity_scale = 0
	return body

func hold(body: InteractableObject, y: float) -> bool:
	await frames(3)
	otis.camera.look_at(body.global_position + Vector3.UP * y)
	if not placement.begin_world(body):
		check(false, "Grip: " + placement.last_grab_feedback)
		return false
	placement.pin_workpiece()
	return true

func stage(text: String) -> void:
	if filming:
		caption.text = text
		await frames(125)

func obstructed(label: String, body: InteractableObject, height: float, bars: int) -> void:
	if not await hold(body, height): return
	if filming:
		var camera := Camera3D.new()
		f.add_child(camera)
		camera.fov = 43
		camera.global_position = CENTER + Vector3(.68,.24,.86)
		camera.look_at(CENTER + Vector3.UP*.09)
		camera.make_current()
	var supports: Array[InteractableObject] = []
	for index in bars:
		var beam := article(f.scrap_supply.catalog[0], CENTER + Vector3(0, .40, (index - .5) * .10))
		beam.freeze = true
		supports.append(beam)
	await stage("Wheel held   ·   crossmember above")
	for beam in supports:
		beam.global_position.y = CENTER.y + height
		f.fastening.sync_body_transform(beam)
	placement.alignment.mode = PlacementAlignment.Mode.FACE
	placement.alignment.target = supports[0]
	placement.set_rotating(true)
	placement.rotate_from_mouse(Vector2(12, 8))
	key(KEY_G)
	check(placement.is_grabbing() and placement.last_grab_feedback.contains("blocked"), label + " rejects G when obstructed")
	if filming: placement.set_physics_process(false)
	await stage("G   ·   placement blocked by crossmember")
	var pose := body.global_transform
	key(KEY_ESCAPE)
	placement.set_physics_process(true)
	check(not placement.is_grabbing() and not placement.is_active() and not placement.rotating and placement._pending_turns.is_empty(), label + " exits grab and rotation")
	check(placement.alignment.mode == PlacementAlignment.Mode.FREE and placement.alignment.target == null and placement._world_anchor == null, label + " clears mating and pin")
	check(body.support_carrier == null and not body.freeze and body.collision_layer == 1 and body.collision_mask == 1 and body.state == InteractableObject.State.WORLD, label + " restores body and collisions")
	check(body.global_position.distance_to(pose.origin) <= PlacementClearance.PICKUP_LIMIT + .00001 and body.linear_velocity.is_zero_approx(), label + " bounded immediate handoff")
	var peak := 0.0
	for i in 12:
		await physics_frame
		peak = maxf(peak, body.linear_velocity.length())
	metrics[label] = {"peak_mps": peak, "travel_after_12_ticks_m": body.global_position.distance_to(pose.origin)}
	check(peak < 2.0 and body.global_position.distance_to(pose.origin) < .18, label + " settles near obstruction")
	check(ui.crane_context_ready() and otis.equipment.workshop.ready_to_transfer(), label + " restores crane and equipment input")
	await stage("Esc   ·   wheel released   ·   controls available")
	if label == "wheel" and not filming:
		check(WorldPersistence.save(f, "user://trapped_wheel_test.json").ok, "Save eligible with released wheel still trapped")
	for beam in supports: beam.queue_free()
	await frames(3)
	if not filming:
		otis.camera.look_at(body.global_position + Vector3.UP * height)
		check(placement.begin_world(body), label + " can be handled after clearing crossmembers")
		key(KEY_ESCAPE)
	body.queue_free()
	await frames(3)

func incoming_support() -> void:
	var wheel := article(VehicleCatalog.by_recipe("veh_wheel_1_left"), CENTER)
	if not await hold(wheel, .06): return
	var bar := article(f.scrap_supply.catalog[0], CENTER + Vector3.UP*.55)
	bar.linear_velocity = Vector3.DOWN * .8
	var blocked := false
	for tick in 55:
		await physics_frame
		if placement.is_grabbing() and not placement._clearance.release_clear(wheel.global_transform):
			blocked = true
			break
	check(blocked and bar.linear_velocity.y < -.1, "Dynamic stock entered the held wheel under its own velocity")
	if blocked:
		key(KEY_G)
		check(placement.is_grabbing() and not placement.valid, "Moving crossmember blocks G")
	key(KEY_ESCAPE)
	check(not placement.is_active() and not wheel.freeze and bar.linear_velocity.y < 0, "Escape leaves the moving crossmember under native physics")
	wheel.queue_free()
	bar.queue_free()
	await frames(3)

func gravity_after_obstruction() -> void:
	var wheel := article(VehicleCatalog.by_recipe("veh_wheel_1_left"), CENTER)
	if not await hold(wheel, .06): return
	var block := article(f.scrap_supply.catalog[0], CENTER + Vector3.UP * .06)
	block.freeze = true
	f.fastening.sync_body_transform(block)
	wheel.gravity_scale = 1
	check(not placement.confirm(), "Gravity-loaded trapped wheel blocks G")
	key(KEY_ESCAPE)
	var height := wheel.global_position.y
	block.queue_free()
	await frames(45)
	check(wheel.global_position.y < height - .25 and not wheel.freeze,
		"Removing the obstruction restores gravity without an extra operator nudge")
	wheel.queue_free()
	await frames(3)

func topology() -> void:
	var body := article(VehicleCatalog.by_recipe("veh_wheel_1_left"), CENTER)
	if not await hold(body, .06): return
	var anchor := StaticBody3D.new()
	f.add_child(anchor)
	anchor.global_position = CENTER
	# A topology notification can arrive ahead of the placement tick. Build
	# the real graph with a fixed root, then simulate later disconnection.
	var edge := FastenerConnection.new()
	edge.a = body
	edge.b = anchor
	f.fastening.connections.append(edge)
	f.fastening.rebuild()
	check(body.assembly_root() == anchor, "Grip replaced by an anchored solver root")
	key(KEY_ESCAPE)
	check(not placement.is_active() and body.fastened and body.freeze and body.collision_layer == 0 and body.collision_mask == 0, "Cancel preserves the anchored compound")
	f.fastening.connections.erase(edge)
	f.fastening.rebuild()
	check(not body.fastened and not body.freeze and body.collision_layer == 1 and body.collision_mask == 1, "Disconnected follower regains world collision")
	anchor.queue_free()
	body.queue_free()
	await frames(3)
	var doomed := article(VehicleCatalog.by_recipe("veh_battery_1"), CENTER)
	if not await hold(doomed, .07): return
	placement.set_rotating(true)
	doomed.queue_free()
	await frames(3)
	check(not placement.is_active() and not placement.rotating and placement._clearance == null and placement._world_anchor == null, "Destroyed workpiece drops stale input state")

func equipment_and_crane() -> void:
	var hall: Node3D = f.get_node("EngineeringTestHall")
	otis.global_position = hall.to_global(Vector3(-.3, .04, 4.4))
	otis.velocity = Vector3.ZERO
	await frames(8)
	var pendant: InteractableObject = f.crane_remote
	check(otis.equipment.pick_up(pendant).ok and otis.equipment.held_item() == pendant, "Equip the crane pendant after cancellation")
	key(KEY_V)
	check(ui.crane_control.active(), "V connects the crane pendant")
	var crane: BridgeCrane = f.overhead_crane
	var start := crane.suspension.target
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	root.push_input(wheel, true)
	check(not is_equal_approx(crane.suspension.target, start), "Connected crane can hoist")
	key(KEY_V)
	key(KEY_1)
	check(otis.equipment.held_item() == null, "Ordinary equipment hotkey stows the pendant")
	check(WorldPersistence.save(f, "user://grab_cancel_test.json").ok, "Eligible facility can be saved")

func run() -> void:
	f = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(f)
	current_scene = f
	otis = f.get_node("Otis")
	placement = otis.placement
	ui = f.get_node("InteractionUI")
	if DisplayServer.get_name() == "headless":
		otis.remove_child(otis.locomotion)
		otis.locomotion.free()
		otis.locomotion = HeadlessLocomotion.new()
		otis.add_child(otis.locomotion)
		otis.locomotion.feedback.connect(ui.show_feedback)
	await frames(10)
	otis.global_position = CENTER + Vector3(0, -.62, 1.65)
	filming = OS.get_cmdline_user_args().has("--film")
	if filming:
		otis.camera.fov = 43
		var overlay := CanvasLayer.new()
		overlay.layer = 90
		f.add_child(overlay)
		caption = Label.new()
		overlay.add_child(caption)
		caption.position = Vector2(32, 102)
		caption.add_theme_font_size_override("font_size", 27)
		caption.add_theme_constant_override("outline_size", 6)
	check(is_equal_approx(AndroidChassis.NOMINAL[AndroidChassis.Attribute.LIFT_KG], 75), "Accepted lift capacity stays 75 kg")
	await obstructed("wheel", article(VehicleCatalog.by_recipe("veh_wheel_1_left"), CENTER), .06, 1)
	if not filming:
		await obstructed("plate", article(f.scrap_supply.catalog[16], CENTER), 0, 2)
		await obstructed("battery", article(VehicleCatalog.by_recipe("veh_battery_1"), CENTER), .07, 2)
		await incoming_support()
		await gravity_after_obstruction()
		await topology()
		await equipment_and_crane()
	print("Grab cancellation: %d checks, %d failures; %s" % [checks, failures, JSON.stringify(metrics)])
	quit(1 if failures else 0)
