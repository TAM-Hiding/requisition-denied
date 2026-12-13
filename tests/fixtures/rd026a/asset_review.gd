extends "res://tests/fixtures/rd026/benchmark.gd"
## Photograph the actual six Hall assets, then isolate their render nodes for
## three matched passes. Do not duplicate gameplay scripts, physics or lights.
const STUDIO := {
	"pump": [Vector3(-1.65,.83,2.62),Vector3(-.075,-.01,0),30.0],
	"mill": [Vector3(-2.34,2.32,-4.3),Vector3(0,1.025,0),32.0],
	"cabinet": [Vector3(1.32,1.24,-3.35),Vector3(0,.79,0),31.0],
	"bench": [Vector3(-1.6,1.67,-3),Vector3(0,.47,0),30.0],
	"valve": [Vector3(.92,.46,1.16),Vector3(0,0,.055),25.0],
	"section": [Vector3(5.35,4.9,7.73),Vector3(0,1.09,1.63),48.0]
}
const LIVE := {
	"bench": [Vector3(-1.6,1.38,-3),Vector3(0,.47,0),30.0],
	"pump": [Vector3(-.91,.37,1.70),Vector3(-.12,0,0),42.0],
	"mill": [Vector3(-.92,1.64,-1.68), Vector3(-.07,1.39,0),62.0],
	"valve": [Vector3(.81,.48,1.02),Vector3(0,0,.055),28.0],
	"section": [Vector3(.80,1.56,3.07),Vector3(.45,.9,0),57.0]
}
const PROBE := {
	"section": [Vector3(.415,.137,.56),Vector3(.115,.071,.156),66.0],
	"pump": [Vector3(-.78,.16,.56),Vector3(-.54,.07,.12),60.0]
}
var assets := {}

func collect() -> void:
	for node in facility.find_children("*","Node3D",true,false):
		if node.has_meta(&"benchmark_asset"):
			var key: String = node.get_meta(&"benchmark_asset")
			if not assets.has(key):
				assets[key] = []
			assets[key].append(node)

func aim(camera: Camera3D, view: Array, frame := Transform3D.IDENTITY) -> void:
	camera.fov = view[2]
	camera.look_at_from_position(frame * view[0], frame * view[1])

func isolate(key: String) -> Node3D:
	var model := Node3D.new()
	var inverse: Transform3D = assets[key][0].global_transform.affine_inverse()
	var triangles := 0
	var vertices := 0
	var surfaces := 0
	var labels := 0
	for asset in assets[key]:
		for source in asset.find_children("*","GeometryInstance3D",true,false):
			if not source.is_visible_in_tree():
				continue
			var copy: GeometryInstance3D
			if source is MeshInstance3D:
				var mesh: Mesh = source.mesh
				copy = MeshInstance3D.new()
				copy.mesh = mesh
				for i in mesh.get_surface_count():
					copy.set_surface_override_material(i,source.get_surface_override_material(i))
				copy.material_override = source.material_override
				for i in mesh.get_surface_count():
					var arrays := mesh.surface_get_arrays(i)
					var n: int = arrays[Mesh.ARRAY_VERTEX].size()
					var indices = arrays[Mesh.ARRAY_INDEX]
					vertices += n
					triangles += (n if indices == null else indices.size())/3
					surfaces += 1
			elif source is Label3D:
				copy = source.duplicate(0)
				labels += 1
			else:
				continue
			copy.set_meta(&"finish_only",source.get_meta(&"finish_only",false))
			copy.transform = inverse * source.global_transform
			model.add_child(copy)
	print("COST ",key," triangles=",triangles," vertices=",vertices," surfaces=",surfaces," labels=",labels)
	return model

func studio(camera: Camera3D, stage: Node3D) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("414e57")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d8e2e9")
	env.ambient_light_energy = 0.245
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	camera.environment = env
	camera.far = 24
	root.msaa_3d = Viewport.MSAA_4X
	for item in [[Vector3(-.85,1.45,1),0.82,Color("fff2de")],[Vector3(.95,.35,.68),.16,Color("cfe7ff")],[Vector3(.48,.85,-1),.49,Color("e4f1ff")]]:
		var light := DirectionalLight3D.new()
		stage.add_child(light)
		light.light_energy = item[1]
		light.light_color = item[2]
		light.shadow_enabled = item[1] > .7
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		light.directional_shadow_max_distance = camera.position.length()*1.8
		light.shadow_normal_bias = 1.25
		light.shadow_bias = .09
		light.look_at_from_position(camera.basis * item[0],Vector3.ZERO)

