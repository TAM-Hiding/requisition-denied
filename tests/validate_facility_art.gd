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
	var profile: MechanicalInteractionSettings = facility.get_node("Otis").placement.mechanical_settings
	FacilityPalette.set_economy(false)
	for key: String in FacilityPalette.SWATCHES:
		var finish := FacilityPalette.get_surface(key)
		check(finish == FacilityPalette.get_surface(key), "Shared geometry finish " + key)
		if FacilityPalette.FAMILY.has(key):
			var metric := FacilityPalette.get_metric_surface(key)
			check(finish.albedo_texture and finish.roughness_texture and finish.normal_texture and finish.normal_enabled,
				"Manufactured finish has albedo, roughness and tangent normal maps: " + key)
			check(metric == FacilityPalette.get_metric_surface(key) and metric.uv1_world_triplanar
				and metric.albedo_texture == finish.albedo_texture and not finish.uv1_world_triplanar
				and is_equal_approx(metric.uv1_scale.x * FacilityPalette.tile_metres(key), 1.0),
				"Fixed and moving surfaces share maps at the authored scale: " + key)
		else:
			check(finish.albedo_texture == null, "Optics and lamps keep their clean finish: " + key)
	var enamel := FacilityPalette.get_surface("teal")
	var envelope := FacilityPalette.get_metric_surface("teal")
	FacilityPalette.set_economy(true)
	check(enamel.albedo_texture == envelope.albedo_texture and not enamel.normal_enabled
		and not envelope.normal_enabled and not enamel.roughness_texture and not envelope.roughness_texture,
		"Economy retains the shared tint and removes relief and roughness texture sampling")
	FacilityPalette.set_economy(false)
	check(enamel.normal_enabled and envelope.normal_enabled and enamel.roughness_texture == envelope.roughness_texture,
		"Returning to a full profile restores the same detail maps")
	FacilityPalette.set_economy(profile.values.lighting == "economy")
	var blade := IndustrialKit.impeller_blade()
	var format := blade.surface_get_format(0)
	check((format & Mesh.ARRAY_FORMAT_TANGENT) != 0 and (format & Mesh.ARRAY_FORMAT_TEX_UV) != 0,
		"Extractor's lit metal paddles supply a tangent basis")
	for path in ["EngineeringTestHall/WestServiceWall", "EngineeringTestHall/EastHighLevelServices",
			"EngineeringTestHall/BenchVentilation", "EngineeringTestHall/RearVentilationExchange",
			"EngineeringTestHall/BenchLuminaire", "ChamberDistribution"]:
		var decoration := facility.get_node_or_null(path)
		var controls := decoration.find_children("*", "CollisionObject3D", true, false) if decoration else []
		var has_disconnect: bool = path in ["EngineeringTestHall/WestServiceWall", "EngineeringTestHall/RearVentilationExchange", "ChamberDistribution"]
		var fan := decoration.get_node_or_null("ExtractorContact") as ExtractorContact if decoration != null else null
		var supports: Array[Node] = []
		if decoration != null and path.ends_with("WestServiceWall"):
			supports = [decoration.get_node_or_null("ServiceStructure"), decoration.get_node_or_null("PumpMotor/ServiceStructure")]
		elif decoration != null and (path.ends_with("EastHighLevelServices") or path.ends_with("BenchVentilation")):
			supports = [decoration.get_node_or_null("ServiceStructure")]
		var expected_count := int(has_disconnect) + (3 if fan != null else 0) + supports.size()
		check(decoration != null and controls.size() == expected_count and controls.all(func(node: Node) -> bool:
			return ((node is PlantSwitch and node.has_meta(&"no_fasteners"))
				or (fan != null and node in [fan.housing, fan.blades, fan.sweep])
				or (node in supports and node is StaticBody3D and node.collision_layer == 1 and node.collision_mask == 0))),
			"Only functional controls, extractor hardware and authored structural supports receive collision in " + path)
	var batches := hall.get_node("StaticSteelBatches")
	check(batches.get_child_count() > 0, "Static construction profiles draw as spatial batches")
	var settings: MechanicalInteractionSettings = facility.get_node("Otis").placement.mechanical_settings
	var old_values := settings.values.duplicate(true)
	old_values.erase("lighting")
	check(settings.apply(old_values).is_empty() and settings.values.lighting == "shift", "Existing preferences load the default light")
	var controls := settings.values.duplicate(true)
	var env: Environment = facility.get_node("FacilityEnvironment").environment
	var bench_pool: SpotLight3D = hall.get_node("BenchLuminaire/TaskLightHead/BenchTaskPool")
	for mode: String in FacilityLighting.MODES:
		controls.lighting = mode
		check(settings.apply(controls).is_empty() and facility.get_meta("lighting_mode") == mode, "Live lighting switch " + mode)
		check(env.fog_enabled == (mode != "economy"), "Lighting preset fog " + mode)
		check(bench_pool.shadow_enabled == (mode != "economy") and bench_pool.light_energy > 0.0,
			"Bench practical retains fill and obeys the shadow budget in " + mode)
		for window: SpotLight3D in hall.get_node("ClerestorySpill").get_children():
			check(window.visible == (mode != "economy") and not window.shadow_enabled, "Clerestory spill follows profile")
		var inspection: SpotLight3D = hall.get_node("ExtractorInspectionLamp/InspectionHead/InspectionBeam")
		check(inspection.visible == (mode != "economy") and not inspection.shadow_enabled, "Rear extraction lamp follows profile")
		var shadows := 0
		for practical: SpotLight3D in hall.find_children("*","SpotLight3D",true,false):
			if practical.visible and practical.shadow_enabled: shadows += 1
		var full_profile_budget := 4 if RenderingServer.get_current_rendering_method() == "forward_plus" else 2
		check(shadows == (0 if mode == "economy" else full_profile_budget), "Hall shadow budget in " + mode)
		if mode == "economy":
			for lamp: SpotLight3D in hall.find_children("WorkLight*", "SpotLight3D",true,false):
				check(not lamp.shadow_enabled, "Economy releases fixture shadow passes")
	controls.lighting = "missing"
	check(not settings.apply(controls).is_empty() and settings.values.lighting == "economy", "Invalid settings preserve current preset")
	facility.queue_free()
	await process_frame
	print("RD-020 industrial art and lighting: %d checks, %d failures" % [checks,failures])
	quit(int(failures > 0))
