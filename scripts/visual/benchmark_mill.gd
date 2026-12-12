extends RefCounted
## Vertical knee mill, in metres. The whole visual sits below the layout's
## unit-space carrier. The authored cutter, spindle, table and base datums
## remain independent of the existing layout collider and mass properties.

const FRONT := Vector3.FORWARD
const UP := Vector3.UP
const X := Vector3.RIGHT
const SPINDLE := Vector3(0, 0, -0.310)
const Formed := preload("res://scripts/visual/formed.gd")
var s := Formed.new()

func build(parent: Node3D) -> void:
	parent.get_parent().set_meta(&"benchmark_asset", "mill")
	if not Formed.mounted(parent, "VerticalKneeMill", "milling_machine"):
		_column()
		_saddle()
		_drive()
		_readout()
		_work_light()
		s.fit(parent, "VerticalKneeMill", "milling_machine")
	var scale: Vector3 = LayoutCatalog.definition("milling_machine").size.inverse()
	parent.get_node("VerticalKneeMill").scale = scale
	if not MachineSkin.cached(parent, "MillTransfers", "mill_print"):
		s = Formed.new()
		_prints()
		s.fit(parent, "MillTransfers", "mill_print")
	var transfers := parent.get_node("MillTransfers")
	transfers.scale = scale
	transfers.set_meta(&"finish_only", true)

## Sections describe the actual casting draft and the changes in cross
## section at webs, bolting pads and shoulders. Each row specifies height, width, front Z,
## rear Z and corner radius. Each point carries its analytic corner tangent.
func _loft(rows: Array, key: StringName) -> void:
	var last := PackedVector3Array()
	var tangents := PackedVector3Array()
	const STEPS := 5
	for corner in 4:
		for step in STEPS + 1:
			var theta := (corner + float(step) / STEPS) * PI / 2
			tangents.append(Vector3(-sin(theta), 0, cos(theta)))
	for row: Array in rows:
		var ring := PackedVector3Array()
		var r: float = row[4]
		for corner in 4:
			var x := (float(row[1])*0.5 - r) * (1 if corner == 0 or corner == 3 else -1)
			var z := float(row[3])-r if corner <= 1 else float(row[2])+r
			for step in STEPS + 1:
				var tangent := tangents[ring.size()]
				ring.append(Vector3(x, row[0], z) + UP.cross(tangent)*r)
		if last.is_empty():
			s._face(key, ring, -UP)
			last = ring
			continue
		var normals := PackedVector3Array()
		for i in ring.size():
			normals.append((ring[i] - last[i]).cross(tangents[i]).normalized())
		s._strip(key, last, ring, normals, normals, last[0].y)
		last = ring
	s._face(key, last, UP)

func _column() -> void:
	_loft([
		[0, 1.07, -0.54, 0.62, 0.105], [0.014, 1.10, -0.554, 0.634, 0.119],
		[0.073, 1.10, -0.554, 0.634, 0.119], [0.084, 1.08, -0.544, 0.624, 0.109]
	], &"graphite")
	_loft([
		[0.084, 1.036, -0.525, 0.605, 0.11], [0.095, 1.052, -0.533, 0.613, 0.118],
		[0.137, 1.052, -0.533, 0.613, 0.118], [0.151, 1.03, -0.522, 0.602, 0.107],
		[0.161, 0.923, -0.455, 0.59, 0.1], [0.25, 0.853, -0.375, 0.587, 0.132],
		[0.273, 0.806, -0.34, 0.577, 0.121], [0.28, 0.76, -0.317, 0.57, 0.11]
	], &"teal")
	for side in [-1.0, 1.0]:
		for depth in [-0.435, 0.52]:
			var p := Vector3(side*0.446, 0.141, depth)
			s.rod(p, p+UP*0.035, 0.056, &"teal", 0.005)
			s.rod(p+UP*0.035, p+UP*0.042, 0.034, &"machined", 0, 16)
			s.tube(p+UP*0.042, p+UP*0.066, 0.026, &"graphite", 6)
	# Draft the back of the column away from the vertical guide faces.
	_loft([
		[0.28, 0.727, 0.068, 0.558, 0.070], [0.30, 0.68, 0.081, 0.555, 0.086],
		[0.365, 0.613, 0.101, 0.548, 0.102], [0.55, 0.537, 0.105, 0.536, 0.100],
		[1.381, 0.445, 0.105, 0.484, 0.082], [1.426, 0.470, 0.091, 0.50, 0.080],
		[1.45, 0.487, 0.076, 0.521, 0.071], [1.49, 0.487, 0.076, 0.521, 0.071]
	], &"teal")
	s.shell(Vector3(0,0.912,0.094), Vector3(0.359,1.09,0.061), &"graphite", 0.018, 0.004)
	for side in [-1.0, 1.0]:
		s.block(Vector3(side*0.148,0.921,0.054), Vector3(0.049,1.07,0.021), &"machined")
	# A sloping service cover aligns to the actual column draft.
	var pose := Basis(Vector3.BACK,-0.0553) * Basis(UP,-PI/2)
	var cover := Vector3(-0.248,0.92,0.308)
	s.shell(cover,Vector3(0.197,0.475,0.012),&"graphite",0.024,0.002,pose,3)
	s.shell(cover+pose.z*0.006,Vector3(0.181,0.459,0.011),&"teal",0.019,0.004,pose,3)
	for i in 5:
		var p := cover + pose*Vector3(0,0.133-i*0.023,0.013)
		s.block(p,Vector3(0.131,0.010,0.004),&"graphite",pose)
		s.block(p+pose.y*0.006,Vector3(0.131,0.013,0.006),&"teal",pose*Basis(X,-0.61))
	for xx in [-0.066,0.066]:
		for yy in [-0.207,0.207]:
			var head := cover+pose*Vector3(xx,yy,0.011)
			s.tube(head,head+pose.z*0.006,0.007,&"machined",6)
	# Accordion way cover. Alternating folds meet at the crest.
	for i in 11:
		var y := 1.033 + i*0.039
		for sign_y in [-1,1]:
			s.block(Vector3(0,y+0.00975*sign_y,0.033),Vector3(0.279,0.007,0.041),&"rubber",Basis(X,-sign_y*0.53))
	s.rod(Vector3(0,1.49,0.299), Vector3(0,1.536,0.299), 0.194, &"machined", 0.005, 36)
	s.rod(Vector3(0,1.536,0.299), Vector3(0,1.59,0.299), 0.212, &"graphite", 0.007, 36)

