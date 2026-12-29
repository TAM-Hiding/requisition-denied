extends RefCounted
## Static trim, batched per finish at each independently moving attachment.
## Coordinates here are millimetres. No shapes, storage or grip frames.
const WEB := &"rubber"
const STEEL := &"machined"
const CAST := &"cast"
const SIGNAL := &"yellow"
const OLIVE := &"olive"
var skin := MachineSkin.new()

func part(size: Vector3, center: Vector3, finish: StringName, bevel := 0., yaw := 0.) -> void:
	var pose := Basis(Vector3.UP,yaw)
	if bevel > 0:
		# Castings are formed in XZ. Face the folded edge along the bag's Z.
		skin.casting(center*.001, Vector3(size.x,size.z,size.y)*.001, finish, bevel*.001,
			pose * Basis(Vector3.RIGHT,PI/2))
	else:
		skin.block(center*.001,size*.001,finish,pose)

func satchel(shell: Node3D) -> void:
	var key := "SatchelTrim"
	if MachineSkin.cached(shell,"SatchelTrim",key): return
	# Folded lid with bound edge, gussets, boot and stitched document pocket.
	# The shell ends at ±125 mm. Keep the boot proud of both faces,
	# including when the empty bag compresses the whole trim stack.
	part(Vector3(620,87,260),Vector3(0,-153,0),WEB,21)
	part(Vector3(612,116,257),Vector3(0,143,4),OLIVE,19)
	part(Vector3(600,17,9),Vector3(0,88,134),WEB,5)
	part(Vector3(285,139,19),Vector3(0,-21,132),CAST,19)
	part(Vector3(271,125,14),Vector3(0,-21,138),OLIVE,14)
	part(Vector3(239,10,5),Vector3(0,17,146),WEB)
	part(Vector3(18,21,7),Vector3(-94,10,150),STEEL,4)
	for i in 20:
		part(Vector3(8,2,2),Vector3(-114+i*12,-73,146),STEEL)
	for side in [-1.,1.]:
		var x: float = side*211
		part(Vector3(31,325,217),Vector3(side*294,5,1),OLIVE,11)
		part(Vector3(11,272,8),Vector3(side*304,3,104),WEB,3)
		part(Vector3(43,387,10),Vector3(x,1,136),WEB,6)
		part(Vector3(34,39,265),Vector3(x,181,3),WEB,4)
		part(Vector3(57,56,14),Vector3(x,50,147),STEEL,9)
		part(Vector3(44,38,8),Vector3(x,50,155),WEB,4)
		part(Vector3(24,14,7),Vector3(x,49,161),SIGNAL,2)
		part(Vector3(33,45,8),Vector3(x,-1,144),CAST,6)
		part(Vector3(60,8,4),Vector3(x,-149,142),STEEL)
	skin.fit(shell,"SatchelTrim",key)
	skin = MachineSkin.new()

func slider(segment: Node3D) -> void:
	if MachineSkin.cached(segment,"Slide","ShoulderSlide"): return
	for side in [-1.,1.]:
		part(Vector3(6,47,21),Vector3(side*24,0,0),STEEL,2)
		part(Vector3(47,7,9),Vector3(0,side*19,10),STEEL,2)
	part(Vector3(48,10,8),Vector3(0,0,10),CAST,2)
	part(Vector3(21,5,3),Vector3(0,0,15),SIGNAL,1)
	skin.fit(segment,"Slide","ShoulderSlide")

