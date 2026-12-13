extends SceneTree

var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, reason: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(reason)

func run() -> void:
	var facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	var hall: Node3D = facility.get_node("EngineeringTestHall")
	var custom := await preload("res://tests/fixtures/rd022b/custom_vehicle.gd").new().build(
		facility, hall.to_global(Vector3(2, 0.015, 6)))
	check(custom.ok, "Inspect a complete custom vehicle: " + custom.error)
	if not custom.ok:
		quit(1)
		return
	var system: FasteningSystem = facility.fastening
	var ui = facility.get_node("InteractionUI")
	var view: FabricationInspector = ui.assembly_view
	var part: PhysicsBody3D = custom.plates[1]
	var body := system.physics_root(part) as RigidBody3D
	check(not view.visible and not ui.debug_visible, "Ordinary gameplay hides connection graphics")
	ui.toggle_development_overlay()
	var before := system.topology_revision
	var pose := body.global_transform
	var readout: String = ui.inspect_assembly(part, 1.0)
	check(view.solver == body and view.selected == part, "Logical member and solver root are distinct selections")
	check(view.visible and view.bolt_count == custom.bolts.size() and view.anchor_count == 0,
		"Free vehicle renders every installed bolt and zero fixed anchors")
	check(readout.contains("%.1f kg" % body.mass) and readout.contains("No sling")
		and readout.contains("17 components"), "Live assembly totals match the physical cart")
	var start := Time.get_ticks_usec()
	for i in 300:
		ui.inspect_assembly(part, 1.0 / 60.0)
	print("Inspector 300 selected updates (us): ", Time.get_ticks_usec() - start)
	check(pose == body.global_transform and before == system.topology_revision, "Inspection leaves pose and joints intact")
	if "--capture" in OS.get_cmdline_user_args():
		var camera := Camera3D.new()
		facility.add_child(camera)
		camera.global_position = part.global_position + Vector3(1.15, 0.86, 1.54)
		camera.look_at(part.global_position + Vector3(-0.35,0.16,0))
		camera.current = true
		ui.set_physics_process(false)
		ui.debug_label.text = readout
		for i in 3:
			await RenderingServer.frame_post_draw
		var snap := root.get_texture().get_image()
		check(snap.save_webp("res://docs/rd022b/inspection.webp", false, 0.9) == OK, "Graphical evidence written")
	var ray := hall.to_global(Vector3(2 - 0.235, 0.015 + 0.567, 6.105))
	var reinforcement := system.create_round(FasteningTool.GRADES[1])
	var issue := system.install(reinforcement, ray, Vector3.DOWN, 0.15)
	check(issue.is_empty() and system.topology_revision == before, "Reinforcing the rail retains its physical island")
	ui.inspect_assembly(part, 1.0)
	check(view.bolt_count == custom.bolts.size() + 1, "F3 refreshes a reinforced joint while selection stays still")
	check(system.remove(reinforcement), "Remove reinforcing bolt")
	ui.inspect_assembly(part, 1.0)
	check(view.bolt_count == custom.bolts.size(), "Removing reinforcement refreshes the endpoint count")
	var fixed := StaticBody3D.new()
	facility.add_child(fixed)
	ui.inspect_assembly(fixed, 1.0)
	check(view.anchor_count == 1 and view.bolt_count == 0 and not view.visible, "Changing focus clears the previous island's endpoints")
	ui.toggle_development_overlay()
	check(view.selected == null and not view.visible and not system.load_debug, "F3 off clears the view")
	print("RD-022B assembly inspection: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
