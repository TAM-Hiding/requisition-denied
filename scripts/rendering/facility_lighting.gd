class_name FacilityLighting
extends RefCounted

const MODES := ["shift", "overcast", "economy"]
const TITLES := ["Shift lighting", "Overcast lighting", "Economy lighting"]

static func install(facility: Node3D) -> void:
	var world := WorldEnvironment.new()
	world.name = "FacilityEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("394b4d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# A single studio sky supplies broad reflections on shafts and enamel.
	# The opaque rooms still use local practical fixtures for direct lighting.
	var bounce := ProceduralSkyMaterial.new()
	bounce.sky_top_color = Color("adc0c1")
	bounce.sky_horizon_color = Color("889897")
	bounce.ground_horizon_color = Color("8a8981")
	bounce.ground_bottom_color = Color("514d44")
	bounce.sun_angle_max = 0.0
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky.sky_material = bounce
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_light_color = Color("a5b9be")
	env.fog_sky_affect = 0.0
	world.environment = env
	facility.add_child(world)
	var hall := facility.get_node("EngineeringTestHall")
	install_clerestory_light(hall)
	install_extractor_lamp(hall)
	var bench := Vector3(-6.85, 0.0, 13.5)
	# Bracket, housing and lens share the same mounting datum and lamp aim.
	var root := Node3D.new()
	root.name = "BenchLuminaire"
	hall.add_child(root)
	root.position = bench + Vector3(-1.28, 2.68, -0.50)
	var steel := FacilityPalette.get_surface("graphite")
	var wall_offset: float = -hall.width * 0.5 - root.position.x
	facility.box(root, "WallShoe", Vector3(0.05,0.24,0.20), Vector3(wall_offset + 0.025,0,0), steel)
	facility.box(root, "TubularArm", Vector3(-wall_offset,0.054,0.08), Vector3(wall_offset * 0.5,0,0), steel)
	var head := Node3D.new()
	head.name = "TaskLightHead"
	root.add_child(head)
	head.look_at(hall.to_global(bench + Vector3(0.23,0.84,0.43)), Vector3.UP)
	facility.box(head, "EnamelShade", Vector3(0.76,0.16,0.16), Vector3.ZERO, FacilityPalette.get_surface("cream"))
	facility.box(head, "Diffuser", Vector3(0.69,0.11,0.025), Vector3(0,0,-0.085), FacilityPalette.get_surface("warm_lamp"))
	var pool := SpotLight3D.new()
	pool.name = "BenchTaskPool"
	head.add_child(pool)
	pool.position.z = -0.11
	pool.spot_range = 3.8
	pool.spot_angle = 44
	pool.spot_attenuation = 0.85
	pool.spot_angle_attenuation = 1.35
	pool.shadow_bias = 0.025
	pool.shadow_normal_bias = 0.35
	var settings: MechanicalInteractionSettings = facility.get_node("Otis").placement.mechanical_settings
	apply(facility, settings.values.lighting)
	settings.changed.connect(func() -> void:
		var requested: String = facility.get_node("Otis").placement.mechanical_settings.values.lighting
		if facility.get_meta(&"lighting_mode") != requested:
			apply(facility, requested))

## Directional window spill across the runway. One broad source covers the
## middle panes of each bank and the adjoining pipework, without extra shadows.
static func install_clerestory_light(hall: Node3D) -> void:
	var group := Node3D.new()
	group.name = "ClerestorySpill"
	hall.add_child(group)
	for datum: Vector2 in [Vector2(1, 1.5), Vector2(-1, 2.5)]:
		var lamp := SpotLight3D.new()
		group.add_child(lamp)
		lamp.position = Vector3(datum.x * (hall.half_width - 0.20),
			hall.ceiling_height - 1.65, hall.depth * datum.y / hall.BAYS)
		lamp.look_at_from_position(lamp.global_position, hall.to_global(lamp.position + Vector3(-datum.x * 6.5, -4.6, 2.2)))
		lamp.spot_range = 13.5
		lamp.spot_angle = 49
		lamp.spot_attenuation = 0.68
		lamp.spot_angle_attenuation = 1.2
		lamp.light_specular = 0.65

## The extractor inspection lamp is cantilevered off the same wall as its
## isolator. Its short throw picks out the blade pitch from the Hall entrance.
static func install_extractor_lamp(hall: Node3D) -> void:
	var mount := Node3D.new()
	mount.name = "ExtractorInspectionLamp"
	hall.add_child(mount)
	mount.position = Vector3(-4.50, 6.65, hall.depth)
	var body := MachineSkin.new()
	body.casting(Vector3(0,0,-0.062), Vector3(.28,.40,.12), "cast", .04)
	body.block(Vector3(0,.05,-.45), Vector3(.074,.085,.78), "galvanized")
	body.fit(mount, "WallBracket")
	var head := Node3D.new()
	head.name = "InspectionHead"
	mount.add_child(head)
	head.position = Vector3(0,.05,-.85)
	head.look_at(hall.to_global(Vector3(-1.60,7.45,hall.depth-.18)))
	var shade := MachineSkin.new()
	shade.casting(Vector3.ZERO, Vector3(.42,.29,.21), "graphite", .045)
	shade.casting(Vector3(0,0,-.11), Vector3(.35,.22,.034), "warm_lamp", .02)
	for x: float in [-.115, 0.0, .115]:
		shade.block(Vector3(x,0,-.138),Vector3(.013,.24,.018),"cast")
	shade.fit(head, "GuardedLight")
	var lamp := SpotLight3D.new()
	lamp.name = "InspectionBeam"
	head.add_child(lamp)
	lamp.position.z = -.16
	lamp.spot_range = 7.3
	lamp.spot_angle = 44
	lamp.spot_attenuation = .68
	lamp.spot_angle_attenuation = 1.1

