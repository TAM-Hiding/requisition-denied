extends RefCounted
## N is a bill of materials, using the same RF-II lands as the service biped.
## There is no update loop or completion state. The loose stock may fall.
const PANEL := 13
const BRACKET := 16
const GUN := 17
const STANDOFF := 1.60
const PLATE := Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT)

static func layout(source: ScrapSupply) -> Array[Dictionary]:
	var stock := {}
	for row in source.catalog + source.equipment_catalog + source.oem_catalog:
		stock[row.recipe] = row
	var plan := OemPlatform.preview(15)
	for i in [1,3]:
		var suffix := "left" if i==1 else "right"
		plan[i].entry = stock["oem_leg_lw2_"+suffix]
		plan[i+1].entry = stock["oem_arm_wayfarer_"+suffix]
	var hip: Vector3 = plan[0].pose.origin
	for side: float in [-1.,1.]:
		var base := Basis(Vector3.BACK*side,Vector3.RIGHT*side,Vector3.UP)
		plan.append({"entry":stock.equip_dock if side<0 else stock.equip_rack,
			"pose":Transform3D(base,hip+Vector3(side*(.260 if side<0 else .275),.149,.108)),
			"bolt":Vector3(-.056*side,.019 if side<0 else .035,.05)})
	# Staggered splice on the back of a two-sheet panel. Two heavy feet
	# bolt through the lower sheet. Both wings rest on the concrete.
	var z := -STANDOFF
	plan.append({"entry":stock.flat_plate_750mm,"pose":Transform3D(PLATE,Vector3(0,.375,z-.009))})
	for side: float in [-1.,1.]:
		plan.append({"entry":stock.solid_block_220mm,
			"pose":Transform3D(Basis.IDENTITY,Vector3(.083*side,.0425,z+(.065 if side>0 else -.083))),
			"bolt":Vector3(0,.01,.071*side),"drill":Vector3.FORWARD*side,"backing":10})
	plan.append({"entry":stock.flat_plate_750mm,"pose":Transform3D(PLATE,Vector3(0,1.070,z-.027)),
		"bolt":Vector3(-.356,-.019,.125),"reverse":true,"backing":10})
	# Ledge and tool rest. The dry angle begins beyond the fastener gap.
	z -= .018
	plan.append({"entry":stock.solid_block_220mm,"pose":Transform3D(Basis.IDENTITY,Vector3(0,1.2575,z+.065)),
		"bolt":Vector3(.066,0,.071),"drill":Vector3.FORWARD,"backing":PANEL})
	plan.append({"entry":stock.solid_block_220mm,"pose":Transform3D(Basis.IDENTITY,Vector3(.24,1.2575,z+.065)),
		"bolt":Vector3(-.064,.022,.071),"drill":Vector3.FORWARD,"backing":PANEL})
	plan.append({"entry":stock.angle_iron_320mm,"pose":Transform3D(Basis.IDENTITY,Vector3(0,1.366,z+.100))})
	plan.append({"entry":stock.equip_tool,"pose":Transform3D(Basis.IDENTITY,Vector3(.315,1.411,z+.095))})
	return plan

static func bounds() -> AABB:
	return AABB(Vector3(-.68,0,-STANDOFF-.218),Vector3(1.36,2.1,.828+STANDOFF))

static func sprint_layout(source: ScrapSupply) -> Array[Dictionary]:
	var plan := layout(source)
	plan.resize(8)
	var stock := {}
	for article in source.oem_catalog + source.vehicle_catalog:
		stock[article.recipe] = article
	plan[1].entry = stock.oem_leg_lw2h_left
	plan[3].entry = stock.oem_leg_lw2h_right
	plan[5].entry = stock.battery_sprint
	return plan

static func sprint_order(source: ScrapSupply) -> Dictionary:
	var bounds_box := AABB(Vector3(-.575,0,-.75),Vector3(1.15,2.1,1.31))
	return OemPlatform.assemble_plan(source,sprint_layout(source),bounds_box,[PI])

func order(source: ScrapSupply) -> Dictionary:
	var result := OemPlatform.assemble_plan(source,layout(source),bounds(),[PI/2,-PI/2])
	if result.ok:
		mark(result.parts[PANEL],0)
		mark(result.parts[BRACKET],1)
	return result

static func mark(item: InteractableObject,index: int) -> void:
	if item.has_node("BayMarks"): return
	item.set_meta(&"bay_mark",index)
	if index==0:
		var sign_box := Label3D.new()
		sign_box.text = "N   /   FIT ANGLE\nGrip green · bolt dot\nReset · clear pad + reorder N"
		sign_box.font_size = 34
		sign_box.pixel_size = .00078
		sign_box.outline_size = 3
		sign_box.double_sided = false
		sign_box.modulate = Color("FFEAA9")
		sign_box.transform = Transform3D(PLATE.inverse(),Vector3(.067,.0098,0))
		item.add_child(sign_box)
	var key := "bay_marks_%d" % index
	if MachineSkin.cached(item,"BayMarks",key): return
	var s := MachineSkin.new()
	if index==0:
		for side: float in [-1.,1.]:
			s.block(Vector3(.296,.0092,side*.167),Vector3(.13,.0004,.006),&"yellow")
		s.block(Vector3(.367,.0092,0),Vector3(.006,.0004,.336),&"yellow")
	else:
		for x: float in [-.104,.104]:
			s.block(Vector3(x,.012,-.04775),Vector3(.058,.068,.0005),&"service_green")
		var point := Vector3(0,.012,-.048)
		s.tube(point,point+Vector3.BACK*.0005,.026,&"yellow",24,.020)
		s.tube(point,point+Vector3.BACK*.0005,.005,&"ivory",16)
	s.fit(item,"BayMarks",key)