func _saddle() -> void:
	var foot := Vector3(0,0.279,-0.131)
	s.turn(foot,foot+UP,[Vector2(0,0.131), Vector2(0.019,0.131),Vector2(0.03,0.108),
		Vector2(0.049,0.095),Vector2(0.126,0.087),Vector2(0.134,0.077)], &"cast")
	s.rod(foot+0.134*UP, foot+0.383*UP, 0.051, &"machined")
	var gaiter := [Vector2(0.134,0.064)]
	for fold in 6:
		gaiter.append(Vector2(0.146+fold*0.021,0.077))
		gaiter.append(Vector2(0.155+fold*0.021,0.064))
	s.turn(foot,foot+UP,gaiter,&"rubber",16)
	_loft([
		[0.601,0.368,-0.22,0.082,0.067], [0.617,0.427,-0.25,0.082,0.091],
		[0.732,0.491,-0.338,0.082,0.093], [0.765,0.513,-0.391,0.082,0.073],
		[0.80,0.525,-0.402,0.082,0.058], [0.917,0.525,-0.402,0.082,0.058],
		[0.928,0.504,-0.391,0.082,0.048]
	], &"teal")
	s.shell(Vector3(0,0.944,-0.195), Vector3(0.531,0.551,0.033), &"machined", 0.016, 0.003, Basis(X,PI/2))
	s.shell(Vector3(0,0.987,-0.204), Vector3(0.605,0.553,0.063), &"cast", 0.028, 0.006, Basis(X,PI/2))
	_wheel(Vector3(0.075,0.835,-0.398), FRONT)
	# Recessed switch plate and a positive-stop safety mushroom.
	var stop := Vector3(-0.105,0.851,-0.404)
	s.shell(stop,Vector3(0.125,0.113,0.016),&"graphite",0.014,0.003,Basis.IDENTITY,2)
	s.rod(stop+FRONT*0.008,stop+FRONT*0.016,0.044,&"yellow",0,24)
	s.turn(stop,stop+FRONT,[Vector2(0.016,0.014), Vector2(0.027,0.014),Vector2(0.034,0.029),
		Vector2(0.046,0.029),Vector2(0.049,0.026)],&"red",20)
	# Continuous lower bed. Four independent overhanging lands leave three
	# real undercut T-slots running out through both ends of the table.
	s.shell(Vector3(0,1.05,-0.298), Vector3(1.307,0.064,0.364), &"graphite", 0.010, 0.004)
	for i in 4:
		var z := -0.4345 + i*0.091
		s.block(Vector3(0,1.091,z), Vector3(1.307,0.018,0.053), &"cast")
		s.round_box(Vector3(0,1.1175,z), Vector3(1.311,0.035,0.074), &"machined",0.002,Basis.IDENTITY,1)
	# Feed limit rail and sliding stops below the leading table edge.
	s.block(Vector3(0,1.051,-0.482),Vector3(1.246,0.015,0.009),&"machined")
	for side in [-1.0,1.0]:
		var dog := Vector3(side*0.314,1.051,-0.494)
		s.round_box(dog, Vector3(0.075,0.048,0.019),&"yellow",0.004,Basis.IDENTITY,1)
		s.tube(dog+FRONT*0.009, dog+FRONT*0.019,0.011,&"graphite",6)
		_wheel(Vector3(side*0.648,1.055,-0.298),X*side)

