class_name HallRenderBatches
extends RefCounted
## Steel profiles and stairs are static, untextured boxes. Keep authored piece
## transforms/collision available to the crane envelope inspector, while rendering
## them together by material in short longitudinal bays.
static func install(hall: Node3D) -> void:
	var groups := {}
	var inverse := hall.global_transform.affine_inverse()
	for section in ["Steelwork", "Mezzanine"]:
		for surface: MeshInstance3D in hall.get_node(section).find_children("*", "MeshInstance3D", true, false):
			var cube := surface.mesh as BoxMesh
			if cube == null or not surface.visible or surface.material_override == null:
				continue
			var pose := inverse * surface.global_transform
			var key := "%s/%s/%d" % [section, surface.material_override.get_instance_id(), floori(pose.origin.z / 6.1)]
			if not groups.has(key):
				groups[key] = []
			groups[key].append(surface)
	var batches := Node3D.new()
	batches.name = "StaticSteelBatches"
	hall.add_child(batches)
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	for surfaces: Array in groups.values():
		if surfaces.size() < 3:
			continue
		var instances := MultiMesh.new()
		instances.transform_format = MultiMesh.TRANSFORM_3D
		instances.mesh = mesh
		instances.instance_count = surfaces.size()
		for i in surfaces.size():
			var source: MeshInstance3D = surfaces[i]
			var pose := inverse * source.global_transform
			pose.basis = pose.basis.scaled_local((source.mesh as BoxMesh).size)
			instances.set_instance_transform(i, pose)
			source.hide()
		var batch := MultiMeshInstance3D.new()
		batch.multimesh = instances
		batch.material_override = surfaces[0].material_override
		batches.add_child(batch)
