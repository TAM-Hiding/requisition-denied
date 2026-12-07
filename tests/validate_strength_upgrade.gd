extends SceneTree
## Real rack articles and Jolt contacts, plus an opt-in desktop capture.
var failures := 0
var checks := 0
var actor: OtisController
var supply: ScrapSupply
var facility: Node3D
const START := Vector3(2.2,0.035,2.0)

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	supply = facility.get("scrap_supply")
	actor = facility.get_node("Otis")
	actor.chassis = AndroidChassis.new()
	actor.global_position = START + Vector3.BACK * 1.5
	await frames(6)
	if OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name() != "headless":
		await exercise(supply.catalog[16],true,"Chassis plate",true)
		facility.queue_free()
		await frames(2)
		quit(1 if failures else 0)
		return
	await exercise(VehicleCatalog.by_recipe("veh_battery_3"),false,"74 kg battery with standard tools")
	var socket := actor.equipment.workshop.thigh_socket
	for item in socket.storage.items():
		check(actor.equipment.workshop.retrieve_to_hand(socket,item).is_empty() and actor.equipment.drop().ok, "Unload installed tooling through its ordinary holster")
		item.global_position = Vector3(-3,0.3,3)
	var raw := [37.5,4.0,18.0,400.0,78.6,1.0]
	var migrated := AndroidChassis.decode_build(raw, 1)
	check(is_equal_approx(migrated[0],72.65625) and migrated[3] == 1450 and migrated[4] == 78.6,
		"Released chassis keeps manufacturing percentile, mass and mobility on upgrade")
	check(AndroidChassis.decode_build(Array(migrated), 2) == migrated and AndroidChassis.decode_build(raw, 2).is_empty(),
		"New strength saves restore exactly once and reject an old actuator marked as current")
	check(AndroidChassis.decode_build(raw, 1.5).is_empty() and AndroidChassis.decode_build([20,4,18,400,80,1],1).is_empty(),
		"Unsupported fractional revisions and outside-tolerance builds reject")
	var chassis := actor.chassis
	check(chassis.base(AndroidChassis.Attribute.LIFT_KG) == 75 and actor.body_mass_kg == 80, "Nominal strength and physical body mass are independent")
	check(is_equal_approx(chassis.available_lift(12),63) and chassis.available_lift(0,1.5) < 55,
		"Equipment and end leverage reduce free handling capacity")
	chassis.set_contribution(&"damaged_actuator",{AndroidChassis.Attribute.LIFT_KG:-8.0})
	check(chassis.available_lift(12) == 55 and actor.body_mass_kg == 80,"Reduced actuator performance leaves loading mass untouched")
	chassis.set_contribution(&"damaged_actuator",{})
	for mass: float in [15.0,35.0,55.0,75.0]:
		var data := VehicleCatalog.by_recipe("veh_battery_1").duplicate(true)
		data.mass = mass
		await exercise(data, mass < 75, "Calibration %.0f kg" % mass)
	for id: String in ["veh_wheel_1_left","veh_wheel_2_left","veh_wheel_3_left","veh_battery_1","veh_battery_2","veh_battery_3"]:
		await exercise(VehicleCatalog.by_recipe(id),true,id)
	await exercise(supply.catalog[16],true,"Chassis plate")
	await end_grip_test()
	var stock := VehicleCatalog.by_recipe("veh_battery_1").duplicate(true)
	stock.mass = 95
	var heavy := make_part(stock)
	await frames(15)
	aim(heavy)
	var original := heavy.global_position
	check(actor.placement.begin_world(heavy) and actor.placement.is_supported_grab(),"95 kg remains floor supported")
	actor.camera.look_at(original + Vector3.FORWARD * 0.85)
	actor.placement.distance += 0.45
	await frames(80)
	var away := heavy.global_position
	actor.camera.look_at(original + Vector3.BACK * 0.4)
	actor.placement.distance -= 0.75
	await frames(80)
	print("FLOOR 95 kg · push %.3f m · pull %.3f m · vertical %.3f m"%[original.z-away.z, heavy.global_position.z-away.z,absf(heavy.global_position.y-original.y)])
	check(original.z-away.z > 0.12 and heavy.global_position.z-away.z > 0.12 and absf(heavy.global_position.y-original.y)<0.035,
		"Deliberate push and pull move stock along floor with gravity and friction")
	var escape := InputEventKey.new()
	escape.physical_keycode = KEY_ESCAPE
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	check(not actor.placement.is_active() and heavy.state == InteractableObject.State.WORLD
		and not heavy.freeze and is_inf(heavy.move_force_newtons) and heavy.move_speed_scale == 1.0,
		"Escape abandons a floor-supported drag and restores the ordinary force controls")
	heavy.mass = 400
	aim(heavy)
	check(not actor.placement.begin_world(heavy) and not heavy.freeze and actor.placement.last_grab_feedback.contains("crane"),
		"Major structural load remains a mechanical lift")
	facility.queue_free()
	await frames(2)
	print("RD-022A strength: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func end_grip_test() -> void:
	var data := supply.catalog[27].duplicate(true)
	data.mass = 55.0
	var part := supply.create_article(data,supply.next_id,Transform3D(Basis.IDENTITY,Vector3(0.8,0.06,2.0)))
	actor.global_position = Vector3(3.0,0.03,3.2)
	await frames(28)
	actor.camera.look_at(part.to_global(Vector3(2.2,0,0)))
	check(actor.placement.begin_world(part) and actor.placement.is_supported_grab(),
		"End-on grip of a 55 kg, 6.096 m test bar requires floor support")
	actor.placement.cancel()
	actor.global_position = Vector3(0.8,0.03,3.2)
	await frames(4)
	actor.camera.look_at(part.global_position)
	check(actor.placement.begin_world(part) and not actor.placement.is_supported_grab(),
		"Center grip of the same bar uses the full lift margin")
	actor.placement.cancel()
	part.queue_free()
	actor.global_position = START + Vector3.BACK * 1.5
	await frames(5)

func make_part(data: Dictionary) -> InteractableObject:
	var bottom: float = maxf(data.get("wheel_radius",0.0),data.size.y * 0.5)
	return supply.create_article(data,supply.next_id,Transform3D(Basis.IDENTITY, START + Vector3.UP * bottom))

func aim(part: InteractableObject) -> void:
	var point := part.to_global(part.definition.properties.get(&"center_of_mass_local",Vector3.ZERO))
	actor.camera.look_at(point)

func exercise(data: Dictionary, expect_lift: bool, label: String, photograph := false) -> void:
	var part := make_part(data)
	await frames(25)
	aim(part)
	var initial := part.global_position
	var grabbed := actor.placement.begin_world(part)
	var lifted := grabbed and not actor.placement.is_supported_grab()
	check(grabbed and lifted == expect_lift, "%s handling mode: %s" % [label,actor.placement.last_grab_feedback])
	if lifted:
		actor.camera.look_at(initial + Vector3.UP * 0.8)
		await frames(25)
		var rise := part.global_position.y - initial.y
		var capacity := actor.placement.manipulation_capacity()
		var response := PrecisionPlacement.response_factor(part.mass,capacity)
		print("HANDLE %s · %.2f kg · free %.2f kg · response %.3f · rise %.3f m"%[label,part.mass,capacity,response,rise])
		check(rise > 0.30 and part.freeze, "%s physically rises in the placement solver"%label)
		if photograph and OS.get_cmdline_user_args().has("--capture") and DisplayServer.get_name() != "headless":
			await photograph_plate(part)
	actor.placement.cancel()
	part.queue_free()
	await frames(4)

func photograph_plate(part: InteractableObject) -> void:
	actor.placement.set_rotating(true)
	actor.placement.rotate_from_mouse(Vector2(28,-57))
	await frames(15)
	actor.placement.set_rotating(false)
	actor.view_camera.set_orbiting(true)
	# Frame both ends of the active two-metre grab for the document.
	actor.set_physics_process(false)
	var camera := actor.view_camera
	var focus := (actor.global_position + Vector3.UP * 1.0 + part.global_position) * 0.5
	camera.global_position = focus + Vector3(2.3,1.25,-1.2)
	camera.look_at(focus)
	camera.fov = 53.0
	camera.make_current()
	await frames(8)
	await RenderingServer.frame_post_draw
	var path := "res://docs/rd022a/plate-handling.webp"
	check(part.global_position.y > 0.3 and root.get_texture().get_image().save_webp(path,0.9) == OK, "Capture actual Otis and plate under manipulation")
	actor.set_physics_process(true)
	actor.view_camera.set_orbiting(false)
