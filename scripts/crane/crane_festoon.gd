class_name CraneFestoon
extends Node3D
## Festoon stations run along a bridge-mounted slotted track. Each saddle
## carries the same cut length of flat cable through the entire trolley stroke.

const SPANS := 6
const LINKS := 24
const TOW_OFFSET := 0.30
const HANGER_Y := -0.19

var fixed_x: float
var pitch: float
var cable_length: float
var sway := Vector2.ZERO
var _sway_rate := Vector2.ZERO
var _tow: Node3D
var _rollers: MultiMesh
var _straps: MultiMesh
var _clamps: MultiMesh
var _belt: MultiMesh
var _drawn_tow := INF
var _drawn_sway := Vector2.INF
var _catenary_a: float
var _end_height: float

func build(geometry: CraneGeometry, elevation: float) -> void:
	position = Vector3(0, elevation + 0.23, -0.63)
	fixed_x = geometry.trolley_min - 0.18
	var end := geometry.trolley_max + TOW_OFFSET
	cable_length = (end - fixed_x) / SPANS * 1.085
	var mid := (end + fixed_x) * 0.5
	var width := end - fixed_x + 0.15
	var frame := FacilityPalette.get_surface(&"graphite")
	var metal := FacilityPalette.get_surface(&"machined")
	var paint := FacilityPalette.get_surface(&"yellow")
	var rubber := FacilityPalette.get_surface(&"rubber")
	geometry.box(self, &"TrackBack", Vector3(width,0.09,0.038),Vector3(mid,0,0.035),frame)
	geometry.box(self, &"RunnerLip", Vector3(width,0.025,0.09),Vector3(mid,-0.037,0),metal)
	var bracket := BoxMesh.new()
	bracket.size = Vector3(0.065,0.065,0.40)
	var brackets := _batch(&"TrackBrackets",bracket,frame,7)
	for i in 7:
		brackets.set_instance_transform(i,Transform3D(Basis.IDENTITY,
			Vector3(lerpf(fixed_x,end,i/6.0),0.033,0.20)))
	var roller := CylinderMesh.new()
	roller.top_radius = 0.032
	roller.bottom_radius = 0.032
	roller.height = 0.065
	roller.radial_segments = 8
	roller.rings = 0
	_rollers = _batch(&"CarrierRollers",roller,metal,SPANS+1)
	var strap := BoxMesh.new()
	strap.size = Vector3(0.036,0.15,0.032)
	_straps = _batch(&"DropStraps",strap,metal,SPANS+1)
	var clamp_mesh := BoxMesh.new()
	clamp_mesh.size = Vector3(0.065,0.064,0.105)
	_clamps = _batch(&"CableClamps",clamp_mesh,paint,SPANS+1)
	geometry.box(self,&"IncomingGland",Vector3(0.14,0.13,0.22),Vector3(fixed_x-0.058,-0.14,0.08),frame)
	_tow = geometry.group(self,&"TowConnection")
	geometry.box(_tow,&"TowArm",Vector3(0.07,0.07,0.37),Vector3(0,-0.10,0.14),paint)
	geometry.box(_tow,&"TowBracket",Vector3(0.30,0.07,0.09),Vector3(-0.12,-0.10,0.285),paint)
	geometry.box(_tow,&"DriveFeeder",Vector3(0.041,0.54,0.048),Vector3(-0.25,-0.34,0.285),rubber)
	var segment := BoxMesh.new()
	_belt = _batch(&"FlatPowerCable",segment,rubber,SPANS*LINKS)

func _batch(title: StringName, mesh: PrimitiveMesh, material: Material, count: int) -> MultiMesh:
	mesh.material = material
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = count
	var visual := MultiMeshInstance3D.new()
	visual.name = title
	visual.multimesh = batch
	add_child(visual)
	return batch

func accelerate(delta: float, acceleration: Vector2) -> void:
	var target := (-acceleration * 0.046).limit_length(0.115)
	_sway_rate += ((target - sway) * 20.0 - _sway_rate * 4.0) * delta
	sway = (sway + _sway_rate * delta).limit_length(0.13)

func pose(trolley_x: float) -> void:
	var tow := trolley_x + TOW_OFFSET
	if absf(tow - _drawn_tow) < 0.0002 and sway.distance_squared_to(_drawn_sway) < 0.00000016:
		return
	_drawn_tow = tow
	_drawn_sway = sway
	pitch = (tow - fixed_x) / SPANS
	var low := 0.001
	var high := 12.0
	for i in 18:
		var u := (low + high) * 0.5
		if sinh(u)/u < cable_length/pitch:
			low = u
		else:
			high = u
	_catenary_a = pitch / (low + high)
	_end_height = sqrt(_catenary_a*_catenary_a + cable_length*cable_length*0.25)
	_tow.position.x = tow
	for i in SPANS+1:
		var x := fixed_x + pitch*i
		_rollers.set_instance_transform(i,Transform3D(Basis(Vector3.RIGHT, PI/2),Vector3(x,0,-0.024)))
		_straps.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,-0.079,-0.062)))
		_clamps.set_instance_transform(i,Transform3D(Basis.IDENTITY,Vector3(x,-0.161,-0.043)))
	var start := cable_point(0,0)
	for j in LINKS:
		var finish := cable_point(0,(j+1.0)/LINKS)
		var axis := (finish - start).normalized()
		var cross_axis := axis.cross(Vector3.BACK).normalized()
		var basis := Basis(cross_axis * 0.032, axis * (finish.distance_to(start) + 0.009),
			cross_axis.cross(axis) * 0.080)
		var center := (start + finish) * 0.5
		for i in SPANS:
			_belt.set_instance_transform(i*LINKS+j,Transform3D(basis,center + Vector3.RIGHT*(pitch*i)))
		start = finish

func cable_point(span: int, fraction: float) -> Vector3:
	var start := Vector3(fixed_x + span*pitch,HANGER_Y,-0.043)
	if fraction <= 0.0:
		return start
	if fraction >= 1.0:
		return start + Vector3.RIGHT*pitch
	var arc := (fraction - 0.5) * cable_length
	var bow := sin(PI*fraction)
	return start + Vector3(pitch*0.5 + _catenary_a*asinh(arc/_catenary_a) + bow*clampf(sway.x,-pitch*0.19,pitch*0.19),
		sqrt(_catenary_a*_catenary_a + arc*arc) - _end_height,bow*sway.y)
