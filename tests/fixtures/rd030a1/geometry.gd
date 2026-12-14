extends "res://tests/fixtures/rd029/seam.gd"

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await convex_contacts()
	await excluded_material()
	for gap: float in [0,.004,.0041,.008,-.008]:
		var turn := Basis(Vector3.UP,.73)*Basis(Vector3.RIGHT,-.29)
		var a := article("flat_plate_500mm",turn*Vector3(-.25-gap/2,-.009,0),turn)
		var b := article("flat_plate_500mm",turn*Vector3(.25+gap/2,-.009,0),turn)
		await physics_frame
		var seam := Seam.find(world,center+turn.y,center)
		print("Plate gap ",gap," acquired ",seam.ok," valid ",Seam.valid_pair(a,b,center))
		check(seam.ok == (gap>=0 and gap<=.004) and Seam.valid_pair(a,b,center)==seam.ok,"Plate gap "+str(gap))
		center.z += 2
	world.queue_free()
	await physics_frame
	print("Geometry: %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))

func convex_contacts() -> void:
	# In XZ this triangle is bounded by x >= -.12, z >= -.15 and
	# x/.12 + z/.15 <= 0. Only the negative half of this edge rests on it.
	var lower := article("triangular_gusset_240mm",Vector3.DOWN*.010)
	var plate := article("flat_plate_500mm",Vector3(0,.009,.215))
	await physics_frame
	var target := center + Vector3.LEFT*.06
	var hit := Seam.find(world,target+Vector3(0,.3,-.3),target)
	check(hit.ok and hit.a==plate and hit.b==lower and hit.point.distance_to(target)<.00005,"Plate edge over triangular face")
	if hit.ok:
		check(absf(hit.start.distance_to(hit.end)-.12)<.00005,"Clip to the diagonal, not the empty half of the AABB")
		check(Seam.valid_span(hit,center) and not Seam.valid_span(hit,center+Vector3.RIGHT*.001),"Stop on diagonal")
	var empty := center+Vector3.RIGHT*.10
	check(not Seam.valid_pair(plate,lower,empty) and not Seam.find(world,empty+Vector3.UP,empty).ok,"Empty triangle corner")
	center.z += 2
	var turn := Basis(Vector3.UP,.62)*Basis(Vector3.BACK,.23)
	var a := article("triangular_gusset_440mm",turn*Vector3.DOWN*.010,turn)
	var b := article("triangular_gusset_240mm",turn*Vector3(0,.010,-.075),turn*Basis(Vector3.UP,PI))
	await physics_frame
	var slope := Vector3(.12,0,-.15).normalized()
	target = center+turn*Vector3.FORWARD*.075
	hit = Seam.find(world,target+turn*Vector3(-.25,.25,-.25),target)
	check(hit.ok and hit.a==b and hit.b==a and absf(hit.tangent.dot(turn*slope))>.9999,"Rotated diagonal on second convex face")
	if hit.ok:
		check(Seam.valid_span(hit,target) and Seam.valid_pair(a,b,target),"Convex pair rechecks")
		var motion := Transform3D(Basis(Vector3.RIGHT,.18),Vector3(.1,-.3,.2))
		a.global_transform = motion*a.global_transform
		b.global_transform = motion*b.global_transform
		check(Seam.valid_span(hit,motion*target),"Material coordinates follow rigid motion")
		b.global_position += motion.basis*turn.y*.01
		check(not Seam.valid_span(hit,motion*target),"Separated materials lose retained edge")
	center.z += 4
	var block := article("industrial_casting_5t",Vector3.ZERO)
	var chamfer := Vector3(.7,0,.45)
	var normal := Vector3(1,0,1).normalized()
	var face := Basis(Vector3.UP,normal,Vector3.UP.cross(normal))
	var cap := article("flat_plate_280mm",chamfer+face*Vector3(0,.009,.215),face)
	await physics_frame
	target = center+chamfer
	hit = Seam.find(world,target+face*Vector3(0,.3,-.3),target)
	check(hit.ok and hit.a==cap and hit.b==block and hit.backing.dot(normal)>.9999 and absf(hit.tangent.y)>.9999,"Physical chamfer acts as planar support")
	center.z += 3

func excluded_material() -> void:
	var base := article("flat_plate_500mm",Vector3.DOWN*.009)
	var part := article("triangular_gusset_240mm",Vector3.UP*.002)
	await physics_frame
	check(not Seam.valid_pair(part,base,center),"8 mm intrusion")
	part.position.y += .008
	world.fastening.sync_body_transform(part)
	var view := Vector3(.3,.3,.3)
	check(Seam.find(world,center+view,center).ok,"Exposed gusset")
	article("flat_plate_280mm",Vector3.UP*.085)
	await physics_frame
	check(not Seam.find(world,center+view,center).ok,"Cover hides diagonal")
	center.z += 2
	var tube := article("square_tube_400mm",Vector3.LEFT*.20)
	var support := article("flat_plate_500mm",Vector3.RIGHT*.009,Basis(Vector3.BACK,-PI/2))
	await physics_frame
	check(not Seam.valid_pair(tube,support,center+Vector3(0,.033,.039)),"Web to flange join inside tube wall")
	check(Seam.valid_pair(tube,support,center+Vector3(0,.033,0)),"True lip of tube bore")
	center.z += 2
	var pipe := article("round_tube_400mm",Vector3.ZERO)
	var deck := article("flat_plate_500mm",Vector3.DOWN*.059)
	await physics_frame
	var contact := center+Vector3.DOWN*.05
	for side: int in [-1,1]:
		var hit := Seam.find(world,contact+Vector3(0,.0001,side*.4),contact)
		check(hit.ok and hit.a==pipe and hit.b==deck and absf(hit.tangent.x)>.9999,"Straight outer contact from either side")
	check(not Seam.find(world,contact+Vector3.UP*.3,contact).ok,"No aiming through tube")
	center.z += 2
