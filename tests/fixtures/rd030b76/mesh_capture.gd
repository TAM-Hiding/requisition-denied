extends RefCounted
## Optional, headless measurement export for offline inspection. World units
## stay in metres. Exclude hidden instruments and all collision debug meshes.
static func save(path: String, bodies: Array, frame: Transform3D) -> Error:
	var sections := []
	var origin := frame.affine_inverse()
	var members := {}
	for i in bodies.size(): members[bodies[i]] = i
	for body: Node3D in bodies:
		for part: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
			if not part.is_visible_in_tree() or not part.mesh: continue
			# Rebuilt machines reparent the modules to a common body.
			# Let the nearest exported module own each surface exactly once.
			var owner := part.get_parent()
			while owner != body and not members.has(owner): owner = owner.get_parent()
			if owner != body: continue
			var pose := origin * part.global_transform
			var normal := pose.basis.inverse().transposed()
			for i in part.mesh.get_surface_count():
				if part.mesh is ArrayMesh and part.mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: continue
				var data := part.mesh.surface_get_arrays(i)
				if data.is_empty() or data[Mesh.ARRAY_VERTEX]==null: continue
				var paint := part.get_active_material(i) as StandardMaterial3D
				var points := PackedFloat32Array()
				var normals := PackedFloat32Array()
				for v: Vector3 in data[Mesh.ARRAY_VERTEX]:
					var p := pose * v
					points.append(p.x)
					points.append(p.y)
					points.append(p.z)
				if data[Mesh.ARRAY_NORMAL]!=null:
					for n: Vector3 in data[Mesh.ARRAY_NORMAL]:
						var d := (normal*n).normalized()
						normals.append(d.x)
						normals.append(d.y)
						normals.append(d.z)
				sections.append({"body":str(body.name),"part":str(part.name),
					"body_index":members[body],"path":str(body.get_path_to(part)),
					"color":paint.albedo_color.to_html(false) if paint else "848e8a",
					"roughness":paint.roughness if paint else .68,
					"metallic":paint.metallic if paint else .43,
					"emission":paint.emission_energy_multiplier if paint and paint.emission_enabled else 0.,
					"points":points,"normals":normals,"indices":data[Mesh.ARRAY_INDEX]})
	var out := FileAccess.open(path,FileAccess.WRITE)
	if not out: return FileAccess.get_open_error()
	out.store_string(JSON.stringify(sections))
	return out.get_error()
