extends SceneTree
## Guard the boundary between render-only detail, operator settings and world v1.
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	await physics_frame
	var hall := facility.get_node("EngineeringTestHall")
	for key: String in FacilityPalette.SWATCHES:
		var finish := FacilityPalette.get_surface(key)
		check(finish == FacilityPalette.get_surface(key) and finish.albedo_texture == null, "Shared geometry finish " + key)
	for path in ["EngineeringTestHall/WestServiceWall", "EngineeringTestHall/EastHighLevelServices",
			"EngineeringTestHall/RearVentilationExchange", "EngineeringTestHall/BenchLuminaire", "ChamberDistribution"]:
		var decoration := facility.get_node_or_null(path)
		var controls := decoration.find_children("*", "CollisionObject3D", true, false) if decoration else []
		var has_disconnect: bool = path in ["EngineeringTestHall/WestServiceWall", "EngineeringTestHall/RearVentilationExchange", "ChamberDistribution"]
		var fan := decoration.get_node_or_null("ExtractorContact") as ExtractorContact if decoration != null else null
		var expected_count := int(has_disconnect) + (3 if fan != null else 0)
		check(decoration != null and controls.size() == expected_count and controls.all(func(node: Node) -> bool:
			return (node is PlantSwitch and node.has_meta(&"no_fasteners")) or (fan != null and node in [fan.housing,fan.blades,fan.sweep])),
			"Only functional disconnects and extractor hardware receive collision in " + path)
	var batches := hall.get_node("StaticSteelBatches")
	check(batches.get_child_count() > 0, "Static construction profiles draw as spatial batches")
	var settings: MechanicalInteractionSettings = facility.get_node("Otis").placement.mechanical_settings
	var old_values := settings.values.duplicate(true)
	old_values.erase("lighting")
	check(settings.apply(old_values).is_empty() and settings.values.lighting == "shift", "Existing preferences load the default light")
	var controls := settings.values.duplicate(true)
	var env: Environment = facility.get_node("FacilityEnvironment").environment
	var bench_pool: SpotLight3D = hall.get_node("BenchLuminaire/TaskLightHead/BenchTaskPool")
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	for mode: String in FacilityLighting.MODES:
		controls.lighting = mode
		check(settings.apply(controls).is_empty() and facility.get_meta("lighting_mode") == mode, "Live lighting switch " + mode)
		check(env.fog_enabled == (mode != "economy"), "Lighting preset fog " + mode)
		check(bench_pool.shadow_enabled == (forward and mode != "economy") and bench_pool.light_energy > 0.0,
			"Bench practical retains fill and obeys the shadow budget in " + mode)
		if mode == "economy":
			for lamp: SpotLight3D in hall.find_children("WorkLight*", "SpotLight3D",true,false):
				check(not lamp.shadow_enabled, "Economy releases fixture shadow passes")
	controls.lighting = "missing"
	check(not settings.apply(controls).is_empty() and settings.values.lighting == "economy", "Invalid settings preserve current preset")
	facility.queue_free()
	await process_frame
	print("RD-020 industrial art and lighting: %d checks, %d failures" % [checks,failures])
	quit(int(failures > 0))
