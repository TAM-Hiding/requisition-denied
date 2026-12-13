extends "res://tests/validate_moving_platforms.gd"
## Interactive developer fixture. Run in disposable user data; F4 resets the
## physical examples, F10 changes only Otis and the loose test member.
var rail: StaticBody3D
var loose: InteractableObject
var label: Label
var gravity_on := false
var free_station := false

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	actor = facility.get_node("Otis")
	hall = facility.get_node("EngineeringTestHall")
	await frames(8)
	rail = StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var profile := BoxShape3D.new()
	profile.size = Vector3(2.5, 0.10, 0.10)
	collision.shape = profile
	rail.add_child(collision)
	hall.add_child(rail)
	rail.position = PAD + Vector3.UP * 2.35
	draw_member(rail, profile.size, Color("cba04a"))
	loose = new_stock("Floating channel", Vector3(1.4, 0.12, 0.14), 28, PAD + Vector3(3, 2.35, 0))
	draw_member(loose, Vector3(1.4, 0.12, 0.14), Color("77a5ab"))
	var overlay := CanvasLayer.new()
	facility.add_child(overlay)
	label = Label.new()
	overlay.add_child(label)
	label.position = Vector2(18, 45)
	root.window_input.connect(handle_key)
	reset_station()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if "--verify" in OS.get_cmdline_user_args():
		await frames(2)
		check(actor.physical_grip.begin(actor.target_hit(false)), "Fixed rail reachable at zero gravity")
		set_gravity(true)
		await frames(55)
		check(actor.physical_grip.active and not actor.is_on_floor(), "Gravity restoration leaves both hands on the fixed rail")
		free_station = true
		reset_station()
		await frames(2)
		check(actor.physical_grip.begin(actor.target_hit(false)), "Floating channel reachable after reset")
		var before := loose.global_position.y
		set_gravity(true)
		await frames(15)
		check(loose.global_position.y < before - 0.1, "Unsupported stock falls together with the operator")
		facility.queue_free()
		await frames(2)
		print("RD-024 interactive gravity fixture: %d checks, %d failures" % [checks,failures])
		quit(int(failures > 0))

func draw_member(body: PhysicsBody3D, size: Vector3, color: Color) -> void:
	var model := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = 0.55
	mesh.material = material
	model.mesh = mesh
	body.add_child(model)

func reset_station() -> void:
	actor.physical_grip.release()
	actor.physical_grip.airborne_release = true
	loose.global_position = hall.to_global(PAD + Vector3(3, 2.35, 0))
	loose.global_basis = Basis.IDENTITY
	loose.linear_velocity = Vector3.ZERO
	loose.angular_velocity = Vector3.ZERO
	facility.fastening.sync_body_transform(loose)
	var point := loose.global_position if free_station else rail.global_position
	actor.global_position = point + Vector3(0, -1.48, 0.47)
	actor.global_basis = Basis.IDENTITY
	actor.velocity = Vector3.ZERO
	facility.fastening.sync_body_transform(actor)
	actor.camera.look_at(point)
	set_gravity(false)

func set_gravity(enabled: bool) -> void:
	gravity_on = enabled
	actor.gravity = 9.8 if enabled else 0.0
	loose.gravity_scale = 1.0 if enabled else 0.0
	loose.sleeping = false
	label.text = "%s  ·  %s\nHold G to grip  ·  F10 gravity  ·  F4 reset at other member" % [
		"Floating channel" if free_station else "Fixed handrail", "Gravity on" if enabled else "Zero gravity"]

func handle_key(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F10:
			set_gravity(not gravity_on)
		elif event.physical_keycode == KEY_F4:
			free_station = not free_station
			reset_station()
