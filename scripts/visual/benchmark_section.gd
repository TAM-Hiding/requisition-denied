extends "res://scripts/visual/formed.gd"
## East bay 02. This is a replacement finish on the original wall and slab.
## Local X follows the wall, +Z faces the aisle. All dimensions are in metres.
const FLOOR := Basis(Vector3.RIGHT, -PI * .5)
const ACROSS := Basis(Vector3.UP, PI * .5)

static func install(parent: Node3D, face: float, span: float, apron: float) -> void:
	var kit := IndustrialKit.new(parent, "EastReturnAir", Vector3(face, 0, 1.75 * span), -PI * .5)
	kit.mount.set_meta(&"benchmark_asset", "section")
	if not mounted(kit.mount, "PressingsAndSlab", "east_return"):
		var skin := new()
		# Enable the colour attribute before any tie plug or slab uses a pour finish.
		for key: StringName in [&"concrete", &"concrete_light", &"concrete_sealed"]:
			skin._surface(key).set_color(Color.WHITE)
		var width := span * .5 - .022
		skin.apron_floor(width, apron)
		skin.wall(width)
		skin.fit(kit.mount, "PressingsAndSlab", "east_return")
	var wear := new()
	wear.contact_marks()
	wear.fit(kit.mount, "ContactMarks").set_meta(&"finish_only", true)
	var stencil := kit.lettering("02", Vector3(.64, 3.28, .033), .84, .85, Color("495c52"))
	stencil.font_size *= 4
	stencil.pixel_size /= 4
	kit.lettering("E  /  RETURN", Vector3(.64, 2.76, .033), .74, .105, Color("495c52"))
	kit.lettering("RA  02", Vector3(.405, 1.842, .052), .32, .066, Color("f8eeda"))
	kit.lettering("FILTER ACCESS", Vector3(.914, 1.842, .052), .53, .049, Color("293738"))
	kit.lettering("KEEP CLEAR", Vector3(.627, .0037, .766), .97, .107, Color("ecd193"), -PI*.5)

## Give each pour a different trowel direction. Only fine relief and roughness
## repeat. Broad colour, the edge of the pour and the darker contact under
## the skirting are interpolated from a coarse, non-repeating vertex grid.
func slab(at: Vector3, size: Vector3, key: StringName, pose: Basis) -> void:
	var h := size * .5
	var bevel := .005
	var rim := PackedVector3Array()
	var land := PackedVector3Array()
	var rear := PackedVector3Array()
	for p: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		land.append(at + pose * Vector3((h.x-bevel)*p.x, (h.y-bevel)*p.y, h.z))
		rim.append(at + pose * Vector3(h.x*p.x, h.y*p.y, h.z-bevel))
		rear.append(at + pose * Vector3(h.x*p.x, h.y*p.y, -h.z))
	var tool := _surface(key)
	tool.set_color(Color.WHITE)
	_face(key, rear, -pose.z)
	for i in 4:
		var j := (i+1)%4
		var out := (rim[j]-rim[i]).cross(pose.z)
		_face(key, PackedVector3Array([rear[i],rear[j],rim[j],rim[i]]), out)
		_face(key, PackedVector3Array([rim[i],rim[j],land[j],land[i]]), pose.z)
	var angle := at.x*.5 - at.z*.36
	var u := pose.x.rotated(pose.z,angle)
	var v := pose.z.cross(u)
	var axis := [0.0,.018,.09,.24,.39,.52,.67,.81,.933,.982,1.0]
	for j in axis.size()-1:
		for i in axis.size()-1:
			for k: int in [0,2,1,1,2,3]:
				var x: float = axis[i+k%2]
				var y: float = axis[j+k/2]
				var point := land[0] + (land[1]-land[0])*x + (land[3]-land[0])*y
				var edge := minf(minf(x,1.-x),minf(y,1.-y))
				var tone := .88 + .022*sin(8*x + angle)*cos(3*y) + .013*sin(13*y+x*5)
				tone -= .068 * (1.0-smoothstep(0,.053,edge))
				if pose == FLOOR:
					tone -= .34 * (1.0-smoothstep(.04,.33,point.z))
				else:
					tone += .039*signf(at.x)
				tool.set_color(Color(tone,tone,tone))
				tool.set_uv(Vector2(point.dot(u),point.dot(v)) / FacilityPalette.tile_metres(key))
				tool.set_normal(pose.z)
				tool.set_tangent(Plane(u,1.0))
				tool.add_vertex(point)
	tool.set_color(Color.WHITE)