func belt(parent: Node3D) -> void:
	var key := "BeltTrim"
	if MachineSkin.cached(parent,"BeltTrim",key): return
	for i in 24:
		var angle := TAU*i/24.
		var center := Vector3(148*sin(angle),0,-125*cos(angle))
		var along := Basis(Vector3.UP,-angle)
		# Tangent length decreases around the sides of the waist.
		var length := 40.-6.*pow(sin(angle),2)
		part(Vector3(length,40,17),center,WEB,0,-angle)
		part(Vector3(length-1,24,5),center+along*Vector3(0,0,-9),OLIVE,0,-angle)
		if i%3==1:
			part(Vector3(13,47,8),center+along*Vector3(0,0,-12),CAST,3,-angle)
	part(Vector3(58,43,11),Vector3(0,0,-141),STEEL,8)
	part(Vector3(43,28,6),Vector3(0,0,-148),WEB,4)
	part(Vector3(24,21,7),Vector3(-6,0,-152),SIGNAL,3)
	part(Vector3(5,30,5),Vector3(13,0,-153),STEEL)
	skin.fit(parent,"BeltTrim",key)
	skin = MachineSkin.new()

func attachment(parent: Node3D,module: WorkshopWearable) -> void:
	var key := "AttachmentTrim" + str([module.footprint,module.pendant_clip,module.accepted_tools])
	if MachineSkin.cached(parent,"AttachmentTrim",key): return
	var w := 50.*module.footprint
	part(Vector3(29,49,8),Vector3(0,22,17),STEEL,4)
	if module.accepted_tools.has(&"wrench"):
		# Open throat for the shaft. The broad spanner head stops on the ears.
		part(Vector3(47,78,16),Vector3(0,0,10),CAST,7)
		for s in [-1.,1.]:
			part(Vector3(9,49,33),Vector3(s*19,3,-11),STEEL,3)
		part(Vector3(46,16,7),Vector3(0,8,-27),WEB,4)
		part(Vector3(11,9,4),Vector3(12,8,-32),SIGNAL,2)
	else:
		var long := module.footprint>1
		var height := 79. if module.pendant_clip else (60. if long else 69.)
		part(Vector3(w,height,40),Vector3.ZERO,OLIVE,9)
		part(Vector3(w-3,11,43),Vector3(0,5-height*.5,0),WEB,4)
		part(Vector3(w-3,26,12),Vector3(0,height*.5-12,-20),CAST,7)
		for x in ([-26.,26.] if long else [0.]):
			part(Vector3(11,height-5,6),Vector3(x,0,-25),WEB,2)
			part(Vector3(16,12,5),Vector3(x,6,-30),STEEL,3)
	skin.fit(parent,"AttachmentTrim",key)
	skin = MachineSkin.new()

func thigh(parent: Node3D) -> void:
	var key := "SocketTrim"
	if MachineSkin.cached(parent,"SocketTrim",key): return
	# Opposing hooked fingers around the inboard receiver rail.
	for side in [-1.,1.]:
		part(Vector3(20,14,51),Vector3(14,side*26,-25),CAST,4)
		part(Vector3(11,20,13),Vector3(21,side*22,-5),STEEL,3)
	part(Vector3(18,39,12),Vector3(-28,0,-72),SIGNAL,5)
	skin.fit(parent,"SocketTrim",key)
	skin = MachineSkin.new()

func dock(parent: Node3D) -> void:
	var key := "DockTrim"
	if MachineSkin.cached(parent,"DockTrim",key): return
	# Paired grip guides and keyed magazine saddle. Keep all four mounting
	# pads, the aft bolt line and the forward arrow accessible.
	for s in [-1.,1.]:
		part(Vector3(14,23,55),Vector3(s*27,21,99),CAST,4)
		part(Vector3(8,18,37),Vector3(s*39,19,99),SIGNAL,3)
		part(Vector3(17,29,112),Vector3(s*65,24,-6),CAST,4)
		part(Vector3(8,11,91),Vector3(s*69,41,-6),STEEL,3)
		part(Vector3(9,8,22),Vector3(s*69,49,15),SIGNAL,2)
	part(Vector3(109,18,95),Vector3(0,19,-5),WEB,4)
	part(Vector3(43,3,48),Vector3(0,11.5,100),WEB,2)
	skin.fit(parent,"DockTrim",key)
	skin = MachineSkin.new()
