class_name OemPlatform
extends RefCounted
## The jig is a factory fixture, never a runtime controller or saved body.
## Preview, delivery and all ordinary manual components share the same recipes.
const Formed := preload("res://scripts/visual/formed.gd")
const RADIUS := .410
const THICKNESS := .024
const LEG_CIRCLE := .285

static func entries() -> Array[Dictionary]:
	var deck := VehicleCatalog.item("oem_deck","deck","RC-8 · Radial service deck",12.4,Vector3(.82,THICKNESS,.82))
	deck.interface = "Ø820 × 24 mm · Ø570 leg circle"
	deck.rating = "4 / 6 / 8 radial outriggers · passive"
	deck.center_of_mass = Vector3.UP * .012
	deck.description = "Ribbed alloy sandwich. Bolt feet beneath, sockets and optics on top. Arrow marks service front."
	return [deck]

static func build(body: VehicleModule, entry: Dictionary) -> void:
	# A central weld land and four contiguous curved leaves make up one
	# circular plate. Real flat stock can be welded to the central square.
	var inner := RADIUS/sqrt(2.0)
	body.collider(Vector3.UP*.012,Vector3(inner*2,THICKNESS,inner*2))
	body.get_child(-1).set_meta(&"oem_pad",true)
	for quadrant in 4:
		var profile := PackedVector3Array()
		for i in 25:
			var angle := TAU * (quadrant*.25 + (i-12)/96.0)
			var edge := Vector3(sin(angle),0,cos(angle))*RADIUS
			profile.append(edge)
			profile.append(edge+Vector3.UP*THICKNESS)
		var leaf := ConvexPolygonShape3D.new()
		leaf.points = profile
		body.add_shape(leaf,Vector3.ZERO,Basis.IDENTITY)
	if not MachineSkin.cached(body,"RC8",entry.recipe):
		var s := Formed.new()
		s.rod(Vector3.ZERO,Vector3.UP*.024,.410,&"service_green",.004,96)
		s.tube(Vector3.UP*.003,Vector3.UP*.021,.4105,&"slate",96,.405)
		s.tube(Vector3.UP*.009,Vector3.UP*.014,.411,&"yellow",96,.406)
		for y: float in [0,.024]:
			s.ring(Vector3.UP*y,Vector3.UP,.390,.0016,&"machined",96,6)
			s.ring(Vector3.UP*y,Vector3.UP,.366,.001,&"graphite",96,6)
		for i in 24:
			var basis := Basis(Vector3.UP,i*TAU/24)
			var pt := basis.z*.378
			s.rod(pt+Vector3.UP*.024,pt+Vector3.UP*.027,.009,&"graphite",.0006)
			s.rod(pt+Vector3.UP*.026,pt+Vector3.UP*.031,.006,&"stainless",.0005,6)
			s.rod(pt+Vector3.UP*.031,pt+Vector3.UP*.0314,.003,&"graphite",0,6)
			s.block(pt+Vector3.UP*.0244+basis.x*.022,Vector3(.002,.001,.017),&"ivory",basis)
			if i % 3 == 0:
				s.shell(basis.z*.402+Vector3.UP*.012,Vector3(.068,.032,.018),&"rubber",.006,.003,basis*Basis(Vector3.RIGHT,PI/2))
			var index := Basis(Vector3.UP,(i+.5)*TAU/24)
			s.block(index.z*.285,Vector3(.003,.0005,.04),&"yellow",index)
		# Removable service hatch and lifting recesses behind the sockets.
		s.shell(Vector3(0,.024,.262),Vector3(.24,.113,.005),&"ivory",.012,.001,Basis(Vector3.RIGHT,PI/2))
		for side: float in [-1,1]:
			for z: float in [.222,.302]:
				s.rod(Vector3(side*.105,.026,z),Vector3(side*.105,.03,z),.005,&"machined",.0004,6)
			var basis := Basis(Vector3.UP,side*.78)
			s.shell(basis.z*.326+Vector3.UP*.024,Vector3(.108,.042,.005),&"slate",.011,.001,basis*Basis(Vector3.RIGHT,PI/2))
			s.shell(basis.z*.326+Vector3.UP*.026,Vector3(.083,.026,.003),&"graphite",.010,.0008,basis*Basis(Vector3.RIGHT,PI/2))
		s.fit(body,"RC8",entry.recipe)
	var label := body.mark("RC / 08    •    12.4 kg\n↑  DATUM  01",Vector3(0,.027,.262),.00063)
	label.modulate = Color("223539")