## Pressed air-return cassettes meet an angled sill. The dark area behind the
## fins is an actual void between the return lip and the back of the housing.
func wall(width: float) -> void:
	var pitch := width * .5
	block(Vector3(0, 1.081, .024), Vector3(width, 2.16, .004), "rubber")
	for sign_x: float in [-1, 1]:
		var x := sign_x * pitch * .5
		slab(Vector3(x, 3.11, .018), Vector3(pitch-.018, 1.793, .024), "concrete_light", Basis.IDENTITY)
		for end: float in [-1, 1]:
			for y: float in [2.41, 3.81]:
				var tie := Vector3(x + end*(pitch*.5-.14),y,.030)
				rod(tie, tie + Vector3.BACK*.002, .023, "concrete_sealed", 0, 16)
				rod(tie + Vector3.BACK*.002, tie + Vector3.BACK*.003, .017, "concrete", 0, 16)
		shell(Vector3(x, 1.166, .030), Vector3(pitch-.011, 1.911, .008), "service_green", .019, .003)
		# Hat channel returns. Fasteners land on the folded perimeter flanges.
		for end: float in [-1,1]:
			var edge := x + end*(pitch*.5-.061)
			round_box(Vector3(edge,1.168,.035), Vector3(.056,1.878,.016), "service_green", .004, Basis.IDENTITY, 2)
			for y: float in [.29, 1.14, 2.04]:
				var pin := Vector3(edge, y, .043)
				rod(pin, pin+Vector3.BACK*.0017,.014,"graphite",0,12)
				tube(pin+Vector3.BACK*.0017,pin+Vector3.BACK*.006,.0095,"galvanized",6)
		# A folded kick plate protects the lower edge from cart wheels.
		panel([Vector2(-.026,.002), Vector2(-.026,.214), Vector2(-.036,.214),
			Vector2(-.049,.196),Vector2(-.049,.059),Vector2(-.043,.052),
			Vector2(-.043,.014),Vector2(-.051,.002)],pitch-.012, Vector3(x,0,0),"graphite",ACROSS)
		for end: float in [-1,1]:
			slot(Vector3(x+end*(pitch*.5-.106),.129,.049))
		var panel_width := pitch-.244
		if sign_x < 0:
			# Parallel swages keep the adjacent blank sheet stiff.
			for y: float in [.49,.73,1.561,1.801]:
				shell(Vector3(x,y,.037),Vector3(panel_width-.084,.085,.012),"service_green",.042,.005)
			shell(Vector3(x,1.12,.038),Vector3(panel_width,.29,.016),"graphite",.027,.006)
			for step in 2:
				round_box(Vector3(x,1.08+step*.08,.048), Vector3(panel_width-.031,.055,.006), "rubber", .002, Basis.IDENTITY, 2)
		else:
			air_return(x-.079, panel_width-.152)
	panel([Vector2(-.008,2.11), Vector2(-.008,2.22), Vector2(-.03,2.22),
		Vector2(-.047,2.172),Vector2(-.047,2.119),Vector2(-.041,2.11)],width,Vector3.ZERO,"galvanized",ACROSS)
	block(Vector3(0,2.138,.047), Vector3(width,.027,.002),"graphite")

func air_return(x: float, w: float) -> void:
	var center := Vector3(x,1.147,0)
	shell(center+Vector3.BACK*.035,Vector3(w,1.625,.005),"rubber",.055,.002)
	# Pressed frame and center bridge leave two through apertures. The old
	# wall behind them is the dark back of this shallow, nonfunctional cutaway.
	var lower := .345
	var upper := 1.949
	var edge := w*.5-.0105
	var opening := w-.199
	var rail := edge-opening*.5
	for sign_x: float in [-1,1]:
		var side := x+sign_x*(edge-rail*.5)
		round_box(Vector3(side,1.147,.041), Vector3(rail,upper-lower,.012),"cream",.002,Basis.IDENTITY,2)
		for y: float in [.399,1.15,1.893]:
			slot(Vector3(side,y,.047))
	for bounds: Vector2 in [Vector2(lower,.524),Vector2(1.066,1.14),Vector2(1.682,upper)]:
		block(Vector3(x,(bounds.x+bounds.y)*.5,.041),Vector3(opening,bounds.y-bounds.x,.012),"cream")
	shell(Vector3(x,1.842,.048),Vector3(w-.19,.108,.003),"ivory",.008,.001,Basis.IDENTITY,2)
	block(Vector3(x-.278,1.842,.050),Vector3(.363,.108,.001),"teal")
	# Two banks of downturned folded vanes. The intervening rails carry the
	# filter frame. A short return lip remains visible from ground level.
	for y: float in [.795,1.411]:
		for i in 11:
			var at := Vector3(x,y+(i-5)*.046,.039)
			panel([Vector2(0,.014),Vector2(-.012,-.003),Vector2(-.012,-.014),
				Vector2(-.010,-.014),Vector2(-.010,-.003),Vector2(.001,.013)],w-.219,at,"slate",ACROSS)
		for sign_x: float in [-1,1]:
			round_box(Vector3(x+sign_x*(w*.5-.104),y,.047),Vector3(.014,.542,.008),"graphite",.002,Basis.IDENTITY,2)
	for sign_x: float in [-1,1]:
		var at := Vector3(x + sign_x*(w*.5-.142),1.105,.047)
		shell(at,Vector3(.085,.031,.007),"yellow",.009,.002,Basis.IDENTITY,2)
		block(at+Vector3.BACK*.004,Vector3(.014,.031,.001),"graphite")

