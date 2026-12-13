class_name GeneratorSkin
extends RefCounted

static func build(generator: MechanicalComponent, module: MechanicalComponent, panel: MechanicalComponent) -> void:
	generator.get_node("Model").hide()
	module.get_node("Model").hide()
	build_housing(generator)
	build_fan(generator)
	build_cartridge(module)
	build_cover(panel)
	plate_text(generator, "AUX   /   01", Vector3(-0.468, 0.49, 0.610), 0.00225, 32, Color("#253535"))
	plate_text(module, "POWER   III", Vector3(0, -0.185, 0.166), 0.00105, 28, Color("#263535"))
	plate_text(panel, "SERVICE ACCESS", Vector3(0.012, 0.101, 0.046), 0.0013, 30, Color("#eee9d8"))

static func build_housing(generator: Node3D) -> void:
	if MachineSkin.cached(generator, "GeneratorCasting", "generator"):
		return
	var skin := MachineSkin.new()
	skin.casting(Vector3(0, -0.65, 0), Vector3(1.98, 0.29, 1.19), &"graphite", 0.089)
	skin.casting(Vector3(0, -0.015, 0), Vector3(1.99, 1.12, 1.19), &"teal", 0.090)
	skin.casting(Vector3(0, 0.56, 0), Vector3(1.99, 0.060, 1.19), &"rubber", 0.078)
	skin.casting(Vector3(0, 0.691, 0), Vector3(2, 0.216, 1.20), &"teal", 0.085)
	for x in [-0.76, 0.76]:
		for z in [-0.45, 0.45]:
			skin.casting(Vector3(x, -0.90, z), Vector3(0.28, 0.097, 0.20), &"cast", 0.024)
			skin.tube(Vector3(x, -0.855, z), Vector3(x, -0.795, z), 0.058, &"rubber")
			skin.tube(Vector3(x + 0.088, -0.853, z), Vector3(x + 0.088, -0.837, z), 0.020, &"machined", 6)
	var fan := Vector3(-0.48, 0.012, 0.598)
	skin.tube(fan, fan+Vector3.BACK*0.008, 0.373, &"graphite", 36)
	for radius in [0.148, 0.222, 0.298, 0.369]:
		skin.tube(fan+Vector3.BACK*0.042, fan+Vector3.BACK*0.052, radius, &"machined", 40, radius-0.009)
	for i in 6:
		var direction := Vector3(cos(i*TAU/6.0), sin(i*TAU/6.0), 0)
		skin.tube(fan+direction*0.052+Vector3.BACK*0.055, fan+direction*0.372+Vector3.BACK*0.055, 0.006, &"graphite", 8)
		skin.tube(fan+direction*0.362+Vector3.BACK*0.055, fan+direction*0.362+Vector3.BACK*0.063, 0.014, &"machined", 6)
	# Stiffening returns and the visible side-mounted heat exchanger.
	for side in [-1, 1]:
		skin.casting(Vector3(0.994*side, -0.075, 0.04), Vector3(0.018, 0.78, 0.94), &"graphite", 0.012)
		for i in 11:
			skin.block(Vector3(1.002*side, -0.08, -0.338+i*0.072), Vector3(0.022, 0.66, 0.016), &"slate")
	for x in [-0.72, -0.36, 0, 0.36, 0.72]:
		skin.block(Vector3(x, 0.800, -0.025), Vector3(0.032, 0.012, 0.88), &"graphite")
	for x in [0.02, 0.96]:
		skin.block(Vector3(x, 0.015, 0.595), Vector3(0.019, 1.045, 0.016), &"cast")
	for y in [-0.48, 0.51]:
		skin.block(Vector3(0.5, y, 0.595), Vector3(0.93, 0.018, 0.016), &"cast")
	for x in [-0.70, -0.48, -0.26]:
		skin.casting(Vector3(x, -0.57, 0.583), Vector3(0.13, 0.048, 0.018), &"rubber", 0.007)
	# The rolled bay lips still exist as the original four solid load surfaces.
	skin.block(Vector3(-0.47, 0.485, 0.602), Vector3(0.68, 0.145, 0.011), &"ivory")
	skin.block(Vector3(-0.782, 0.486, 0.61), Vector3(0.036, 0.142, 0.005), &"yellow")
	skin.fit(generator, "GeneratorCasting", "generator")

static func build_fan(generator: Node3D) -> void:
	var rotor := Node3D.new()
	rotor.name = "CoolingFan"
	generator.add_child(rotor)
	rotor.position = Vector3(-0.48, 0.012, 0.598)
	if MachineSkin.cached(rotor, "Impeller", "generator_impeller"):
		return
	var skin := MachineSkin.new()
	for i in 8:
		var angle := i*TAU/8.0
		var rotation := Basis(Vector3.BACK, angle)
		skin.casting(rotation*Vector3(0.155, 0.070, 0.012), Vector3(0.225, 0.055, 0.009), &"slate",
			0.013, rotation*Basis(Vector3.BACK, 0.37))
	skin.tube(Vector3.BACK*0.018, Vector3.BACK*0.040, 0.082, &"cast", 24)
	skin.fit(rotor, "Impeller", "generator_impeller")

static func build_cartridge(module: Node3D) -> void:
	if MachineSkin.cached(module, "PowerCartridge", "generator_module"):
		return
	var skin := MachineSkin.new()
	skin.casting(Vector3.ZERO, Vector3(0.48, 0.488, 0.313), &"cast", 0.019)
	skin.casting(Vector3(0, 0, 0.137), Vector3(0.47, 0.462, 0.043), &"olive", 0.012)
	for x in [-0.201, 0.201]:
		skin.block(Vector3(x, -0.004, 0.162), Vector3(0.018, 0.425, 0.013), &"machined")
	for x in [-0.143, -0.075, -0.007]:
		skin.block(Vector3(x, 0.033, 0.159), Vector3(0.034, 0.309, 0.020), &"graphite")
		for j in 6:
			skin.block(Vector3(x, -0.079+j*0.042, 0.172), Vector3(0.032, 0.012, 0.016), &"machined")
	for y in [-0.09, 0.008, 0.106]:
		var port := Vector3(0.108, y, 0.160)
		skin.tube(port, port+Vector3.BACK*0.019, 0.035, &"graphite", 12)
		skin.tube(port+Vector3.BACK*0.019, port+Vector3.BACK*0.031, 0.024, &"machined", 16, 0.013)
	skin.block(Vector3(0, -0.186, 0.16), Vector3(0.31, 0.060, 0.005), &"cream")
	skin.fit(module, "PowerCartridge", "generator_module")

static func build_cover(panel: Node3D) -> void:
	if MachineSkin.cached(panel, "AccessCoverPressings", "generator_panel"):
		return
	var skin := MachineSkin.new()
	for y in [-0.27, -0.20]:
		skin.casting(Vector3(0, y, 0.044), Vector3(0.49, 0.016, 0.013), &"teal", 0.005)
	skin.block(Vector3(0, 0.100, 0.042), Vector3(0.52, 0.118, 0.004), &"graphite")
	skin.block(Vector3(-0.230, 0.10, 0.045), Vector3(0.025, 0.107, 0.004), &"yellow")
	skin.fit(panel, "AccessCoverPressings", "generator_panel")

static func plate_text(parent: Node3D, content: String, at: Vector3, pixel: float, font_size: int, color: Color) -> void:
	var tag := Label3D.new()
	tag.text = content
	tag.font_size = font_size
	tag.pixel_size = pixel
	tag.outline_size = 0
	tag.modulate = color
	tag.position = at
	parent.add_child(tag)