## Base and mount offsets are the real local mating surfaces. A bolt origin
## is specified in the attached article's own frame, above a free corner.
static func preview(config: int) -> Array[Dictionary]:
	var recipes := {}
	for entry: Dictionary in ScrapCatalog.entries()+VehicleCatalog.entries()+OemCatalog.entries():
		recipes[entry.recipe] = entry
	var plan: Array[Dictionary] = []
	if config in [10,11,12,13,15]:
		return _walker(config,recipes)
	if config == 2:
		var hip := Vector3.UP * 1.506003
		plan.append({"entry":recipes.oem_frame_3,"pose":Transform3D(Basis.IDENTITY,hip)})
		for side: float in [-1,1]:
			var id := "oem_leg_3_left" if side < 0 else "oem_leg_3_right"
			plan.append({"entry":recipes[id],"pose":Transform3D(Basis(Vector3.RIGHT,PI),hip+Vector3.RIGHT*side*.180),
				"bolt":Vector3(side*.0858,.030,.0858)})
	elif config in [1,14]:
		# A single 750 × 430 mm plate with exposed corners for the wheel fasteners.
		var deck_y := VehicleReference.DECK_Y
		plan.append({"entry":recipes.flat_plate_750mm,"pose":Transform3D(Basis.IDENTITY,Vector3.UP*deck_y)})
		for x: float in [-.245,.245]:
			for z: float in [-.19,.19]:
				var id := "veh_wheel_1_left" if signf(x)==signf(z) else "veh_wheel_1_right"
				plan.append({"entry":recipes[id],"pose":Transform3D(Basis.IDENTITY,Vector3(x,VehicleReference.AXLE_Y,z)),
					"bolt":Vector3(-.096,.182,-signf(z)*.045),"reverse":true})
		var top := VehicleReference.MODULE_Y
		plan.append({"entry":recipes.veh_battery_1,"pose":Transform3D(Basis.IDENTITY,Vector3(-.226 if config == 14 else -.22,top,0)),
			"bolt":Vector3(-.129,.019,0)})
		plan.append({"entry":recipes.veh_cluster,"pose":Transform3D(Basis.IDENTITY,Vector3(.21,top,0)),
			"bolt":Vector3(.108,.019,0)})
		if config == 14:
			plan.append({"entry":recipes.oem_arm_2_right,"pose":Transform3D(Basis(Vector3.UP,PI),Vector3(0,top-.008,-.125)),
				"bolt":Vector3(.0624,.026,-.0624)})
			plan.append({"entry":recipes.oem_stalk,"pose":Transform3D(Basis.IDENTITY,Vector3(0,top-.008,.134)),
				"bolt":Vector3(.044,.022,-.044)})
			return plan
		plan.append({"entry":recipes.oem_stalk,"pose":Transform3D(Basis.IDENTITY,Vector3(0,top-.008,-.144)),
			"bolt":Vector3(.044,.022,-.044)})
		plan.append({"entry":recipes.oem_stub,"pose":Transform3D(Basis(Vector3.UP,PI),Vector3(0,top-.008,.144)),
			"bolt":Vector3(.044,.022,-.044)})
	elif config == 0:
		plan.append({"entry":recipes.flat_plate_750mm,"pose":Transform3D(Basis.IDENTITY,Vector3.UP*.009)})
		for side: int in [-1,0,1]:
			var id := "oem_arm_2_left" if side < 0 else "oem_arm_2_right"
			var yaw := PI if side==0 else side*PI*.5
			plan.append({"entry":recipes[id],"pose":Transform3D(Basis(Vector3.UP,yaw),Vector3(side*.290,.018,-.130)),
				"bolt":Vector3(.0624,.026,-.0624)})
		plan.append({"entry":recipes.veh_battery_1,"pose":Transform3D(Basis.IDENTITY,Vector3(-.212,.026,.081)),
			"bolt":Vector3(-.129,.019,0)})
		plan.append({"entry":recipes.veh_cluster,"pose":Transform3D(Basis.IDENTITY,Vector3(.227,.026,.081)),
			"bolt":Vector3(.108,.019,0)})
		# Match numbered optics to the arm order. The two 120 mm bases fit
		# in the 130 mm gaps between the 160 mm shoulder flanges.
		for side: int in [-1,0,1]:
			var origin := Vector3(.145*side,.018,-.130 if side else .065)
			plan.append({"entry":recipes.oem_stalk,"pose":Transform3D(Basis(Vector3.UP,-side*PI*.5),origin),
				"bolt":Vector3(.044,.022,.044),"view":side+2})
	elif config in [4,6,8]:
		var hub := Vector3.UP*.320
		plan.append({"entry":recipes.oem_deck,"pose":Transform3D(Basis.IDENTITY,hub)})
		for i in config:
			var radial := Basis(Vector3.UP, TAU*(i+.5)/config)
			var face := Transform3D(radial*Basis(Vector3.BACK,PI),hub+radial.z*LEG_CIRCLE)
			plan.append({"entry":recipes.oem_leg_radial,"pose":face,"bolt":Vector3(.039,.022,.039)})
		for row in [["oem_socket_bp_1","veh_battery_1",-.172,.171,.144],["oem_socket_vc","veh_cluster",.193,.151,.129]]:
			var face := Transform3D(Basis.IDENTITY,hub+Vector3(row[2],THICKNESS,0))
			plan.append({"entry":recipes[row[0]],"pose":face,"bolt":Vector3(-row[3] if row[2]<0 else row[3],.026,row[4])})
			plan.append({"entry":recipes[row[1]],"pose":face.translated_local(Vector3.UP*.024),"socket":plan.size()-1})
		plan.append({"entry":recipes.oem_stalk,"pose":Transform3D(Basis.IDENTITY,hub+Vector3(0,THICKNESS,-.262)),
			"bolt":Vector3(.044,.022,-.044)})
	return plan

