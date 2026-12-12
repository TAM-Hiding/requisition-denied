class_name HallEnvelope
extends RefCounted
## A four-bay steel shed built around the existing crane envelope. Dimensions
## are hall-local metres. The original slab, wall and roof retain their datums.
var hall: Node3D
var root := Node3D.new()
var support := StaticBody3D.new()
var skin := MachineSkin.new()
var width: float
var depth: float
var height: float
var bays: int

static func install(source: Node3D) -> void:
	var envelope := HallEnvelope.new()
	envelope.build(source)

func build(source: Node3D) -> void:
	hall = source
	width = hall.width
	depth = hall.depth
	height = hall.ceiling_height
	bays = hall.BAYS
	root.name = "HallEnvelope"
	hall.add_child(root)
	support.name = "RoofFabrication"
	support.collision_mask = 0
	support.set_meta(PhysicalContactSound.MATERIAL, &"steel")
	support.set_meta(&"no_fasteners", true)
	root.add_child(support)
	for bay in bays:
		floor_panels(bay)
		wall_panels(bay)
		roof_deck(bay)
		if bay < bays - 1:
			portal((bay + 1) * depth / bays)
		finish_batch("FrameBay%d" % (bay + 1))
	end_walls()
	mezzanine_fascia()
	finish_batch("EndWallsAndDeck")
	extractor_plenum()

func finish_batch(title: String) -> void:
	var mesh := skin.fit(root,title)
	for i in mesh.mesh.get_surface_count():
		var used := mesh.mesh.surface_get_material(i)
		var key := used.resource_name
		if key in ["concrete", "concrete_light", "concrete_sealed", "floor_yellow",
				"service_green", "graphite", "roof_steel", "slate", "cast", "galvanized"]:
			mesh.set_surface_override_material(i, FacilityPalette.architecture(key))
		else:
			mesh.set_surface_override_material(i, FacilityPalette.get_metric_surface(key))
	skin = MachineSkin.new()

func box(at: Vector3, size: Vector3, finish: String, solid := false, basis := Basis.IDENTITY) -> void:
	# One muted tone per pour. The existing vertices carry the tint, so
	# joints stay visible without a repeating image or extra draw calls.
	if finish in ["concrete", "concrete_light", "concrete_sealed"]:
		var tone := 0.98 + 0.018 * sin(at.dot(Vector3(3.17, 1.91, 4.63)))
		skin._surface(finish).set_color(Color(tone, tone, tone))
	skin.block(at,size,finish,basis)
	if solid:
		solid_box(at,size,basis)

func solid_box(at: Vector3, size: Vector3, basis: Basis) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var node := CollisionShape3D.new()
	node.shape = shape
	node.transform = Transform3D(basis,at)
	support.add_child(node)

func chord(a: Vector3, b: Vector3, gauge: Vector2, finish: String, solid := false) -> void:
	var direction := a.direction_to(b)
	box((a+b)*.5,Vector3(gauge.x,a.distance_to(b),gauge.y),finish,solid,Basis(Quaternion(Vector3.UP,direction)))

