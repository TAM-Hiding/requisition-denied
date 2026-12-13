extends "res://tests/fixtures/rd026/benchmark.gd"
## Matched cameras and repeatable input-driven walkthroughs for graphical review.
const EXTRA_VIEWS := {
	"hall": [Vector3(0, 1.65, 3.6), Vector3(-1.6, 3.5, 22.5), 70.0],
	"reverse": [Vector3(4.6, 1.72, 22.6), Vector3(-3.1, 2.0, 8.0), 64.0],
	"machine": [Vector3(-6.35, 1.48, 13.17), Vector3(-8.3, 1.46, 15.3), 61.0],
	"overhead": [Vector3(5.8, 6.62, 16.45), Vector3(8.76, 7.07, 21.8), 72.0],
	"otis": [Vector3(-4.52, 1.41, 14.95), Vector3(-6.16, 1.05, 14.63), 54.0],
}

func render() -> void:
	var args := OS.get_cmdline_user_args()
	if "--movie-flight" in args:
		await record_flight()
		return
	if "--movie-walk" in args:
		await record_walk()
		return
	await super.render()
	var camera := get_root().get_camera_3d()
	var output := OS.get_environment("RD026_CAPTURE")
	if output.is_empty():
		return
	FacilityLighting.apply(facility, "shift")
	for label: String in EXTRA_VIEWS:
		var view: Array = EXTRA_VIEWS[label]
		camera.position = view[0]
		camera.fov = view[2]
		camera.look_at(hall.to_global(view[1]))
		await capture(label, output)

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func record_walk() -> void:
	var otis: OtisController = facility.get_node("Otis")
	otis.global_transform = Transform3D(Basis(Vector3.UP, PI), hall.to_global(Vector3(0, 0.02, 4)))
	otis.view_camera.third_person = true
	otis.view_camera.restore_view()
	otis.camera.look_at(hall.to_global(Vector3(-0.8, 2.1, 19.0)))
	await ticks(30)
	var start := otis.global_position
	key(KEY_W, true)
	await ticks(250)
	key(KEY_W, false)
	await ticks(30)
	var distance := otis.global_position.distance_to(start)
	print("RD026A WALK ", distance)
	check(distance > 3.0, "Input moves Otis through the live Hall")

func record_flight() -> void:
	var probe: ObservationProbe = facility.scrap_supply.dispense_probe()
	check(is_instance_valid(probe), "Issue an ordinary probe")
	if not is_instance_valid(probe):
		return
	probe.global_transform = Transform3D(Basis.IDENTITY, hall.to_global(Vector3(-3.2, 2.35, 24.0)))
	facility.fastening.sync_body_transform(probe)
	var ui := facility.get_node("InteractionUI")
	ui.application_focused = true
	var remote: ProbeRemote = ui.probe_remote
	check(remote.start(probe), "Enter gameplay Remote Pilot")
	if not remote.active():
		return
	remote.aim = Basis.looking_at(Vector3(-0.04, 0.005, -1).normalized()).get_rotation_quaternion()
	await ticks(55)
	var start := probe.global_position
	key(KEY_W, true)
	key(KEY_SHIFT, true)
	var peak := 0.0
	for i in 77:
		await physics_frame
		peak = maxf(peak, probe.linear_velocity.length())
	key(KEY_SHIFT, false)
	key(KEY_W, false)
	await ticks(47)
	check(peak > 15.0 and probe.global_position.distance_to(start) > 11.0, "Boost traverses the live Hall")
	# Pause at the end while the pilot can inspect the equipment to the left.
	remote.aim = Basis.looking_at(Vector3(-1.0, 0.17, 0.14).normalized()).get_rotation_quaternion()
	await ticks(55)
	print("RD026A BOOST ", JSON.stringify({"peak_mps":peak,"travel_m":probe.global_position.distance_to(start),"stop_mps":probe.linear_velocity.length()}))
	remote.finish()
	await ticks(15)
