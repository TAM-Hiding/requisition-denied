extends RefCounted
## Hall R. Four ordinary plates, a longitudinal spine and MW-II wheel
## modules. The free skid and loose plate share no joint with the rig.
const LANE := Vector3(0,0,6.95)
const PICKUP := Transform3D(Basis(Vector3.UP,PI*.5),Vector3.FORWARD*3.34)
const BOUNDS := AABB(Vector3(-.66,0,-4.16),Vector3(1.32,1.3,5.24))
const BERTH := Vector3(3.71,0,-3.60)

static func _column(source: ScrapSupply) -> VehicleModule:
	# Identify an eight-wheel carrier by its present physical assembly.
	# Camera assignments, names and serial ordering may change on a rebuild.
	var world := source.get_parent()
	for part: VehicleModule in source.get_tree().get_nodes_in_group(&"vehicle_modules"):
		if part.module_kind!=&"cluster" or not world.is_ancestor_of(part) or not part.fastened or part.is_queued_for_deletion(): continue
		var machine: Dictionary = world.machines.assembly(part)
		if machine.wheels.size()>=8 and machine.roles.has(&"fork"): return part
	return null

static func _floor(source: ScrapSupply) -> Transform3D:
	var floor_pose := source.industrial_delivery_hall.global_transform.translated_local(LANE)
	floor_pose.basis *= Basis(Vector3.UP,PI*.5)
	return floor_pose.translated_local(-BOUNDS.get_center().slide(Vector3.UP))

static func restore(source: ScrapSupply) -> void:
	if not is_instance_valid(source.industrial_delivery_hall): return
	var column := _column(source)
	if column and not column.has_node("R_Marks"): _mark(column,_floor(source))

static func _refill(source: ScrapSupply,stock: Dictionary) -> Dictionary:
	var at := _floor(source)*PICKUP
	var search := DeliverySearch.new(source.get_world_3d(),at,Vector2(1.551,1.041))
	var bounds := AABB(Vector3(-.77,0,-.515),Vector3(1.54,.30,1.03))
	var result := OemPlatform.assemble_plan(source,DeliverySkid.plan(stock.flat_plate_280mm,1),bounds,[0.],search)
	if result.error=="CLEAR THE HALL DELIVERY PAD": result.error = "CLEAR THE R PALLET START MARK"
	return result

static func order(source: ScrapSupply, walker := false) -> Dictionary:
	if not is_instance_valid(source.industrial_delivery_hall): return source.rejected("HALL UNAVAILABLE")
	var lane := source.industrial_delivery_hall.global_transform.translated_local(LANE)
	var search := DeliverySearch.new(source.get_world_3d(),lane,Vector2(9.60,1.40) if walker else Vector2(5.251,1.331))
	var stock := {}
	for row in source.catalog + source.vehicle_catalog + source.oem_catalog + source.equipment_catalog:
		stock[row.recipe] = row
	if walker: return _walker(source,stock,search)
	if _column(source): return _refill(source,stock)
	var plan: Array[Dictionary] = []
	plan.append({"entry":stock.flat_bar_1250mm,"pose":Transform3D(Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP),Vector3.UP*.509)})
	for z: float in [-.645,-.215,.215,.645]:
		plan.append({"entry":stock.flat_plate_750mm if z<-.5 else stock.flat_plate_280mm if z>.5 else stock.flat_plate_500mm,"pose":Transform3D(Basis.IDENTITY,Vector3(0,.527,z)),
			"bolt":Vector3(0,.014,-.09*signf(z))})
	# A four-wheel front axle spreads the overturning load across four
	# real suspension patches. Each crossmember is bolted into a deck.
	for z: float in [-.817,.807]:
		plan.append({"entry":stock.flat_bar_1250mm,"pose":Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0,.509,z)),
			"bolt":Vector3(.04,0,-.017),"drill":Vector3.BACK,"backing":1 if z<0 else 4})
		var beam := plan.size()-1
		for x: float in ([-.48,-.16,.16,.48] if z<0 else [-.38,.38]):
			var id := "veh_wheel_2_left" if signf(x)==signf(z) else "veh_wheel_2_right"
			plan.append({"entry":stock[id],"pose":Transform3D(Basis.IDENTITY,Vector3(x,.23,z)),
				"bolt":Vector3(signf(x)*.125,.238,0),"reverse":true,"backing":beam})
	plan.append({"entry":stock.veh_battery_3,"pose":Transform3D(Basis.IDENTITY,Vector3(0,.544,.645)),
		"bolt":Vector3(.075,.019,.195),"backing":4})
	plan.append({"entry":stock.veh_cluster,"pose":Transform3D(Basis.IDENTITY,Vector3(0,.544,.215)),
		"bolt":Vector3(.108,.019,0),"backing":3})
	plan.append({"entry":stock.oem_stalk,"pose":Transform3D(Basis.IDENTITY,Vector3(0,.536,-.335)),
		"bolt":Vector3(.044,.022,-.044),"backing":2})
	for side: int in [-1,1]:
		plan.append({"entry":stock.oem_fork_left if side<0 else stock.oem_fork_right,
			"pose":Transform3D(Basis.IDENTITY,Vector3(.318*side,.536,-.730)),
			"bolt":Vector3(-.0858*side,.03,.0858),"backing":1})
	for x: float in [-.304,.304]:
		plan.append({"entry":stock.flat_bar_320mm,"pose":Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(x,.509,-.338)),
			"bolt":Vector3(-signf(x)*.125,0,-.017),"drill":Vector3.BACK,"backing":2})
		var recipe := "veh_wheel_2_left" if x<0 else "veh_wheel_2_right"
		plan.append({"entry":stock[recipe],"pose":Transform3D(Basis.IDENTITY,Vector3(x,.230,-.338)),
			"bolt":Vector3(signf(x)*.125,.238,0),"reverse":true,"backing":plan.size()-1})
	plan.append({"entry":stock.equip_bin,"pose":Transform3D(Basis.IDENTITY,Vector3(-.218,.586,.215)),
		"bolt":Vector3(.075,.063,.093),"backing":3})
	for row in DeliverySkid.plan(stock.flat_plate_280mm,1):
		row.pose = PICKUP*row.pose
		plan.append(row)
	var result := OemPlatform.assemble_plan(source,plan,BOUNDS,[PI*.5],search)
	if result.ok: _mark(result.parts[14],_floor(source))
	return result