func floor_panels(bay: int) -> void:
	var span := depth/bays
	var middle := (bay+.5)*span
	# Service apron, twin inset distribution trenches and distinct poured
	# panels leave the center available for stock, trolley and vehicle travel.
	for side: float in [-1,1]:
		var lane := width*.25*side
		# Individual covers rest flush on the original slab and retain its support.
		for i in 4:
			var z := (bay+(i+.5)/4)*span
			skin.casting(Vector3(lane,.003,z),Vector3(.46,.006,span*.25-.013),"cast",.022)
			for end: float in [-1,1]:
				var p := Vector3(lane,.007,z+end*(span*.125-.070))
				box(p,Vector3(.105,.002,.025),"rubber")
				for x: float in [-.174,.174]:
					skin.tube(p+Vector3(x,.001,0),p+Vector3(x,.004,0),.013,"graphite",6)
			for rib in 6:
				box(Vector3(lane,.008,z+(rib-2.5)*.205),Vector3(.30,.002,.009),"galvanized")
		for edge: float in [-1,1]:
			box(Vector3(lane+edge*.242,.004,middle),Vector3(.020,.006,span-.012),"galvanized")
		var stripe := side*2.22
		for end: float in [-1,1]:
			var boundary := middle+end*(span*.5-.24)
			box(Vector3(stripe,.004,boundary),Vector3(.065,.002,.47),"floor_yellow")
			box(Vector3(stripe+side*.23,.004,boundary+end*.20),Vector3(.49,.002,.065),"floor_yellow")
		for column in 2:
			var center := side*(1.11+column*2.22)
			box(Vector3(center,.0008,middle),Vector3(2.201,.0016,span-.024),"concrete_sealed" if column == 0 else "concrete")
		# Edge work pads have independent expansion joints.
		for row in 2:
			if side > 0 and bay == 1 and row == 1:
				preload("res://scripts/visual/benchmark_section.gd").install(
					root, width * .5, span, width*.25-.28)
				continue
			var z := (bay+(row+.5)*.5)*span
			box(Vector3(side*(width*.375+.13),.0007,z),Vector3(width*.25-.28,.0014,span*.5-.022),"concrete")
	if bay == 0 or bay == bays-1:
		for i in 9:
			var x := -1.56 + i*.39
			box(Vector3(x,.003,middle),Vector3(.21,.002,.25),"floor_yellow",false,Basis(Vector3.UP,-.44))

func wall_panels(bay: int) -> void:
	var span := depth/bays
	var center := (bay+.5)*span
	for side: float in [-1,1]:
		var face := side*width*.5
		# A painted plinth and cove wrap the precast shell. Omit both
		# pieces at the personnel opening instead of drawing over the door.
		for p in 4:
			var z := (bay+(p+.5)*.25)*span
			var opening: bool = side < 0 and absf(z-hall.STORAGE_DOOR_A.z) < span*.125 + hall.STORAGE_DOOR_WIDTH*.5
			# The E02 half-bay replaces the matching floor pad above,
			# the lower pressings, and the first precast course only.
			var return_panel := side > 0 and bay == 1 and p >= 2
			if not opening and not return_panel:
				box(Vector3(face-side*.026,1.08,z),Vector3(.018,2.15,span*.25-.014),"service_green")
				box(Vector3(face-side*.040,.103,z),Vector3(.022,.199,span*.25-.014),"graphite")
				box(Vector3(face-side*.037,2.142,z),Vector3(.014,.043,span*.25-.014),"galvanized")
			for row in 3:
				if return_panel and row == 0:
					continue
				var y := 3.11+row*1.82
				box(Vector3(face-side*.018,y,z),Vector3(.022,1.793,span*.25-.020),"concrete_light")
				for end: float in [-1,1]:
					var at := Vector3(face-side*.032,y-.70,z+end*(span*.125-.14))
					# Form ties and a close-set washer at the old shutter joint.
					skin.tube(at,at+Vector3(-side*.003,0,0),.025,"cast",6)
		for y: float in [7.54,8.86,10.37]:
			box(Vector3(face-side*.054,y,center),Vector3(.095,.12,span-.36),"graphite",true)
		clerestory(side,center,span)
		if side > 0 and bay >= bays-2:
			tray_dropout(face,center+span*.21)
		var plaque := IndustrialKit.new(root,"ColumnLocation",Vector3(face-side*.046,2.72,center-.39*span),PI*.5*-side)
		plaque.enamel(Vector3.ZERO,Vector2(.78,.33),"%02d" % (bay+1),"W" if side < 0 else "E")
		plaque.finish()

func clerestory(side: float, center: float, span: float) -> void:
	var wall_x := side*width*.5
	var y := height-1.65
	# Illuminated translucent cassettes sit in black rubber seals. Projecting
	# sills, intermediate mullions and shallow angled fins reveal their depth.
	for index in 4:
		var z := center + (index-1.5)*span*.207
		box(Vector3(wall_x-side*.041,y,z),Vector3(.06,.89,span*.194),"graphite")
		box(Vector3(wall_x-side*.079,y,z),Vector3(.025,.70,span*.182),"clerestory")
		for rail: float in [-1,1]:
			box(Vector3(wall_x-side*.102,y+rail*.389,z),Vector3(.140,.061,span*.194),"galvanized",true)
			box(Vector3(wall_x-side*.098,y,z+rail*span*.093),Vector3(.081,.84,.040),"roof_steel")
		for pane: float in [-.22,.22]:
			box(Vector3(wall_x-side*.106,y,z+pane),Vector3(.03,.70,.023),"slate")
		for louvre: float in [-.15,.14]:
			box(Vector3(wall_x-side*.125,y+louvre,z),Vector3(.076,.016,span*.180),"roof_steel",false,Basis(Vector3.BACK,side*.34))