## Two halves of a slotted quarter-turn head. A recessed drive channel
## separates the lands above the dark thrust washer.
func slot(at: Vector3) -> void:
	rod(at,at+Vector3.BACK*.002,.021,"rubber",0,16)
	rod(at+Vector3.BACK*.002,at+Vector3.BACK*.003,.016,"graphite",0,16)
	var half_cap := []
	for i in 10:
		var angle := lerpf(.11,PI-.11,i/9.)
		half_cap.append(Vector2(cos(angle),sin(angle))*.016)
	for i in 2:
		var rotation := Basis(Vector3.BACK,.09+.4*sin(at.x*9+at.y*7)+PI*i)
		panel(half_cap,.002,at+Vector3.BACK*.004,"machined",rotation)

## Narrow contact scuffs on the leading fold, and two paint checks on the
## removable panel. Keep wear off the broad fields of the powder coating.
func contact_marks() -> void:
	for mark: Vector3 in [Vector3(.216,.075,.183),Vector3(.133,.067,.056),
			Vector3(-.119,.078,.074), Vector3(-.25,.069,.116)]:
		panel([Vector2(-.48,.06),Vector2(-.37,-.17),Vector2(.22,-.015),Vector2(.33,-.10),
			Vector2(.51,.15),Vector2(.30,.09),Vector2(-.02,.18),Vector2(-.19,.05)],
			.0004,Vector3(mark.x,mark.y,.0492),"cast",Basis.from_scale(Vector3(mark.z,.012,1)))
	for x: float in [-.106,.106]:
		block(Vector3(x,.153,.0493),Vector3(.004,.015,.0006),"yellow")
		block(Vector3(x,.142,.0542),Vector3(.004,.005,.0004),"yellow")

func apron_floor(width: float, depth: float) -> void:
	# Full thickness below y=0 is only visible on the isolated section.
	# Keep the original finish datum and the existing aisle stripe exposed.
	var cut := 1.12
	var outer := depth+.010-cut-.014
	slab(Vector3(0,-.0206,cut+outer*.5+.014),Vector3(width,outer,.044),"concrete",FLOOR)
	slab(Vector3(0,-.0206,(cut+.010)*.5),Vector3(width,cut-.010,.044),"concrete_sealed",FLOOR)
	block(Vector3(0,-.002,cut+.007),Vector3(width,.005,.019),"rubber")
	# Painted service clearance encloses the removable filter, short of the aisle.
	for end: float in [-1,1]:
		var side := .627 + end*.563
		block(Vector3(side,.002,.674), Vector3(.035,.001,.545), "floor_yellow")
		block(Vector3(side-end*.114,.002,.93), Vector3(.218,.001,.035), "floor_yellow")
	# Flush removable sill grating. Short webs leave open longitudinal slots.
	# Offset the ends clear of the stock rack and column base shoe.
	var grate := width-.5-.82
	var midpoint := (.82-.5)*.5
	shell(Vector3(midpoint,.0018,.218),Vector3(grate,.161,.002),"rubber",.016,.0008,FLOOR,3)
	for end: float in [-1,1]:
		var length := grate*.5-.015
		var x := midpoint+end*(length*.5+.007)
		for edge: float in [-1,1]:
			box_strip(x, .218+edge*.072, length, .011)
			var cap := x+edge*(length*.5-.026)
			box_strip(cap,.218,.052,.133)
			var p := Vector3(cap,.005,.218)
			rod(p,p+Vector3.UP*.001,.018,"graphite",0,16)
			rod(p+Vector3.UP*.001,p+Vector3.UP*.002,.013,"machined",0,16)
			tube(p+Vector3.UP*.002,p+Vector3.UP*.0025,.006,"graphite",6)
		for i in 5:
			var z := .218+(i-2)*.027
			# A shallow chamfer catches light along the removable bar stock.
			panel([Vector2(.0055,-.001),Vector2(.0055,.0004),Vector2(.0048,.001),
				Vector2(-.0048,.001),Vector2(-.0055,.0004),Vector2(-.0055,-.001)],
				length-.104,Vector3(x,.004,z),"galvanized",ACROSS)
		for i in 5:
			box_strip(x+(i-2)*length/6,.218,.016,.132,.0038)

func box_strip(x: float, z: float, length: float, width: float, y := .004) -> void:
	block(Vector3(x,y,z), Vector3(length,.002,width), "galvanized")
