extends SceneTree
## Authoring only. Run from the project root with Godot 4.7.2 --headless.
## Short cosine-weighted probes soften contact at mating surfaces without
## putting a large-scale light direction into moving meshes.
const Formed := preload("res://scripts/visual/formed.gd")
const KEYS := ["p2_motor","p2_skid","milling_machine","bench","stores",
	"leaf_left","leaf_right","west_bypass_valve","east_return"]
const RANGE := .065
const SAMPLES := 32

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	Formed.build_from_source = true
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	while not facility.world_ready:
		await physics_frame
	var status := 0
	for key in KEYS:
		var source := MachineSkin._cache.get(key) as ArrayMesh
		if not source or not bake(key,source):
			push_error("Could not bake "+key)
			status = 1
	facility.free()
	quit(status)

func bake(key: String, source: ArrayMesh) -> bool:
	var tree := source.generate_triangle_mesh()
	var part := ArrayMesh.new()
	for i in source.get_surface_count():
		var arrays := source.surface_get_arrays(i)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colors := PackedColorArray()
		if arrays[Mesh.ARRAY_COLOR] != null:
			colors = arrays[Mesh.ARRAY_COLOR]
		else:
			colors.resize(positions.size())
			colors.fill(Color.WHITE)
		# Occlusion at the corner of a large flat would interpolate across
		# its whole diagonal. Restrict the bake to locally dense features.
		var skip := PackedByteArray()
		skip.resize(positions.size())
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for j in range(0, indices.size(), 3):
			var a := indices[j]
			var b := indices[j+1]
			var c := indices[j+2]
			if positions[a].distance_to(positions[b]) > .16 or positions[a].distance_to(positions[c]) > .16 or positions[b].distance_to(positions[c]) > .16:
				skip[a] = 1
				skip[b] = 1
				skip[c] = 1
		for j in positions.size():
			if skip[j]:
				continue
			var value := contact(tree,positions[j],normals[j])
			colors[j] *= Color(value,value,value)
		arrays[Mesh.ARRAY_COLOR] = colors
		part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var stamp := source.surface_get_material(i).resource_name.trim_suffix("_formed")
		part.surface_set_name(i,stamp)
	var path := Formed.PARTS + key + ".res"
	print("Built ",path)
	return ResourceSaver.save(part,path,ResourceSaver.FLAG_COMPRESS) == OK

func contact(tree: TriangleMesh, point: Vector3, n: Vector3) -> float:
	var u := n.cross(Vector3.UP if absf(n.y)<.94 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var origin := point+n*.00045
	var blocked := 0.0
	for i in SAMPLES:
		var r2 := (i+.5)/SAMPLES
		var ray := n*sqrt(1.0-r2) + (u*cos(i*2.399963)+v*sin(i*2.399963))*sqrt(r2)
		var hit := tree.intersect_segment(origin,origin+ray*RANGE)
		if not hit.is_empty():
			blocked += 1.0 - origin.distance_to(hit.position)/RANGE
	return 1.0 - .40*blocked/SAMPLES