## Drill patterns only. Every kit is made of ordinary stock, with the same
## mounting faces, real fasteners and battery limits as a hand-built machine.
static func _walker(config: int, recipes: Dictionary) -> Array[Dictionary]:
	var heavy := config == 11
	var scrap := config in [12,13]
	var hip := Vector3.UP * (.320 if config == 13 else (1.506003 if heavy else .979235))
	var frame := "oem_frame_3" if heavy else "oem_frame_2"
	var plan: Array[Dictionary] = []
	if scrap:
		plan.append({"entry":recipes.flat_plate_500mm if config == 13 else recipes.flat_plate_750mm,
			"pose":Transform3D(Basis.IDENTITY,hip+Vector3.UP*.009)})
	else:
		plan.append({"entry":recipes[frame],"pose":Transform3D(Basis.IDENTITY,hip)})
	for side: float in [-1,1]:
		if config == 13:
			var lateral := Basis(Vector3.UP,side*PI*.5)*Basis(Vector3.BACK,PI)
			for z: float in [-.15,.15]:
				plan.append({"entry":recipes.oem_leg_radial,"pose":Transform3D(lateral,hip+Vector3(.183*side,0,z)),
					"bolt":Vector3(.039,.022,.039)})
			continue
		var suffix := "left" if side < 0 else "right"
		var leg := "oem_leg_3_" if heavy else "oem_leg_2_"
		var mount := Vector3(.246*side,0,.035) if scrap else Vector3(.115*side,0,.025)
		if heavy: mount = Vector3(.180*side,0,.170)
		plan.append({"entry":recipes[leg+suffix],"pose":Transform3D(Basis(Vector3.RIGHT,PI),hip+mount),
			"bolt":Vector3(side*.0858,.030,.0858) if heavy else Vector3(side*.0624,.026,.0624)})
		if config in [10,15]:
			var shoulder := Basis(Vector3.UP*side,Vector3.RIGHT*side,Vector3.FORWARD)
			plan.append({"entry":recipes["oem_arm_2_"+suffix],"pose":Transform3D(shoulder,hip+Vector3(.25*side,.4712,0)),
				"bolt":Vector3(.0624,.026,-.0624)})
	var top := .018 if scrap else (.86 if heavy else .620)
	var battery := Vector3(0,.473,.248) if heavy else Vector3(0,.341,.178)
	var pack_pose := Transform3D(Basis(Vector3.RIGHT,PI*.5),hip+battery)
	if scrap: pack_pose = Transform3D(Basis.IDENTITY,hip+Vector3(-.095,.026,0))
	if config == 13:
		plan.append({"entry":recipes.veh_battery_1,"pose":Transform3D(Basis.IDENTITY,hip+Vector3(-.127,.026,0)),
			"bolt":Vector3(.129,.019,0)})
	else:
		plan.append({"entry":recipes.veh_battery_3 if heavy else recipes.veh_battery_2,"pose":pack_pose,
			"bolt":Vector3(.2295 if heavy else .17875,.019,0)})
	var x := .155 if config == 13 else (.238 if scrap else 0.0)
	plan.append({"entry":recipes.veh_cluster,"pose":Transform3D(Basis.IDENTITY,hip+Vector3(x,top+.008,.085 if config == 15 else .055)),
		"bolt":Vector3(-.108 if config == 13 else .108,.019,0)})
	if config == 15:
		plan.append({"entry":recipes.oem_head_1,"pose":Transform3D(Basis.IDENTITY,hip+Vector3(0,top,-.135)),
			"bolt":Vector3(.061,.022,.061)})
		return plan
	plan.append({"entry":recipes.oem_stub if config == 10 else recipes.oem_stalk,
		"pose":Transform3D(Basis.IDENTITY,hip+Vector3(x,top,-.127)),
		"bolt":Vector3(.044,.022,.044)})
	return plan