# The checkpoint predates the named render groups. Reuse the layout and
# pump anchors and the original pipe and east wall construction datums.
func baseline(camera: Camera3D, output: String) -> void:
	var frames := {
		"pump": hall.get_node("WestServiceWall/PumpMotor").global_transform,
		"valve": hall.get_node("WestServiceWall").global_transform * Transform3D(Basis.IDENTITY, Vector3(.65,4.32,.66)),
		"section": hall.global_transform * Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(9.144,0,10.668))
	}
	for item: LayoutPlaceholder in facility.get_node("InteractionUI").layout_editor.workspace.items.values():
		match item.name:
			"Equipment_58488eabc2717f8a0d96214ee0524b3b": frames["mill"] = item.global_transform
			"Equipment_7fed36cef6807bf57499cc4039c6eeab": frames["cabinet"] = item.global_transform
			"Equipment_33d93fbd6ba4207fe37cf534cdd94b8c": frames["bench"] = item.global_transform
	for key: String in STUDIO:
		aim(camera,LIVE.get(key,STUDIO[key]),frames[key])
		await capture(key+"-before",output)
		if PROBE.has(key):
			aim(camera,PROBE[key],frames[key])
			await capture(key+"-before-probe",output)

func render() -> void:
	var output := OS.get_environment("RD026_CAPTURE")
	check(not output.is_empty(),"Set RD026_CAPTURE to an existing output directory")
	if output.is_empty():
		return
	paused = true
	collect()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.near = .016
	camera.make_current()
	var selected := OS.get_cmdline_user_args()
	if "--baseline" in selected:
		await baseline(camera,output)
		camera.free()
		return
	var models := {}
	# Keep overrides alive until the GL renderer has released each stage.
	var materials := []
	for key: String in STUDIO:
		if not selected.is_empty() and not key in selected:
			continue
		check(assets.has(key),"Missing asset "+key)
		if not assets.has(key):
			continue
		var frame: Transform3D = assets[key][0].global_transform
		aim(camera,LIVE.get(key,STUDIO[key]),frame)
		await capture(key+"-hall",output)
		if PROBE.has(key):
			aim(camera,PROBE[key],frame)
			await capture(key+"-probe",output)
		models[key] = isolate(key)
	facility.hide()
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color("898886")
	clay.roughness = .74
	for key: String in models:
		var model: Node3D = models[key]
		root.add_child(model)
		aim(camera,STUDIO[key])
		studio(camera,model)
		await capture(key+"-finish",output)
		for part in model.get_children():
			if part is Light3D:
				continue
			if part is Label3D or part.get_meta(&"finish_only",false):
				part.hide()
			elif part is MeshInstance3D:
				for i in part.mesh.get_surface_count():
					var src := part.get_active_material(i) as StandardMaterial3D
					if src == null:
						continue
					var clean := src.duplicate(false) as StandardMaterial3D
					clean.normal_enabled = false
					clean.vertex_color_use_as_albedo = false
					clean.roughness_texture = null
					clean.albedo_texture = null
					materials.append(clean)
					part.set_surface_override_material(i,clean)
				part.material_override = null
		await capture(key+"-clean",output)
		for part in model.get_children():
			if part is MeshInstance3D:
				part.material_override = clay
		await capture(key+"-clay",output)
		root.remove_child(model)
		model.free()
	camera.free()

## Validate packed production geometry and the live material switch without
## requiring a graphics device. Check both halves of the split pump.
func audit() -> void:
	collect()
	for key: String in STUDIO:
		var groups: Array = assets.get(key,[])
		check(groups.size() == (2 if key == "pump" else 1), "Unexpected asset count for "+key)
		for asset in groups:
			var packed := 0
			for source: MeshInstance3D in asset.find_children("*","MeshInstance3D",true,false):
				if not source.is_visible_in_tree() or not source.mesh is ArrayMesh:
					continue
				var mesh := source.mesh as ArrayMesh
				if mesh.resource_path.begins_with("res://data/materials/formed/"):
					packed += 1
				for i in mesh.get_surface_count():
					check(valid_surface(mesh.surface_get_arrays(i)), "%s/%s surface %d" % [key,source.name,i])
			check(packed > 0, "Expected baked geometry under "+asset.name)
	# Keep this fixture loadable on the comparison checkout, whose
	# palette predates formed parts.
	var palette = load("res://scripts/rendering/facility_palette.gd")
	var sample: StandardMaterial3D = palette.get_formed_surface("teal")
	check(sample != FacilityPalette.get_surface("teal") and sample.albedo_texture == null,
		"Coating must be separate from the legacy wall finish")
	FacilityPalette.set_economy(true)
	check(not sample.normal_enabled and not sample.roughness_texture,"Economy disables the detail pair")
	FacilityPalette.set_economy(false)
	check(sample.normal_texture and sample.normal_enabled and sample.roughness_texture
		and sample.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		"Full profile restores filtered maps")

	await check_furniture()