func _wheel(p: Vector3, axis: Vector3) -> void:
	var hub := p+axis*0.075
	s.turn(p,hub,[Vector2(0,0.043),Vector2(0.028,0.043),Vector2(0.033,0.035),
		Vector2(0.048,0.035),Vector2(0.05,0.025),Vector2(0.085,0.025),Vector2(0.089,0.021)],&"machined",20)
	s.ring(hub,axis,0.091,0.011,&"graphite",28,8)
	for i in 3:
		var radial := Basis(axis,i*TAU/3+0.36)*UP
		s.rod(hub-axis*0.012,hub+radial*0.092,0.008,&"machined",0,8)
		if i == 0:
			var crank := hub + radial*0.091
			s.rod(crank,crank+axis*0.070,0.013,&"rubber",0.003,12)

func _drive() -> void:
	# Swivel ram and the stepped quill housing share a front mounting ring.
	s.shell(Vector3(0,1.66,0.147),Vector3(0.345,0.190,0.792),&"teal",0.061,0.012)
	for sign_x in [-1,1]:
		s.shell(Vector3(0.172*sign_x,1.66,0.171),Vector3(0.539,0.073,0.013),&"graphite",0.024,0.003,Basis(UP,PI/2))
		s.block(Vector3(0.179*sign_x,1.66,0.171),Vector3(0.005,0.024,0.465),&"yellow")
	s.turn(SPINDLE,SPINDLE+UP,[Vector2(1.506,0.09),Vector2(1.511,0.106),Vector2(1.532,0.106),
		Vector2(1.544,0.099),Vector2(1.576,0.114),Vector2(1.593,0.132),Vector2(1.616,0.14),
		Vector2(1.754,0.14),Vector2(1.77,0.151),Vector2(1.804,0.151)],&"ivory",40)
	s.rod(SPINDLE+UP*1.403,SPINDLE+UP*1.508,0.070,&"machined",0.003,32)
	s.turn(SPINDLE,SPINDLE+UP,[Vector2(1.337,0.039),Vector2(1.346,0.048),Vector2(1.381,0.048),
		Vector2(1.39,0.062),Vector2(1.414,0.062)],&"graphite",28)
	s.rod(SPINDLE+UP*1.263,SPINDLE+UP*1.34,0.011,&"machined",0,16)
	for flute in 3:
		var path := []
		for knot in 8:
			var angle := TAU*flute/3 + knot*0.27
			path.append(SPINDLE+Vector3(0.011*cos(angle),1.263+knot*0.007,0.011*sin(angle)))
		s.sweep(path,0.003,&"machined",6)
	# Belt guard seam, folded edge and removable top.
	s.shell(Vector3(0,1.838,-0.201),Vector3(0.362,0.576,0.081),&"graphite",0.169,0.011,Basis(X,PI/2))
	s.shell(Vector3(0,1.881,-0.201),Vector3(0.337,0.552,0.014),&"rubber",0.161,0,Basis(X,PI/2))
	s.shell(Vector3(0,1.921,-0.201),Vector3(0.373,0.58,0.072),&"ivory",0.170,0.014,Basis(X,PI/2))
	s.shell(Vector3(0,1.963,-0.201),Vector3(0.338,0.546,0.018),&"teal",0.150,0.006,Basis(X,PI/2))
	var motor := Vector3(0,1.97,-0.063)
	s.turn(motor,motor+UP,[Vector2(0,0.128),Vector2(0.019,0.128),Vector2(0.026,0.107),
		Vector2(0.157,0.107),Vector2(0.165,0.122),Vector2(0.193,0.122),
		Vector2(0.205,0.117),Vector2(0.217,0.092),Vector2(0.218,0.067)],&"graphite")
	for i in 24:
		var radial := Basis(UP,i*TAU/24)
		s.block(motor+radial*Vector3(0.113,0.092,0),Vector3(0.017,0.117,0.006),&"slate",radial)
	# Spring catches span the cover seam. The cable enters on the
	# opposite side from the quill feed sweep.
	for side in [-1.0,1.0]:
		for z in [-0.294,-0.107]:
			var latch := Vector3(0.187*side,1.871,z)
			s.round_box(latch,Vector3(0.019,0.060,0.031),&"machined",0.003,Basis.IDENTITY,1)
			s.rod(latch+FRONT*0.021,latch-FRONT*0.021,0.009,&"graphite",0,10)
	var gland := motor+Vector3(-0.119,0.09,0)
	s.shell(gland,Vector3(0.059,0.095,0.10),&"graphite",0.013,0.005,Basis.IDENTITY,2)
	s.tube(gland-X*0.028,gland-X*0.057,0.021,&"machined",6)
	s.sweep([gland-X*0.054, gland-X*0.085, Vector3(-0.264,2.047,-0.038),
		Vector3(-0.308,2.018,0.018), Vector3(-0.331,1.977,0.093),Vector3(-0.332,1.888,0.184),
		Vector3(-0.312,1.818,0.241),Vector3(-0.269,1.755,0.27),Vector3(-0.218,1.713,0.27),
		Vector3(-0.16,1.709,0.27)],0.012,&"rubber")
	var feed := SPINDLE+UP*1.682+X*0.127
	s.rod(feed,feed+X*0.070,0.059,&"graphite",0.007)
	for i in 3:
		var arm := Basis(X,i*TAU/3+0.4)*UP
		var grip := feed+X*0.109+arm*0.165
		s.rod(feed+X*0.044,grip,0.009,&"machined",0,10)
		s.rod(grip-arm*0.012,grip+arm*0.048,0.017,&"graphite",0.006,12)
	var selector := SPINDLE+UP*1.683+FRONT*0.138
	s.rod(selector-FRONT*0.024,selector+FRONT*0.017,0.060,&"teal",0.003)
	s.rod(selector+FRONT*0.017,selector+FRONT*0.024,0.042,&"machined")
	for i in 11:
		var mark := Basis(FRONT,(i-5)*0.37)
		s.block(selector+FRONT*0.017+mark.y*0.049,Vector3(0.002,0.009,0.002),&"yellow" if i==7 else &"ivory",mark)
	s.round_box(selector+FRONT*0.037,Vector3(0.022,0.072,0.031),&"graphite",0.005,Basis(FRONT,0.75),2)