static func assemble(supply: ScrapSupply, config: int) -> Dictionary:
	var plan := preview(config)
	var footprint := Vector3(1.41,.82,1.38)
	if config == 0: footprint = Vector3(2.36,.50,1.30)
	if config == 1: footprint = Vector3(.81,.88,.90)
	if config == 2: footprint = Vector3(1,2.44,1.30)
	if config in [10,15]: footprint = Vector3(1.15,2.10,1.31)
	if config == 11: footprint = Vector3(1,2.86,1.34)
	if config == 12: footprint = Vector3(.9,1.47,.95)
	if config == 13: footprint = Vector3(1.30,.79,.64)
	if config == 14: footprint = Vector3(.9,.90,1.38)
	var corner := Vector3(-footprint.x/2,0,-footprint.z/2)
	if config in [0,14]: corner.z = -.912
	if config in [10,15]: corner.z = -.75 # Forward grips extend beyond the torso.
	return assemble_plan(supply,plan,AABB(corner,footprint))

## Stock extensions reserve the complete footprint before dispensing.
static func assemble_plan(supply: ScrapSupply, plan: Array[Dictionary], bounds: AABB, headings := [0.0], search: DeliverySearch = null) -> Dictionary:
	if supply.busy(): return supply.rejected("REQUEST ALREADY PROCESSING")
	if plan.is_empty(): return supply.rejected("UNKNOWN OEM KIT")
	if not supply.fits_world_limit(plan.size()): return supply.rejected("FACILITY ARTICLE LIMIT REACHED")
	if search==null: search = supply.search(true)
	if search == null or search.congested: return supply.rejected("DELIVERY AREA UNAVAILABLE")
	var site := search.find_site(bounds,.009,headings)
	if site.is_empty(): return supply.rejected("CLEAR THE HALL DELIVERY PAD")
	var world := supply.get_parent()
	var system: FasteningSystem = world.fastening
	var parts: Array[InteractableObject] = []
	var installed: Array[InstalledFastener] = []
	var first_serial := supply.next_id
	var issue := ""
	supply.reference_building = true
	for row in plan:
		var part := supply.create_article(row.entry,supply.next_id,site.pose*row.pose)
		part.lock_rotation = false
		system.sync_body_transform(part)
		parts.append(part)
		if row.has("bolt"):
			var from := part.to_global(row.bolt)
			var normal: Vector3 = part.global_basis * row.get("drill",Vector3.UP if row.get("reverse",false) else Vector3.DOWN)
			var pair := system.probe(from,normal,.1)
			issue = pair.issue
			if issue.is_empty() and (pair.a != part or pair.b != parts[row.get("backing",0)]):
				issue = "OBSTRUCTED FIXTURE"
			if issue.is_empty():
				var round := system.create_round(FasteningTool.GRADES[1])
				issue = system.install(round,from,normal,.1)
				if issue.is_empty():
					installed.append(round)
		elif row.has("store"):
			var store := PhysicalContainer.contents_of(parts[row.store])
			issue = store.insert(part) if store else "NO STORE"
		elif row.has("socket"):
			issue = world.robotics.insert(parts[row.socket],part)
		if issue.is_empty() and row.has("view"):
			world.robotics.assign(part,"Arm %d" % row.view,row.view,row.view==2)
		if not issue.is_empty():
			issue = "%s · %s" % [row.entry.title,issue]
			break
	supply.reference_building = false
	if not issue.is_empty():
		for bolt in installed:
			system.remove(bolt)
		for part in parts:
			part.queue_free()
		system.reconcile()
		supply.next_id = first_serial
		return supply.rejected(issue)
	supply.set_meta(&"last_dispense_frame",Engine.get_physics_frames())
	for part in parts:
		supply.delivered.emit(part)
	return {"ok":true,"error":"","parts":parts,"bolts":installed}