func roof_deck(bay: int) -> void:
	# A single corrugated skin section between each pair of primary frames.
	# The shallow formed ridges are within the original roof contact tolerance.
	var span := depth/bays
	var roof_y := height-.006
	for i in 14:
		var z := bay*span+i*span/14
		var increment := span/14
		var path := [Vector2(z,roof_y), Vector2(z+increment*.18,roof_y-.012),
			Vector2(z+increment*.48,roof_y-.012),Vector2(z+increment*.64,roof_y),Vector2(z+increment,roof_y)]
		for j in 4:
			var a: Vector2=path[j]
			var b: Vector2=path[j+1]
			skin._face("roof_steel",PackedVector3Array([Vector3(-width*.5,a.y,a.x),Vector3(width*.5,a.y,a.x),
				Vector3(width*.5,b.y,b.x),Vector3(-width*.5,b.y,b.x)]),Vector3.DOWN)

func portal(z: float) -> void:
	var top := height-.48
	var half := width*.5
	# Riveted haunches taper into a triangulated lower chord. The crane
	# travels below the chord and the triangular openings remain flyable.
	for side: float in [-1,1]:
		var post := side*(half-.23)
		var knee := side*(half-2.58)
		var tail := side*(half-4.50)
		var toe := Vector3(post,top-1.67,z)
		var splice := Vector3(knee,top-.74,z)
		var cutoff := Vector3(tail,top-.61,z)
		chord(toe,splice,Vector2(.14,.22),"service_green",true)
		chord(splice,cutoff,Vector2(.12,.19),"service_green",true)
		chord(toe,Vector3(post,top,z),Vector2(.08,.19),"graphite",true)
		var mid := toe.lerp(splice,.46)
		var summit := Vector3(mid.x,top-.15,z)
		chord(toe,summit,Vector2(.078,.104),"roof_steel",true)
		chord(summit,splice,Vector2(.078,.104),"roof_steel",true)
		chord(splice,Vector3(knee,top-.14,z),Vector2(.075,.10),"roof_steel",true)
		chord(splice,Vector3(tail,top-.14,z),Vector2(.078,.104),"roof_steel",true)
		box(Vector3(post,1.15,z),Vector3(.46,2.30,.392),"service_green")
		for end: float in [-1,1]:
			var at := splice+Vector3(0,.10,.116*end)
			box(at,Vector3(.43,.28,.026),"cast")
			for x: float in [-.145,0,.145]:
				for h: float in [-.077,.077]:
					var stud := at+Vector3(x,h,end*.016)
					skin.tube(stud,stud+Vector3.BACK*end*.024,.022,"machined",6)
		for foot_x: float in [-.20,.20]:
			for foot_z: float in [-.23,.23]:
				var lug := Vector3(post+foot_x,.13,z+foot_z)
				skin.tube(lug,lug+Vector3.UP*.044,.035,"galvanized",6)
	var end_x := half-4.5
	box(Vector3(0,top-.61,z),Vector3(2*end_x,.115,.19),"service_green",true)
	for i in 6:
		var x0 := lerpf(-end_x,end_x,i/6.0)
		var x1 := lerpf(-end_x,end_x,(i+1)/6.0)
		chord(Vector3(x0,top-.17 if i%2==0 else top-.60,z),Vector3(x1,top-.60 if i%2==0 else top-.17,z),Vector2(.073,.098),"roof_steel",true)

func end_walls() -> void:
	for is_rear: bool in [false,true]:
		var edge := depth if is_rear else 0.0
		var inward := -1.0 if is_rear else 1.0
		for i in 8:
			var x := (i-3.5)*width/8
			for course in 3:
				var y := 5.32 + course*1.88
				box(Vector3(x,y,edge+inward*.020),Vector3(width/8-.026,1.855,.02),"concrete_light")
			box(Vector3(x,height-1.28,edge+inward*.065),Vector3(width/8-.026,.64,.078),"roof_steel")
			for flute in 8:
				box(Vector3(x+(flute-3.5)*.23,height-1.28,edge+inward*.106),Vector3(.021,.62,.021),"slate")
		for side: float in [-1,1]:
			var x := side*(width*.5-1.3)
			for h: float in [4.5,6.38,8.26]:
				box(Vector3(x,h,edge+inward*.038),Vector3(2.05,.066,.046),"graphite")