func _readout() -> void:
	var pivot := Vector3(-0.506,1.589,0.26)
	s.rod(Vector3(-0.13,1.589,0.26), pivot,0.026,&"machined")
	s.rod(pivot-UP*0.053,pivot+UP*0.053,0.046,&"graphite",0.005)
	s.rod(pivot,pivot+FRONT*0.322,0.025,&"machined")
	var box := Vector3(-0.506,1.632,-0.079)
	s.shell(box,Vector3(0.389,0.279,0.124),&"ivory",0.037,0.014)
	s.shell(box+FRONT*0.061,Vector3(0.350,0.244,0.019),&"graphite",0.023,0.005)
	for row in 3:
		var at := box+UP*(0.070-0.07*row)+FRONT*0.072
		s.shell(at-X*0.035,Vector3(0.237,0.053,0.006),&"rubber",0.007,0.002,Basis.IDENTITY,2)
		s.rod(at+X*0.123-FRONT*0.003,at+X*0.123+FRONT*0.014,0.020,&"yellow" if row == 0 else &"slate",0.003,12)
		# The three-axis readout is a fixed instrument face, not a switch.
		for digit in 5:
			var pos := at+X*(0.037-digit*0.037)+FRONT*0.003
			var mask: int = [[126,48,109,91,126],[126,126,121,126,126],[126,51,126,126,126]][row][digit]
			for k in 7:
				if mask & (1 << (6-k)):
					var shift := Vector2(0,0.016) if k == 0 else Vector2.ZERO
					if k in [1,2,4,5]:
						shift = Vector2(-0.010 if k <= 2 else 0.010, 0.008 if k in [1,5] else -0.008)
					elif k == 3:
						shift.y = -0.016
					var width := 0.017 if k in [0,3,6] else 0.003
					_segment(pos+Vector3(shift.x,shift.y,0),width,0.003 if width>0.01 else 0.013)
		_segment(at+Vector3(-0.020,-0.015,-0.003),0.005,0.005)

func _segment(at: Vector3, w: float, h: float) -> void:
	var dx := X*w*0.5
	var dy := UP*h*0.5
	var p := at+FRONT*0.0005
	s._face(&"sky_lens",PackedVector3Array([p-dx-dy,p+dx-dy,p+dx+dy,p-dx+dy]),FRONT)