static func apply(facility: Node3D, mode: String) -> void:
	if mode not in MODES:
		return
	var world: WorldEnvironment = facility.get_node("FacilityEnvironment")
	var env := world.environment
	var neutral := mode == "overcast"
	var low := mode == "economy"
	FacilityPalette.set_economy(low)
	env.ambient_light_color = Color("d1d9d9") if neutral else Color("b6c5ca")
	env.ambient_light_energy = 0.60 if neutral else (0.55 if low else 0.46)
	env.fog_enabled = not low
	env.fog_density = 0.0035 if neutral else 0.004
	env.fog_light_energy = 0.32
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssao_enabled = forward and not low
	env.ssao_radius = 1.1
	env.ssao_intensity = 1.2
	env.glow_enabled = forward and not low
	env.glow_intensity = 0.22
	env.glow_strength = 0.65
	var hall := facility.get_node("EngineeringTestHall")
	for window: SpotLight3D in hall.get_node("ClerestorySpill").get_children():
		window.visible = not low
		window.light_color = Color("d1e5ec") if neutral else Color("c0dcfa")
		window.light_energy = 2.6 if neutral else 3.3
	for lamp: SpotLight3D in hall.find_children("WorkLight*", "SpotLight3D", true, false):
		var position: Vector3 = hall.to_local(lamp.global_position)
		var high := position.y > 8.0
		var central := high and absf(position.x) < 0.1
		var bay := floori(position.z * hall.BAYS / hall.depth)
		var warm := position.x < -2.0 or not high
		lamp.light_color = Color("e0e6e1") if neutral else (Color("ffdbb1") if warm else Color("cbdfea"))
		if high:
			# Recover a lit work plane with distinct pools and darker roof
			# bays. Wider neutral distribution remains available for inspection.
			lamp.spot_angle = 64.0 if neutral else (46.0 if central else 57.0)
			lamp.spot_angle_attenuation = 1.1 if neutral else 1.9
			lamp.light_energy = 3.45 if neutral else (3.5 if central else 2.8)
		else:
			lamp.spot_angle = 64.0
			lamp.light_energy = 2.0 if neutral else 1.7
		lamp.shadow_enabled = central and (bay == 1 or (forward and bay == 3)) and not low
		lamp.visible = not (low and central)
	for lamp: SpotLight3D in facility.find_children("ChamberLamp*", "SpotLight3D", false, false):
		lamp.light_color = Color("dde8e7") if neutral else (Color("ffe2b7") if lamp.position.x > 0 else Color("c7e1df"))
		lamp.light_energy = 2.5
	var inspection: SpotLight3D = hall.get_node("ExtractorInspectionLamp/InspectionHead/InspectionBeam")
	inspection.light_color = Color("e3e8dd") if neutral else Color("ffdbac")
	inspection.light_energy = 3.2
	inspection.visible = not low
	var bench: SpotLight3D = hall.get_node("BenchLuminaire/TaskLightHead/BenchTaskPool")
	# The wall-mounted practical brings the bench into relief while the
	# existing high fixtures continue lighting the aisle and loose stock.
	bench.light_color = Color("e6e9dd") if neutral else Color("ffd296")
	bench.light_energy = 3.2 if neutral else (2.8 if low else 4.4)
	bench.shadow_enabled = not low
	var extract_pool: SpotLight3D = hall.get_node("BenchVentilation/ExtractServiceLight/ExtractServicePool")
	extract_pool.light_color = Color("d7e9ed") if neutral else Color("bcdce9")
	extract_pool.light_energy = 1.9 if neutral else 2.05
	extract_pool.shadow_enabled = forward and not low
	extract_pool.visible = not low
	facility.set_meta(&"lighting_mode", mode)

## Bent-steel diffuser frame. All sizes stay inside the original fixture envelope.
static func build_luminaire(parent: Node3D, footprint: Vector2) -> void:
	var key := "fixture_%s" % str(footprint)
	if MachineSkin.cached(parent, "DiffuserFrame", key):
		_add_distant_fixture(parent, footprint, key)
		return
	var skin := MachineSkin.new()
	var length := footprint.x
	var width := footprint.y
	skin.casting(Vector3(0,0.034,0), Vector3(length*0.94,0.08,width*0.82), "slate",0.033)
	skin.casting(Vector3(0,-0.025,0), Vector3(length,0.082,width), "cream",0.036)
	skin.casting(Vector3(0,-0.077,0), Vector3(length*0.91,0.03,width*0.85), "graphite",0.019)
	for side in [-1.0,1.0]:
		skin.casting(Vector3(0,-0.097,width*0.194*side), Vector3(length*0.85,0.023,width*0.30), "cool_lamp",0.016)
	skin.fit(parent,"DiffuserFrame",key)
	_add_distant_fixture(parent, footprint, key)

static func _add_distant_fixture(parent: Node3D, footprint: Vector2, key: String) -> void:
	# At 14 m the diffuser bars occupy only a few pixels. Preserve the formed
	# silhouette nearby and draw the same lit footprint at lower cost farther away.
	var frame: MeshInstance3D = parent.get_node("DiffuserFrame")
	frame.visibility_range_end = 14.0
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not MachineSkin.cached(parent, "DistantFrame", key + "_far"):
		var shell := MachineSkin.new()
		shell.block(Vector3(0,0.005,0), Vector3(footprint.x,0.135,footprint.y),"cream")
		shell.block(Vector3(0,-0.083,0), Vector3(footprint.x*0.87,0.032,footprint.y*0.75),"cool_lamp")
		shell.fit(parent,"DistantFrame",key + "_far")
	var distant: MeshInstance3D = parent.get_node("DistantFrame")
	distant.visibility_range_begin = frame.visibility_range_end
	distant.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