func mezzanine_fascia() -> void:
	var front: float = hall.deck_front
	var y: float = hall.deck_height
	# Knee plates land behind the walkway face and leave the stair mouth open.
	for i in 9:
		var x := (i-4)*width/9.0
		box(Vector3(x,y-.135,front-.014),Vector3(width/9-.020,.20,.023),"service_green")
		for side: float in [-1,1]:
			var at := Vector3(x+side*width/22,y-.15,front-.028)
			skin.tube(at,at+Vector3.FORWARD*.019,.018,"machined",6)

## Folded sheet transition between the rear exhaust duct and its square
## builder's opening. Nothing covers the existing independent rotor.
func extractor_plenum() -> void:
	var center := Vector3(-1.70,7.40,depth)
	var faces := PackedVector3Array()
	for sector in 16:
		var inner := PackedVector3Array()
		var outer := PackedVector3Array()
		for j in 2:
			var angle := TAU*(sector+j)/16
			var axis := Vector3(cos(angle),sin(angle),0)
			inner.append(center+axis*2.08+Vector3.FORWARD*.29)
			var edge := minf(2.73/absf(axis.x) if absf(axis.x) > .001 else 100.0,
					2.43/absf(axis.y) if absf(axis.y) > .001 else 100.0)
			outer.append(center+axis*edge+Vector3.FORWARD*.12)
		var front := PackedVector3Array([inner[0],inner[1],outer[1],outer[0]])
		skin._face("service_green",front,Vector3.FORWARD)
		skin._face("graphite",PackedVector3Array([outer[0],outer[1],outer[1]+Vector3.BACK*.12,outer[0]+Vector3.BACK*.12]),outer[0]-center)
		for index: int in [0,1,2,0,2,3]:
			faces.append(front[index])
		var stud := inner[0].lerp(outer[0],.76)+Vector3.FORWARD*.008
		skin.tube(stud,stud+Vector3.FORWARD*.022,.029,"galvanized",6)
	var collision := ConcavePolygonShape3D.new()
	collision.backface_collision = true
	collision.set_faces(faces)
	var node := CollisionShape3D.new()
	node.name = "ExhaustFascia"
	node.shape = collision
	support.add_child(node)
	finish_batch("RearExhaustPlenum")

## Twin instrument drops follow the east cable tray back to the wall. The
## narrow conduit stand-offs stay behind the existing overhead travel route.
func tray_dropout(wall_x: float, z: float) -> void:
	var at := Vector3(wall_x-.105,5.76,z)
	box(at,Vector3(.19,.42,.61),"service_green",true)
	box(at+Vector3.LEFT*.102,Vector3(.018,.36,.56),"galvanized")
	for i in 2:
		var offset := (i-.5)*.19
		var top := Vector3(wall_x-.70,6.85,z-.46+offset)
		var elbow := Vector3(wall_x-.12,6.85,z-.46+offset)
		var turn := Vector3(wall_x-.12,6.56,z+offset)
		var inlet := Vector3(wall_x-.12,5.97,z+offset)
		var path := [top,elbow,turn,inlet]
		for j in 3:
			var a: Vector3=path[j]
			var b: Vector3=path[j+1]
			skin.tube(a,b,.025,"galvanized",8)
			var axis := a.direction_to(b)
			solid_box((a+b)*.5,Vector3(.045,a.distance_to(b),.045),Basis(Quaternion(Vector3.UP,axis)))
		for y: float in [6.05,6.43]:
			var clamp_at := Vector3(wall_x-.12,y,z+offset)
			skin.tube(clamp_at,clamp_at+Vector3.UP*.035,.033,"cast",8)
		for h: float in [-.13,.13]:
			var stud := at+Vector3(-.12,h,offset*2)
			skin.tube(stud,stud+Vector3.LEFT*.011,.018,"machined",6)
