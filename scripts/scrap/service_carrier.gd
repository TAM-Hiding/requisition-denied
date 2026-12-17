extends RefCounted
## Hall M is only a delivery plan. The loose gun balances on an upright
## stock block beside the rail. Nothing is moved after the order arrives.
const SPINE := Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP)
const PLATE := Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT)
const MARKS := [Vector3(.285,.009,0),Vector3(.135,.009,.125),Vector3(.03,.009,-.125)]

func order(source: ScrapSupply) -> Dictionary:
	var plan := OemPlatform.preview(14)
	var stock := {}
	for row in source.catalog + source.equipment_catalog:
		stock[row.recipe] = row
	# Leave room for the rotated shoulder flange and the aft stalk.
	plan[5].pose.origin = Vector3(-.228,VehicleReference.MODULE_Y,.040)
	plan[6].pose.origin = Vector3(.237,VehicleReference.MODULE_Y,.040)
	plan[7].pose.basis = Basis(Vector3.UP,deg_to_rad(158.))
	plan[7].pose.origin.z = -.110
	var y := VehicleReference.DECK_Y
	var spine := plan.size()
	plan.append({"entry":stock.flat_bar_1250mm,
		"pose":Transform3D(SPINE,Vector3(.048,y-.018,-.11)),
		"bolt":Vector3(-.05,0,-.017),"drill":Vector3.BACK})
	var rail := plan.size()
	plan.append({"entry":stock.equip_rail,"pose":Transform3D(Basis.IDENTITY,Vector3(.060,y,-.605)),
		"bolt":Vector3(.005,.018,.190),"backing":spine})
	plan.append({"entry":stock.equip_dock,"pose":Transform3D(Basis.IDENTITY,Vector3(.209,y+.019,-.500)),
		"bolt":Vector3(-.074,.020,.137),"backing":rail})
	plan.append({"entry":stock.equip_rack,"pose":Transform3D(Basis.IDENTITY,Vector3(-.068,y+.034,-.615)),
		"bolt":Vector3(.065,.034,.028),"backing":rail})
	plan.append({"entry":stock.equip_tool,
		"pose":Transform3D(Basis(Vector3.UP,.35),Vector3(-.255,.331,-.90))})
	_target(plan,stock,0,-1.78)
	plan.append({"entry":stock.flat_plate_750mm,"pose":Transform3D(Basis.IDENTITY,Vector3(0,y,.430)),
		"bolt":Vector3(.048,.018,0),"backing":spine})
	_target(plan,stock,-.468,-2.65)
	_target(plan,stock,.468,-3.22)
	plan.append({"entry":stock.solid_block_220mm,
		"pose":Transform3D(PLATE,Vector3(-.255,.110,-.90))})
	var order := OemPlatform.assemble_plan(source,plan,AABB(Vector3(-.69,0,-3.38),Vector3(1.38,1.10,4.08)),[PI/2,-PI/2])
	if order.ok:
		mark_plate(order.parts[14],0)
		mark_plate(order.parts[19],2)
		mark_plate(order.parts[23],1)
	return order

func _target(plan: Array,stock: Dictionary,x: float,z: float) -> void:
	# Separate bolted feet keep both sheets upright even after removal.
	var front := plan.size()
	for side: float in [1.,-1.]:
		plan.append({"entry":stock.flat_plate_750mm,"pose":Transform3D(PLATE,Vector3(x,.375,z+.009*side))})
	for side: float in [1.,-1.]:
		plan.append({"entry":stock.solid_block_220mm,
			"pose":Transform3D(Basis.IDENTITY,Vector3(x,.0425,z+.083*side)),
			"bolt":Vector3(.038,0,.071*side),"drill":Vector3.FORWARD*side,
			"backing":front if side>0 else front+1})

## Paint only. There is no extra collider, aim target or attachment point.
static func mark_plate(plate: InteractableObject,index: int) -> void:
	if plate.has_node("ServiceMarks"): return
	plate.set_meta(&"service_mark",index)
	var key := "service_mark_%d" % index
	if MachineSkin.cached(plate,"ServiceMarks",key): return
	var paint := MachineSkin.new()
	var mark: Vector3 = MARKS[index]
	paint.tube(mark,mark+Vector3.UP*.0003,.054,&"graphite",40)
	paint.tube(mark,mark+Vector3.UP*.0005,.048,&"yellow",40,.040)
	paint.tube(mark,mark+Vector3.UP*.0005,.007,&"ivory",16)
	paint.fit(plate,"ServiceMarks",key)
