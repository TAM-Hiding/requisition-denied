class_name ProbeHousing
extends Node3D
## Common visual frame for the shell, optical recess and four folding knees.
var deploy := 0.0
var step_landed := false
var _last_step := 0
var _legs: Array[Dictionary] = []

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
	animate_legs(0.0)

func pose(up: Vector3, aim: Vector3, extension: float, distance: float, delta: float) -> void:
	var forward := aim.slide(up)
	if forward.length_squared()<.001: forward = (-global_basis.z).slide(up)
	if forward.length_squared()<.001: forward = Vector3.RIGHT.slide(up)
	if forward.length_squared()<.001: forward = Vector3.BACK.slide(up)
	var target := Basis.looking_at(forward.normalized(),up)
	global_basis = global_basis.orthonormalized().slerp(target,1.0-exp(-15.0*delta))
	deploy = move_toward(deploy,extension,delta*4.5)
	animate_legs(distance)

func link(node: Node3D, a: Vector3, b: Vector3, width: float) -> void:
	var axis := (b-a).normalized()
	var rotation_basis := Basis(Quaternion(Vector3.UP,axis))
	node.transform = Transform3D(rotation_basis.scaled_local(Vector3(width,a.distance_to(b),width)),(a+b)*.5)

func animate_legs(distance: float) -> void:
	var phase := distance/.12*TAU
	step_landed = floori(distance/.06) != _last_step and deploy>.9
	_last_step = floori(distance/.06)
	for i in _legs.size():
		var leg := _legs[i]
		var d: Vector3 = leg.dir
		var hip: Vector3 = leg.hip
		var stride := sin(phase + PI*(i%2))
		var knee := hip.lerp(d*.052+Vector3.DOWN*.022,deploy) + Vector3.UP*.007
		var toe := (d*.028+Vector3.DOWN*.018).lerp(d*.061+Vector3.DOWN*.053,deploy)
		if distance>0: toe += Vector3(0,maxf(0,stride)*.009,stride*.010)*deploy
		leg.knee.position = knee
		leg.foot.position = toe
		link(leg.upper,hip,knee,.007)
		link(leg.shin,knee,toe,.004)
