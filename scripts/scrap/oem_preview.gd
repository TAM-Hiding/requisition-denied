extends TextureRect
## Isolated product turntable. Copy geometry only, never a live physics article.
## Render on selection or drag so a closed terminal does not cost a scene pass.

const WayfarerShell := preload("res://scripts/character/wayfarer_geometry.gd")

var viewport := SubViewport.new()
var model := Node3D.new()
var camera := Camera3D.new()
var bounds := AABB()

func _ready() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	custom_minimum_size.y = 138
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	mouse_filter = Control.MOUSE_FILTER_STOP
	viewport.size = Vector2i(768,276)
	viewport.world_3d = World3D.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)
	texture = viewport.get_texture()
	viewport.add_child(model)
	viewport.add_child(camera)
	resized.connect(_resize_view)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("1c302d")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("dbe9f7")
	camera.environment.ambient_light_energy = 0.58
	for angles: Vector3 in [Vector3(-42,-145,0), Vector3(-18,40,0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angles
		light.light_energy = 1.15
		viewport.add_child(light)

func _resize_view() -> void:
	if size.x<1. or size.y<1.: return
	viewport.size = Vector2i(size*2.)
	if bounds.has_volume(): _frame()

func clear() -> void:
	for child in model.get_children():
		child.free()
	bounds = AABB()
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

func present_equipment(entry: Dictionary,facility: Node) -> void:
	clear()
	var body: InteractableObject
	if entry.recipe=="equip_tool":
		body = FasteningTool.new()
		facility.build_uni_visuals(body,true)
	else:
		body = InteractableObject.new()
		ScrapSupply.EquipmentStock.decorate(body,entry)
	_copy_geometry(body,Transform3D.IDENTITY)
	body.free()
	model.position = -bounds.get_center()
	camera.rotation_degrees = Vector3(-16,64,0)
	_frame()

func present(rows: Array) -> void:
	clear()
	for row: Dictionary in rows:
		var entry: Dictionary = row.entry
		if entry.has("module_kind"):
			var article := VehicleModule.new()
			article.configure(entry)
			_copy_geometry(article,row.pose)
			article.free()
		else:
			for shape: Array in entry.shapes:
				if shape[1] != null:
					_mesh(shape[1],row.pose * shape[2])
			if entry.has("mesh"):
				_mesh(entry.mesh,row.pose)
	model.position = -bounds.get_center()
	camera.rotation_degrees = Vector3(-20,145,0)
	if rows.size()==1 and rows[0].entry.kind in ["arm","leg"]:
		var side: int = rows[0].entry.handedness
		camera.rotation_degrees = Vector3(-10,135 if side>=0 else -135,0)
	_frame()

func _frame() -> void:
	camera.position = camera.basis.z * (bounds.size.length() + 1.0)
	# Fit actual sections instead of the empty corners of one large box.
	var inverse := camera.transform.affine_inverse()*model.transform
	var projected := AABB()
	for piece: MeshInstance3D in model.get_children():
		var part := (inverse*piece.transform)*piece.mesh.get_aabb()
		projected = projected.merge(part) if projected.has_volume() else part
	camera.position += camera.basis * (projected.get_center()*Vector3(1,1,0))
	camera.size = maxf(projected.size.y,projected.size.x * viewport.size.y / viewport.size.x) * 1.12
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _copy_geometry(node: Node, parent_pose: Transform3D) -> void:
	if node is WayfarerShell: node.build_geometry()
	for child in node.get_children():
		if child is Node3D and child.visible:
			var pose: Transform3D = parent_pose * child.transform
			if child is MeshInstance3D and child.mesh != null:
				var copy := _mesh(child.mesh,pose)
				copy.material_override = child.material_override
				for i in child.get_surface_override_material_count():
					copy.set_surface_override_material(i,child.get_surface_override_material(i))
			_copy_geometry(child,pose)

func _mesh(source: Mesh, pose: Transform3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = source
	instance.transform = pose
	model.add_child(instance)
	var envelope := pose * source.get_aabb()
	bounds = bounds.merge(envelope) if bounds.has_volume() else envelope
	return instance

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		camera.rotation.y -= event.relative.x * 0.012
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.012,-1.5,1.5)
		_frame()
		accept_event()