## Sizing study for optional LR-1 pad cartridges. Samples real parked contact,
## without applying a force, allocating power or claiming climbing capability.
static func pad_study(machine: Dictionary) -> Dictionary:
	const PAD_W := 12.0
	const RESERVE := 1.4
	var chassis := machine.root as RigidBody3D
	var active := 0
	if chassis and machine.oem_powered:
		var spare: float = machine.available_w - MachinePower.STANDBY_W - machine.oem_w
		for leg: VehicleModule in machine.roles.get(&"leg",[]):
			if spare < PAD_W: break
			if leg.stage != 1 or not leg.functional() or not is_zero_approx(leg.oem_pose): continue
			# Inspect actual sole contacts. A ray from the nominal frame can
			# miss under compression or count a hovering, unloaded pad.
			var rig: Dictionary = leg.get_meta(&"oem_rig")
			var foot: RigidBody3D = rig.joints.back()
			var datum: Marker3D = rig.datum
			var state := PhysicsServer3D.body_get_direct_state(foot.get_rid())
			if not state: continue
			for i in state.get_contact_count():
				var other := state.get_contact_collider_object(i)
				if not other is StaticBody3D or other in machine.members: continue
				if -datum.global_basis.y.dot(state.get_contact_local_normal(i)) < .985: continue
				var at := datum.to_local(state.get_contact_local_position(i))
				if absf(at.x) > .033 or absf(at.z) > .033 or absf(at.y) > .012: continue
				active += 1
				spare -= PAD_W
				break
	var capacity := OemLimbs.ADHESION_N * active
	var weight := float(machine.mass_kg) * 9.81 if chassis else INF
	return {"pads":active,"watts":PAD_W*active,"capacity_n":capacity,"weight_n":weight,
		"adequate":active >= 3 and capacity >= RESERVE*weight}