## Rebuild the same record under a different ID to exercise the ordinary
## furniture path. Use an empty part of the world for the 115 degree sweep.
func check_furniture() -> void:
	for key in ["cabinet","bench"]:
		var original := assets[key][0] as LayoutPlaceholder
		var workspace = facility.get_node("InteractionUI").layout_editor.workspace
		var rec: Dictionary = workspace.record(original.name.trim_prefix("Equipment_")).duplicate(true)
		rec.position = Vector3(100,0,100)
		var item := LayoutPlaceholder.new()
		root.add_child(item)
		item.configure(rec)
		var copy := LayoutPlaceholder.new()
		var old: Dictionary = rec.duplicate(true)
		old.id = "comparison"
		copy.configure(old)
		check(item._collision_boxes==copy._collision_boxes, "Collision boxes changed")
		check(item._body.get_child_count()==copy._body.get_child_count(),"Shape count")
		check(item.doors.size()==copy.doors.size(),"Door count")
		check(item._body.get_meta("lift_mass_properties")==copy._body.get_meta("lift_mass_properties"),"Lift differs")
		for i in item._body.get_child_count():
			var a := item._body.get_child(i) as CollisionShape3D
			var b := copy._body.get_child(i) as CollisionShape3D
			check(a.transform==b.transform and a.shape.size==b.shape.size,"Collision changed "+str(i))
		if item.doors.is_empty():
			var scale_rail := item.get_node("PlaceholderGeometry/ChannelFrame/RailPrintAndWear") as Node3D
			check(scale_rail.visible,"Guide visible")
			item.set_editing(true)
			item.set_highlight(true)
			check(not scale_rail.visible, "No ghost ruler")
			item.set_editing(false)
			check(scale_rail.visible,"Guide visible after edit")
			rec.size.x += 0.10
			item.configure(rec)
			check(not scale_rail.visible,"Guide hidden after resize")
			rec.size.x -= 0.10
			item.configure(rec)
			check(scale_rail.visible,"Guide restored")
		for i in item.doors.size():
			var door: LockerDoor = item.doors[i]
			check(door.transform==copy.doors[i].transform,"Hinge datum changed")
			check(door.slab.shape.size==copy.doors[i].slab.shape.size,"Slab shape changed")
			check(door.slab.transform==copy.doors[i].slab.transform,"Slab transform changed")
			door.toggle()
		if not item.doors.is_empty():
			for i in 100: await physics_frame
			for door in item.doors:
				check(is_equal_approx(door.rotation.y,door.handedness*deg_to_rad(115)), "Door must reach 115 degrees")
				check(door.slab.get_node("StampedDoor").global_transform.is_equal_approx(door.slab.global_transform), "Door skin drifted")
				door.toggle()
			for i in 100: await physics_frame
			for door in item.doors:
				check(is_zero_approx(door.rotation.y),"Door failed to return to 0")
		copy.free()
		item.free()

func valid_surface(arrays: Array) -> bool:
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if pos.is_empty() or normals.size()!=pos.size() or uv.size()!=pos.size() or tangents.size()!=pos.size()*4:
		return false
	for i in pos.size():
		var tangent := Vector3(tangents[4*i],tangents[4*i+1],tangents[4*i+2])
		if not (pos[i].is_finite() and uv[i].is_finite() and normals[i].is_normalized()
				and tangent.is_normalized() and absf(tangent.dot(normals[i])) < .002):
			return false
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var face := (pos[c]-pos[a]).cross(pos[b]-pos[a])
		if face.dot(normals[a]+normals[b]+normals[c]) <= 0.0:
			return false
	return not indices.is_empty()
