class_name ProbeHousing
extends Node3D
## Common visual frame for the shell, optical recess and four folding knees.
var deploy := 0.0
var step_landed := false
var _last_step := 0
var _legs: Array[Dictionary] = []
var feet: Array[Node3D] = []
var _stride_weight := 0.0
var _direction := Vector3.FORWARD

func ellipsoid(at: Vector3, size: Vector3, finish: String) -> MeshInstance3D:
	var item := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1
	sphere.radial_segments = 20
	sphere.rings = 10
	item.mesh = sphere
	item.material_override = FacilityPalette.get_surface(finish)
	add_child(item)
	item.position = at
	item.scale = size
	return item

func _ready() -> void:
	ellipsoid(Vector3.ZERO, Vector3(.073,.073,.073), "graphite")
	for side: float in [-1,1]:
		var dome := MeshInstance3D.new()
		var cap := SphereMesh.new()
		cap.radius = .0375
		cap.height = .036
		cap.is_hemisphere = true
		cap.radial_segments = 24
		cap.rings = 10
		dome.mesh = cap
		dome.material_override = FacilityPalette.get_surface("ivory" if side>0 else "cream")
		dome.position.y = side*.0015
		if side<0: dome.rotation.x = PI
		add_child(dome)
	ellipsoid(Vector3(0,0,-.032),Vector3(.038,.036,.012),"machined")
	ellipsoid(Vector3(0,0,-.035),Vector3(.031,.029,.007),"graphite")
	ellipsoid(Vector3(0,0,-.038),Vector3(.016,.016,.004),"teal")
	ellipsoid(Vector3(.004,.003,-.0395),Vector3(.004,.004,.002),"sky_lens")
	ellipsoid(Vector3(0,.008,.035),Vector3(.024,.020,.005),"slate")
	var mark := Label3D.new()
	mark.text = "OP/01"
	mark.font_size = 32
	mark.pixel_size = .00013
	mark.outline_size = 0
	mark.modulate = Color("d8d3b9")
	mark.position = Vector3(0,.008,.038)
	add_child(mark)
	for side: float in [-1.0,1.0]:
		ellipsoid(Vector3(side*.011,.008,.034), Vector3.ONE*.0025,"machined")
	for i in 4:
		var angle := PI/4+float(i)*PI/2
		var radial := Vector3(cos(angle),0,sin(angle))
		var hip := radial*.032+Vector3.DOWN*.011
		ellipsoid(hip,Vector3.ONE*.014,"graphite")
		var leg := {"hip":hip,"dir":radial,"knee":ellipsoid(hip,Vector3.ONE*.008,"machined"),
			"upper":ellipsoid(hip,Vector3.ONE*.006,"slate"),"shin":ellipsoid(hip,Vector3.ONE*.004,"machined"),
			"foot":ellipsoid(hip,Vector3(.009,.004,.009),"graphite")}
		_legs.append(leg)
		feet.append(leg.foot)
	animate_legs(0.0,0.0)

func pose(extension: float, distance: float, travel: Vector3, scramble: float, delta: float) -> void:
	# Housing and optics are rigidly carried by the simulated chassis.
	deploy = move_toward(deploy,extension,delta*(6.5 if scramble>0 else 5.5))
	_stride_weight = move_toward(_stride_weight,0.0 if travel.is_zero_approx() else 1.0,delta*10.0)
	if not travel.is_zero_approx():
		_direction = travel.slide(Vector3.UP).normalized()
	animate_legs(distance,scramble)

func link(node: Node3D, a: Vector3, b: Vector3, width: float) -> void:
	var axis := (b-a).normalized()
	var rotation_basis := Basis(Quaternion(Vector3.UP,axis))
	node.transform = Transform3D(rotation_basis.scaled_local(Vector3(width,a.distance_to(b),width)),(a+b)*.5)

func animate_legs(distance: float, scramble: float) -> void:
	const STRIDE := 0.11
	var phase := distance/STRIDE
	step_landed = floori(phase*2.0) != _last_step and deploy>.9 and _stride_weight>.5
	_last_step = floori(phase*2.0)
	for i in _legs.size():
		var leg := _legs[i]
		var d: Vector3 = leg.dir
		var hip: Vector3 = leg.hip
		var cycle := fposmod(phase + 0.5*(i%2),1.0)
		var knee := hip.lerp(d*.052+Vector3.DOWN*.022,deploy) + Vector3.UP*.007
		var toe := (d*.028+Vector3.DOWN*.018).lerp(d*.061+Vector3.DOWN*.053,deploy)
		# During stance the toe travels back by the measured body travel.
		var reach := (0.25-cycle)*STRIDE if cycle<0.5 else (cycle-0.75)*STRIDE
		var lift := sin((cycle-0.5)*TAU)*0.013 if cycle>=0.5 else 0.0
		toe += (_direction*reach+Vector3.UP*lift)*deploy*_stride_weight
		if scramble>0:
			var flick := sin(scramble*TAU*2.0+float(i)*1.9)*sin(scramble*PI)*deploy
			toe += (d*0.012+Vector3.UP*0.010)*flick
			knee += d*0.006*flick
		leg.knee.position = knee
		leg.foot.position = toe
		link(leg.upper,hip,knee,.007)
		link(leg.shin,knee,toe,.004)