# Floor paint is fixed to the site. It carries no collision or control state.
static func _mark(column: VehicleModule,floor_pose: Transform3D) -> void:
	var marks := Node3D.new()
	marks.name = "R_Marks"
	column.add_child(marks)
	marks.top_level = true
	marks.global_transform = floor_pose.translated_local(Vector3.UP*.0014)
	var paint := MachineSkin.new()
	for sign_z: float in [-1,1]:
		paint.block(BERTH+Vector3(0,0,sign_z*.624),Vector3(2.,.001,.043),&"yellow")
		for sign_x: float in [-1,1]:
			paint.block(BERTH+Vector3(sign_x*.978,0,sign_z*.467),Vector3(.044,.001,.315),&"yellow")
			paint.block(BERTH+Vector3(sign_x*.89,0,sign_z*.461),Vector3(.021,.001,.24),&"ivory")
	for side: float in [-1.,1.]:
		paint.block(Vector3(side*.782,0,-1.55),Vector3(.304,.001,.045),&"yellow")
		for i in 7:
			paint.block(Vector3(side*.644,0,-.25-i*.329),Vector3(.014,.001,.205),&"ivory")
	for i in 6:
		var arc := Basis(Vector3.UP,-PI*.5*(i+.5)/6.)
		paint.block(Vector3(1.98,0,-1.56)-arc.x*2.04,Vector3(.018,.001,.34),&"yellow",arc)
	for x: float in [-.56,.56]:
		for z: float in [-.817,.817]:
			paint.block(PICKUP.origin+Vector3(x,0,z),Vector3(.171,.001,.017),&"ivory")
	paint.fit(marks,"Lane","fl3_lane")
	for row in [["R   /   LOWER HERE",BERTH+Vector3(0,0,-.813),PI/2],["STOP   /   LIFT",Vector3(-1.04,0,-1.55),0.]]:
		var signboard := preload("res://scripts/scrap/fork_berth.gd").new() if row[2]!=0 else Label3D.new()
		if row[2]!=0: signboard.name = "Berth"
		signboard.text = row[0]
		signboard.pixel_size = .0022
		signboard.font_size = 40
		signboard.modulate = Color("FFDB71")
		signboard.transform = Transform3D(Basis(Vector3.UP,row[2])*Basis(Vector3.RIGHT,-PI*.5),row[1])
		marks.add_child(signboard)

# An elevated transfer deck on four reinforced feet for high-bay work.
# The front and rear legs carry independent bogie loads through the plates.
static func _walker(source: ScrapSupply,stock: Dictionary,search: DeliverySearch) -> Dictionary:
	var hip := .979235
	var plan: Array[Dictionary] = []
	plan.append({"entry":stock.flat_bar_1250mm,"pose":Transform3D(Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP),Vector3.UP*(hip-.009))})
	for z: float in [-.43,0.,.43]:
		plan.append({"entry":stock.flat_plate_500mm,"pose":Transform3D(Basis.IDENTITY,Vector3(0,hip+.009,z)),
			"bolt":Vector3(0,.014,-.09*signf(z))})
	for side: int in [-1,1]:
		for z: float in [-.454,.454]:
			var leg := "oem_leg_lw3_left" if side<0 else "oem_leg_lw3_right"
			plan.append({"entry":stock[leg],"pose":Transform3D(Basis(Vector3.RIGHT,PI),Vector3(side*.162,hip,z)),
				"bolt":Vector3(side*.0624,.026,.0624),"backing":1 if z<0 else 3})
	plan.append({"entry":stock.veh_battery_3,"pose":Transform3D(Basis.IDENTITY,Vector3(0,hip+.026,.43)),
		"bolt":Vector3(.2295,.019,0),"backing":3})
	plan.append({"entry":stock.veh_cluster,"pose":Transform3D(Basis.IDENTITY,Vector3(0,hip+.026,.078)),
		"bolt":Vector3(.108,.019,0),"backing":2})
	plan.append({"entry":stock.oem_stalk,"pose":Transform3D(Basis.IDENTITY,Vector3(0,hip+.018,-.144)),
		"bolt":Vector3(.044,.022,-.044),"backing":2})
	for side: int in [-1,1]:
		plan.append({"entry":stock.oem_fork_left if side<0 else stock.oem_fork_right,
			"pose":Transform3D(Basis.IDENTITY,Vector3(.18*side,hip+.018,-.522)),
			"bolt":Vector3(-side*.0858,.03,.0858),"backing":1})
	return OemPlatform.assemble_plan(source,plan,AABB(Vector3(-.65,0,-2.12),Vector3(1.3,2.,3.01)),[PI*.5],search)
