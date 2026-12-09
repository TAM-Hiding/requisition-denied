extends SceneTree
## Launch headless for physical checks, or with a display and RD026_CAPTURE set
## for matched renders and uncapped frame timings.
const VIEWS := {
	"workshop": [Vector3(-3.6, 1.65, 16.2), Vector3(-8.2, 2.7, 12.8), 61.0],
	"probe": [Vector3(-8.24, 4.52, 14.7), Vector3(-8.67, 4.44, 10.3), 83.0],
}
const SAMPLES := 42
const PROBE_DIAMETER := 0.075
const FACILITY := preload("res://scenes/facility.tscn")

var facility: Node3D
var hall: Node3D
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	facility = FACILITY.instantiate()
	facility.chassis_seed = 42
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	hall = facility.get_node("EngineeringTestHall")
	facility.get_node("InteractionUI").hide()
	FacilityLighting.apply(facility, "shift")
	for i in 6:
		await physics_frame
	if "--check" in OS.get_cmdline_user_args():
		await audit()
	elif DisplayServer.get_name() != "headless":
		await render()
	else:
		check(false, "Use --check with the headless renderer")
	facility.queue_free()
	await process_frame
	print("RD-026 benchmark: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func hit(a: Vector3, b: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(hall.to_global(a), hall.to_global(b), 1)
	return hall.get_world_3d().direct_space_state.intersect_ray(query)

func audit() -> void:
	var duct := hit(Vector3(-7.5, 3.5, 14.1), Vector3(-7.5, 4.15, 14.1))
	check(is_equal_approx(hall.to_local(duct.get("position", Vector3.ZERO)).y, 3.67), "Duct underside is solid at the visible skin")
	var panel := hit(Vector3(-8.32, 2.65, 11.6), Vector3(-9.18, 2.65, 11.6))
	check(str(panel.get("collider")).contains("ServiceStructure"), "Wall cabinet has independent support")
	var pipe := hit(Vector3(-8.46, 4.51, 15.22), Vector3(-8.46, 4.30, 15.22))
	check(absf(hall.to_local(pipe.get("position", Vector3.ZERO)).y - 4.434) < 0.02, "West header collides at pipe radius")
	var tray := hit(Vector3(-8.19, 5.70, 14.12), Vector3(-8.19, 5.20, 14.12))
	check(str(tray.get("collider")).contains("ServiceStructure"), "Ladder tray side is solid")
	var probe_shape := SphereShape3D.new()
	probe_shape.radius = PROBE_DIAMETER / 2
	var sweep := PhysicsShapeQueryParameters3D.new()
	sweep.shape = probe_shape
	sweep.collision_mask = 1
	sweep.transform.origin = hall.to_global(Vector3(-8.46, 4.51, 17.0))
	sweep.motion = Vector3.FORWARD * 3.40
	check(hall.get_world_3d().direct_space_state.cast_motion(sweep)[0] > 0.999, "75 mm envelope clears 3.4 m between headers before the isolation valve")
	var crane: BridgeCrane = facility.overhead_crane
	var bridge_y := crane.rail_height
	var bridge_hit := hit(Vector3(1.0, bridge_y + 0.75, crane.bridge.position), Vector3(1.0, bridge_y, crane.bridge.position))
	check(bridge_hit.get("collider") is AnimatableBody3D, "Bridge flange has a moving collision proxy")
	var hoist_hit := hit(Vector3(crane.trolley.position, bridge_y - 0.62, crane.bridge.position - 0.81),
		Vector3(crane.trolley.position, bridge_y - 0.62, crane.bridge.position))
	check(hoist_hit.get("collider") is AnimatableBody3D, "Hoist enclosure has a moving collision proxy")
	var hook_top := crane.hook.to_global(Vector3(0.16, 0.228, 0))
	var hook_ray := PhysicsRayQueryParameters3D.create(hook_top + Vector3.UP * 0.2, hook_top - Vector3.UP * 0.03, 1)
	var hook_hit := hall.get_world_3d().direct_space_state.intersect_ray(hook_ray)
	check(hook_hit.get("collider") == crane.hook, "Lower block top follows the physical hook without an oversized side lip")
	var probe: ObservationProbe = facility.scrap_supply.dispense_probe()
	check(is_instance_valid(probe), "Deploy the 75 mm probe for the hook trial")
	if not is_instance_valid(probe):
		return
	probe.global_transform = Transform3D(crane.hook.global_basis, crane.hook.to_global(Vector3(-0.10, 0.311, 0)))
	probe.linear_velocity = crane.hook.linear_velocity
	await physics_frame
	await physics_frame
	check(probe.attach_surface(Vector3.DOWN), "OP/01 begins a lower block approach: " + probe.status)
	for i in 75:
		await physics_frame
	check(probe.mode == "surface" and probe.support == crane.hook, "OP/01 lands on the real lower block: %s / %s" % [probe.mode, probe.status])
	var initial := crane.hook.to_local(probe.global_position)
	probe.set_command(crane.hook.global_basis.x, true)
	for i in 47:
		await physics_frame
	probe.set_command(Vector3.ZERO, false)
	var travel := crane.hook.to_local(probe.global_position).x - initial.x
	check(probe.mode == "surface" and probe.support == crane.hook and travel > 0.10,
		"OP/01 walks across the center of the hook block (%.3f m)" % travel)


func render() -> void:
	var output := OS.get_environment("RD026_CAPTURE")
	var otis: OtisController = facility.get_node("Otis")
	otis.global_position = hall.to_global(Vector3(-6.16, 0.025, 14.63))
	otis.rotation.y = -1.1
	otis.view_camera.third_person = true
	otis.view_camera.restore_view()
	facility.aurora.freeze = true
	facility.aurora.global_transform = Transform3D(Basis(Vector3.UP, -PI * 0.70), hall.to_global(Vector3(-6.24, 1.64, 12.52)))
	facility.aurora.set_physics_process(false)
	for i in 18:
		await process_frame
	paused = true
	var camera := Camera3D.new()
	hall.add_child(camera)
	camera.near = 0.025
	camera.make_current()
	for label: String in VIEWS:
		var view: Array = VIEWS[label]
		camera.fov = view[2]
		camera.position = view[0]
		camera.look_at(hall.to_global(view[1]))
		if not output.is_empty():
			await capture(label, output)
	if not output.is_empty():
		camera.fov = 44.0
		camera.position = Vector3(-5.40, 1.82, 12.85)
		camera.look_at(facility.aurora.global_position)
		await capture("aurora", output)
	for mode in ["shift", "economy"]:
		FacilityLighting.apply(facility, mode)
		await benchmark(camera, mode)

func capture(label: String, output: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_webp(output.path_join(label + ".webp"), false, 0.90) == OK, "Capture " + label)

func benchmark(camera: Camera3D, mode: String) -> void:
	var frame_ms := PackedFloat64Array()
	var totals := Vector3.ZERO
	camera.fov = 65.0
	for i in range(-8, SAMPLES):
		var fraction := clampf(i / float(SAMPLES - 1), 0.0, 1.0)
		camera.position = Vector3(-3.6, 1.65, 17.0 - 8.0 * fraction)
		camera.look_at(hall.to_global(Vector3(-8.05, 3.1, camera.position.z - 1.8)))
		var start := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		if i >= 0:
			frame_ms.append((Time.get_ticks_usec() - start) / 1000.0)
			totals += Vector3(
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	frame_ms.sort()
	var total := 0.0
	for ms in frame_ms:
		total += ms
	print("RD026 PERF ", JSON.stringify({
		"backend": RenderingServer.get_current_rendering_method(),
		"device": RenderingServer.get_video_adapter_name(),
		"lighting": mode, "samples": SAMPLES, "resolution": str(root.size),
		"average_fps": 1000.0 * SAMPLES / total,
		"mean_ms": total / SAMPLES, "p50_ms": frame_ms[SAMPLES >> 1], "p95_ms": frame_ms[ceili(SAMPLES * 0.95) - 1],
		"draw_calls": totals.x / SAMPLES, "visible_objects": totals.y / SAMPLES,
		"primitives": totals.z / SAMPLES, "texture_bytes": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
	}))
