extends RefCounted
## S and the service stand share one optional physical recovery beam.
## Reordering replaces no existing article and never teleports a carrier.
const NAME := "GrappleLane"
const CASE := Vector3(-.58,.058,-1.96)
const BEAM := Vector3(0,3.58,-3.12)
const TOP := .26
const EDGE := -2.46

static func pose(world: Node) -> Transform3D:
	var hall: Node3D = world.scrap_supply.industrial_delivery_hall
	return hall.global_transform * Transform3D(Basis(Vector3.UP,PI), ScrapSupply.INDUSTRIAL_PAD)

static func _solid(parent: Node3D,title: String,center: Vector3,size: Vector3,surface: StringName) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = title
	body.set_meta(&"no_fasteners",true)
	body.position = center
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	var mesh := BoxMesh.new()
	mesh.size = size
	var model := MeshInstance3D.new()
	model.material_override = FacilityPalette.get_surface(surface)
	model.mesh = mesh
	body.add_child(model)
	parent.add_child(body)
	return body

static func install(world: Node,at: Transform3D) -> bool:
	if world.has_node(NAME): return true
	var lane := Node3D.new()
	lane.name = NAME
	world.add_child(lane)
	lane.global_transform = at
	var beam := _solid(lane,"RecoveryBeam",BEAM,Vector3(2.82,.26,.30),&"slate")
	beam.set_meta(&"grapple_beam",true)
	_solid(lane,"Landing",Vector3(0,TOP*.5,EDGE-.93),Vector3(2.36,TOP,1.86),&"graphite")
	var paint := MachineSkin.new()
	for side: float in [-1.,1.]:
		var x := side*1.31
		_solid(lane,"West" if x<0 else "East",Vector3(x,1.725,BEAM.z),Vector3(.17,3.45,.26),&"slate")
		_solid(lane,"BaseL" if x<0 else "BaseR",Vector3(x,.021,BEAM.z),Vector3(.25,.042,.49),&"graphite")
		for z: float in [-.19,.19]:
			paint.tube(Vector3(x,.042,BEAM.z+z),Vector3(x,.059,BEAM.z+z),.022,&"machined",6)
		for y in 3:
			paint.block(Vector3(x,.7+.12*y,BEAM.z),Vector3(.172,.055,.262),&"yellow")
		paint.block(BEAM+Vector3(.355*side,0,0),Vector3(.198,.262,.302),&"yellow")
		paint.block(BEAM+Vector3(.355*side,0,0),Vector3(.081,.264,.304),&"service_green")
		paint.block(Vector3(side*.91,TOP+.001,EDGE-.91),Vector3(.048,.002,1.81),&"service_green")
		paint.block(Vector3(CASE.x+side*.165,.002,CASE.z),Vector3(.024,.003,.36),&"yellow")
	paint.block(Vector3(0,TOP,EDGE),Vector3(2.36,.005,.041),&"yellow")
	paint.block(Vector3(0,TOP+.001,EDGE-1.80),Vector3(1.84,.002,.04),&"service_green")
	paint.fit(lane,"Paint")
	var signboard := Label3D.new()
	signboard.text = "S   /   RECOVERY      ·      2 × 2.2 kN\nRetrieve SB-4   /   Hoist to green deck"
	signboard.font_size = 38
	signboard.pixel_size = .00245
	signboard.position = Vector3(0,.127,EDGE+.001)
	signboard.modulate = Color("FFEAA9")
	lane.add_child(signboard)
	world.robotics.set_meta(&"grapple_lane",true)
	return true

static func _clear(world: Node) -> bool:
	var check := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	check.shape = box
	check.collision_mask = DeliverySearch.MASK
	if world.has_node(NAME):
		box.size = Vector3(.30,.25,.38)
		check.transform = pose(world).translated_local(CASE+Vector3.UP*.08)
	else:
		box.size = Vector3(2.86,3.78,2.77)
		check.transform = pose(world).translated_local(Vector3(0,1.904,-2.97))
	return world.get_world_3d().direct_space_state.intersect_shape(check,1).is_empty()

static func _bin(source: ScrapSupply) -> InteractableObject:
	var world := source.get_parent()
	var at := pose(world)
	install(world,at)
	var entry: Dictionary = source.equipment_catalog.filter(func(row): return row.recipe=="equip_bin").front()
	var bin := source.create_article(entry,source.next_id,at.translated_local(CASE))
	world.fastening.sync_body_transform(bin)
	source.delivered.emit(bin)
	return bin

static func deliver(world: Node) -> bool:
	if not world.scrap_supply.fits_world_limit(1) or not _clear(world): return false
	_bin(world.scrap_supply)
	return true

static func plan(source: ScrapSupply) -> Array[Dictionary]:
	var stock := {}
	for row in source.oem_catalog + source.vehicle_catalog: stock[row.recipe] = row
	var kit := OemPlatform.preview(15)
	kit[1].entry = stock.oem_leg_lw2_left
	kit[3].entry = stock.oem_leg_lw2_right
	kit[2].entry = stock.oem_arm_ga1_left
	kit[4].entry = stock.oem_arm_ga1_right
	kit[5].entry = stock.battery_sprint
	return kit

static func order(source: ScrapSupply) -> Dictionary:
	if not source.fits_world_limit(9): return source.rejected("FACILITY ARTICLE LIMIT REACHED")
	if not _clear(source.get_parent()): return source.rejected("CLEAR THE GRAPPLE LANE AND SB-4 MARK")
	var bounds := AABB(Vector3(-.575,0,-.655),Vector3(1.15,2.1,1.31))
	var result := OemPlatform.assemble_plan(source,plan(source),bounds,[PI])
	if result.ok: result.parts.append(_bin(source))
	return result
