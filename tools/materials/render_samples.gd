extends SceneTree
## Render the shared, metre-scaled finish samples in Godot; pass an output path after --.

func _initialize() -> void:
	render.call_deferred()

func render() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1200, 536)
	var stand := Node3D.new()
	root.add_child(stand)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#202628")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#c9d7e1")
	environment.ambient_light_energy = 0.65
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("#9eb3c1")
	sky.sky_horizon_color = Color("#d2dada")
	sky.ground_bottom_color = Color("#293031")
	environment.sky.sky_material = sky
	var world := WorldEnvironment.new()
	world.environment = environment
	stand.add_child(world)
	var light := DirectionalLight3D.new()
	light.light_color = Color("#fff1db")
	light.light_energy = 1.9
	stand.add_child(light)
	light.look_at(Vector3(.55,-.60,-.55))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = .67
	camera.position.z = 2.0
	stand.add_child(camera)
	camera.make_current()
	var keys := ["teal", "machined", "cast", "galvanized", "concrete",
		"rubber", "plastic", "fabric", "ceramic", "clerestory"]
	for i in keys.size():
		var x := ((i%5)-2)*.29
		var y := .182-float(i/5)*.305
		var material := FacilityPalette.get_metric_surface(keys[i])
		var face := MeshInstance3D.new()
		var cube := BoxMesh.new()
		cube.size = Vector3(.20,.117,.038)
		face.mesh = cube
		face.material_override = material
		face.position = Vector3(x-.016,y,.01)
		face.rotation = Vector3(.26,-.23,.02)
		stand.add_child(face)
		var cap := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = .049
		sphere.height = sphere.radius*2
		cap.mesh = sphere
		cap.material_override = material
		cap.position = Vector3(x+.064,y-.020,.048)
		stand.add_child(cap)
		var label := Label3D.new()
		label.text = String(keys[i]).capitalize()
		label.position = Vector3(x,y-.101,.08)
		label.font_size = 48
		label.pixel_size = .00051
		label.outline_size = 0
		label.modulate = Color("#e8e8dc")
		stand.add_child(label)
	for i in 6:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := OS.get_cmdline_user_args()[0]
	var result := image.save_webp(path, false, .94)
	stand.queue_free()
	await process_frame
	quit(result)
