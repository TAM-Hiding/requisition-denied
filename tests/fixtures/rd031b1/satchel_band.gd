extends "res://tests/validate_storage_cells.gd"
## Low OP/01 sight lines through the actual rig triangles, independent of the
## display backend. The sampled broad face previously shared the fabric plane.
const Retire=preload("res://tests/fixtures/rd030x/retire.gd")

func nearest(eye:Vector3, target:Vector3, faces:PackedVector3Array) -> float:
	var distance:=INF
	var end:=target+(target-eye).normalized()*.08
	for i in range(0,faces.size(),3):
		var hit:Variant=Geometry3D.segment_intersects_triangle(eye,end,faces[i],faces[i+1],faces[i+2])
		if hit!=null: distance=minf(distance,eye.distance_to(hit))
	return distance

func inspect(shell:Node3D, camera:Camera3D, fill:StringName) -> void:
	var body:MeshInstance3D=shell.get_child(0)
	var trim:MeshInstance3D=shell.get_node("SatchelTrim")
	var base:=body.global_transform*body.mesh.get_faces()
	var skin:=trim.global_transform*trim.mesh.get_faces()
	var floor_gap:=INF
	var face_gap:=INF
	var hits:=0
	var eye:=camera.global_position
	for x in [-.248,-.135,0.,.135,.248]:
		for face in [Vector3(x,-.133,.125),Vector3(x,-.161,.125),Vector3(x,-.180,.053)]:
			var target:=shell.to_global(face)
			var a:=nearest(eye,target,base)
			var b:=nearest(eye,target,skin)
			if not camera.is_position_in_frustum(target) or not is_finite(a) or not is_finite(b): continue
			hits+=1
			if face.y<-.175: floor_gap=minf(floor_gap,a-b)
			else: face_gap=minf(face_gap,a-b)
	print("OP/01 • %s • %d hits • minimum depth lead %.3f mm face, %.3f mm underside"%[fill,hits,1000.*face_gap,1000.*floor_gap])
	check(hits==15,"All sample rays cross both live meshes")
	check(face_gap>.0025 and floor_gap>.0025,"Raised boot covers fabric at "+str(fill))

func run() -> void:
	facility=preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene=facility
	await frames(12)
	otis=facility.get_node("Otis")
	var rig:WayfarerRig=otis.get_node("ICF01_Wayfarer")
	var bag:=rig.satchel_visual
	var container:=otis.equipment.container
	var remote:ProbeRemote=facility.get_node("InteractionUI").probe_remote
	var probe:ObservationProbe=facility.scrap_supply.dispense_probe()
	if not probe or not remote.start(probe):
		push_error("Unable to pilot OP/01")
		quit(1)
		return
	await frames(3)
	check(remote.camera.is_current() and bag.shell.is_visible_in_tree(),"OP/01 sees Otis")
	# Vary the fixture's capacity around one real stored wrench to exercise
	# every fullness band without changing shared resources or tuning.
	container.definition=container.definition.duplicate()
	for fill in [&"empty",&"partially_full",&"full",&"bulging"]:
		if fill==&"partially_full": check(otis.equipment.store_world(facility.get_node("Wrench")).ok,"Load fixture")
		if fill!=&"empty":
			container.definition.capacity_m3=container.volume_m3()/{&"partially_full":.4,&"full":.8,&"bulging":.95}[fill]
		check(container.fullness()==fill,"Fullness band "+str(fill))
		bag.update_fullness()
		bag._process(3.)
		probe.global_position=otis.to_global(Vector3(.05,.175,1.08))
		remote.aim=Basis.looking_at(probe.global_position.direction_to(bag.shell.global_position)).get_rotation_quaternion()
		remote.tick(0.)
		inspect(bag.shell,remote.camera,fill)
	remote.finish()
	await Retire.unload(self,facility)
	print("RD-031B.1 satchel boot · ",checks," checks · ",failures," failures")
	quit(1 if failures else 0)