func _work_light() -> void:
	var elbow := Vector3(0.368,1.694,-0.064)
	var cap := Vector3(0.379,1.517,-0.298)
	s.rod(Vector3(0.132,1.677,0.127),elbow,0.017,&"graphite")
	s.rod(elbow-X*0.033,elbow+X*0.033,0.036,&"graphite",0.005)
	s.rod(elbow,cap,0.012,&"machined")
	var aim := Vector3(-0.53,-0.83,-0.16).normalized()
	s.turn(cap,cap+aim,[Vector2(-0.025,0.029),Vector2(-0.018,0.038),Vector2(0.016,0.038),
		Vector2(0.035,0.063),Vector2(0.086,0.084),Vector2(0.095,0.082),
		Vector2(0.095,0.074),Vector2(0.066,0.067)],&"teal")
	s.rod(cap+aim*0.068,cap+aim*0.083,0.066,&"ivory",0.004)

## A short original stroke alphabet. The head transfer wraps around the
## leading radius of the belt pressing instead of floating on a nameplate.
const LETTERS := {
	"V": [[0,0,0.4,1], [0.4,1,0.8,0]],
	"M": [[0,1,0,0], [0,0,0.4,0.55], [0.4,0.55,0.8,0], [0.8,0,0.8,1]],
	"-": [[0.14,0.54,0.66,0.54]],
	"2": [[0,0,0.8,0], [0.8,0,0.8,0.4], [0.8,0.4,0,0.75], [0,0.75,0,1], [0,1,0.8,1]],
	"7": [[0,0,0.8,0], [0.8,0,0.18,1]],
	"X": [[0,0,0.8,1], [0,1,0.8,0]],
	"Y": [[0,0,0.4,0.5], [0.4,0.5,0.8,0], [0.4,0.5,0.4,1]],
	"Z": [[0,0,0.8,0], [0.8,0,0,1], [0,1,0.8,1]],
}

func _stroke(start: Vector3, end: Vector3, width: float, key: StringName, curved: bool) -> void:
	var tangent := start.direction_to(end)
	var side := tangent.cross(FRONT)*width*0.5
	var steps := ceili(start.distance_to(end)/0.008) if curved else 1
	for k in steps:
		var a := start.lerp(end,float(k)/steps)
		var b := start.lerp(end,float(k+1)/steps)
		var corners := PackedVector3Array([a-side,b-side,b+side,a+side])
		if curved:
			for i in 4:
				var d := maxf(absf(corners[i].x)-0.0165,0)
				corners[i].z = -0.321-sqrt(0.171*0.171-d*d)
		s._face(key,corners,FRONT)

func _prints() -> void:
	for i in 5:
		var p := Vector3(0.050-i*0.039,1.937,0)
		for line in LETTERS["VM-27"[i]]:
			_stroke(p-Vector3(line[0],line[1],0)*0.032,p-Vector3(line[2],line[3],0)*0.032,0.006,&"graphite",true)
	for i in 3:
		var band := Vector3(0.129-0.019*i,1.938,0)
		_stroke(band,band+Vector3(-0.014,-0.034,0),0.010,&"teal",true)
		var origin := Vector3(-0.434,1.713-i*0.070,-0.155)
		for line in LETTERS["XYZ"[i]]:
			_stroke(origin-Vector3(line[0],line[1],0)*0.022,origin-Vector3(line[2],line[3],0)*0.022,0.003,&"yellow",false)
	# The limit rail carries a centre-zero scale, with a longer index
	# every 100 mm. Wear is confined to where the stock drags on the bed.
	for i in range(-30,31):
		var p := Vector3(i*0.02,1.058,-0.487)
		_stroke(p,p-UP*(0.013 if i%5==0 else 0.007),0.002,&"graphite",false)
	for run in [[-0.376,0.212,-0.465],[-0.216,0.109,-0.438],[-0.142,0.303,-0.356],
			[-0.187,0.053,-0.324],[-0.212,0.167,-0.252],[-0.09,0.186,-0.138]]:
		var a := Vector3(run[0],1.1355,run[2])
		var b := Vector3(run[1],1.1355,run[2])
		var mid := a.lerp(b,0.61)
		s._face(&"cast",PackedVector3Array([a,mid+FRONT*0.001,b,mid-FRONT*0.002]),UP)
	# The mushroom and feed wheel sit beside a worn lower lip.
	for x in [-0.09,0.026,0.113]:
		var p := Vector3(x,0.809,-0.4026)
		s._face(&"machined",PackedVector3Array([p,p-X*0.023+UP*0.002,p-X*0.059,p-X*0.017-UP*0.003]),FRONT)
