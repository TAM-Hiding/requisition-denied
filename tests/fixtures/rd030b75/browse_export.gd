extends RefCounted
## Headless evidence, not a native screenshot. Save measured UI rectangles,
## colors, strings, orthographic transform and the actual preview triangles.
static func rect(box: Rect2) -> Array:
	return [box.position.x,box.position.y,box.size.x,box.size.y]

static func numbers(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

static func matrix(t: Transform3D) -> Array:
	return [numbers(t.basis.x),numbers(t.basis.y),numbers(t.basis.z),numbers(t.origin)]

static func save(ui: ScrapPanel,path: String) -> void:
	var controls := []
	for control: Control in ui.find_children("*","Control",true,false):
		if not control.is_visible_in_tree(): continue
		if not (control is Label or control is Button or control is ItemList): continue
		var row := {"name":str(ui.get_path_to(control)),"rect":rect(control.get_global_rect()),"kind":control.get_class(),"font":control.get_theme_font_size("font_size")}
		if control is ItemList:
			row.items = []
			for i in control.item_count:
				row.items.append({"rect":rect(control.get_item_rect(i)),"title":control.get_item_text(i),"selected":control.is_selected(i)})
		else:
			row.text = control.text
			if control is Button: row.pressed = control.button_pressed
		controls.append(row)
	var preview := ui.preview
	var sections := []
	for part: MeshInstance3D in preview.model.get_children():
		for i in part.mesh.get_surface_count():
			var material := part.get_active_material(i) as StandardMaterial3D
			var data := part.mesh.surface_get_arrays(i)
			var vertices := []
			for point in data[Mesh.ARRAY_VERTEX]: vertices.append(numbers(point))
			var indices: Array = Array(data[Mesh.ARRAY_INDEX]) if data[Mesh.ARRAY_INDEX]!=null else []
			sections.append({"transform":matrix(preview.model.transform*part.transform),"vertices":vertices,"indices":indices,
				"color":material.albedo_color.to_html(false) if material else "b0b9b3"})
	var output := FileAccess.open(path,FileAccess.WRITE)
	output.store_string(JSON.stringify({"controls":controls,"screen":rect(ui.get_global_rect()),"clip":rect(ui.specs.get_global_rect()),
		"preview":rect(preview.get_global_rect()),"orthographic_height":preview.camera.size,"camera":matrix(preview.camera.transform),"sections":sections}))
