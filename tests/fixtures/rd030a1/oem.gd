extends "res://tests/fixtures/rd029/seam.gd"
## Isolate each physical contact above the Hall. Inspect both material owners,
## not just whether the view ray found something near the requested edge.
var recipes := {}
var tilt := Basis(Vector3.UP,.31)*Basis(Vector3.RIGHT,-.23)

func spawn(id: String,offset := Vector3.ZERO,rotation := Basis.IDENTITY) -> InteractableObject:
	var supply: ScrapSupply = world.scrap_supply
	var body := supply.create_article(recipes[id],supply.next_id,Transform3D(tilt*rotation,center+tilt*offset))
	body.freeze = true
	world.fastening.sync_body_transform(body)
	return body

func expect(edge: InteractableObject, support: InteractableObject, point: Vector3, view: Vector3, axis: Vector3, message: String) -> void:
	var aim := center+tilt*point
	var hit := Seam.find(world,aim+tilt*view,aim)
	check(hit.ok,message+" "+hit.get("error",""))
	if not hit.ok: return
	check(hit.a == edge and hit.b == support and hit.point.distance_to(aim)<.00005 and absf(hit.tangent.dot(tilt*axis))>.999,message+" material and edge")
	check(Seam.valid_span(hit,aim) and Seam.valid_pair(edge,support,aim),message+" retained")

func deny(a: PhysicsBody3D,b: PhysicsBody3D,point: Vector3,view: Vector3,message: String) -> void:
	var aim := center+tilt*point
	check(not Seam.valid_pair(a,b,aim),message+" rejected by pair")
	check(not Seam.find(world,aim+tilt*view,aim).ok,message+" rejected by aim")

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for recipe in ScrapCatalog.entries()+OemCatalog.entries()+VehicleCatalog.entries():
		recipes[recipe.recipe] = recipe
	for recipe in OemCatalog.entries():
		var id: String = recipe.recipe
		center.x += 2
		var part := spawn(id)
		var plate := spawn("flat_plate_280mm",Vector3(-.14,-.009,0))
		expect(plate,part,Vector3.ZERO,Vector3(.2,-.2,0),Vector3.BACK,id+" as support")
		center.x += 2
		part = spawn(id)
		plate = spawn("flat_plate_750mm",Vector3(0,-.009,0))
		var pad := part.find_children("*","CollisionShape3D",false,false)[0] as CollisionShape3D
		var lip := Vector3.RIGHT*(pad.shape as BoxShape3D).size.x*.5
		if id == "oem_deck":
			deny(part,plate,lip,Vector3(.2,.2,0),"Hidden deck chord")
		else:
			expect(part,plate,lip,Vector3(.2,.05,0),Vector3.BACK,id+" as edge")
	center.x += 2
	var deck := spawn("oem_deck")
	var bridge := spawn("flat_plate_500mm",Vector3(.23,.033,-.215))
	expect(bridge,deck,Vector3(.34,.024,0),Vector3(0,.2,.2),Vector3.RIGHT,"Deck outer flat")
	var contact := Seam.find(world,center+tilt*Vector3(.2,.22,.2),center+tilt*Vector3(.2,.024,0))
	check(contact.ok and absf(contact.start.distance_to(contact.end)-.43)<.0001,"One supporting plane through radial split")
	center.x += 2
	var frame := spawn("oem_frame_2")
	var shelf := spawn("flat_plate_500mm",Vector3(.50,.401,0))
	var brace := spawn("triangular_gusset_240mm",Vector3(.37,.56,0),Basis(Vector3.RIGHT,-PI/2))
	expect(brace,frame,Vector3(.25,.47,.010),Vector3(.15,0,.2),Vector3.UP,"Brace on shoulder pad")
	expect(brace,shelf,Vector3(.34,.41,.010),Vector3(0,.2,.2),Vector3.RIGHT,"Brace on shelf")
	center.x += 2
	var camera := spawn("oem_stalk")
	var cap := spawn("flat_plate_280mm",Vector3(0,.42,0))
	deny(camera,cap,Vector3(.0415,.411,0),Vector3(.2,-.1,0),"Camera case")
	center.x += 2
	var leg := spawn("oem_leg_radial")
	var foot := spawn("flat_plate_280mm",Vector3(0,.329,.37))
	var edge := Vector3(.032,.32,.37)
	check(not Seam.valid_pair(leg,foot,center+tilt*edge),"Cartridge has no fictitious parked sole")
	var rig: Dictionary = leg.get_meta(&"oem_rig")
	expect(rig.joints.back(),foot,edge,Vector3(.2,-.1,0),Vector3.BACK,"Moving sole supports its own weld")
	center.x += 2
	var actuator := spawn("oem_arm_2_left")
	var cover := spawn("flat_plate_280mm",Vector3(0,.114,-.215))
	deny(actuator,cover,Vector3(.0429,.105,-.02),Vector3(.15,-.05,0),"Actuator core")
	center.x += 2
	var rail := spawn("oem_socket_vc")
	var rail_cap := spawn("flat_plate_280mm",Vector3(.137,.065,0))
	deny(rail,rail_cap,Vector3(.146,.056,0),Vector3(.15,-.02,0),"Tray rail")
	center.x += 2
	var bay := spawn("oem_socket_bp_1") as VehicleModule
	var pack := spawn("veh_battery_1",Vector3.UP*.024) as VehicleModule
	check(world.robotics.insert(bay,pack).is_empty(),"Engage BP-I latch")
	deny(pack,bay,Vector3(.145,.016,0),Vector3(.2,.1,0),"Retained battery")
	center.x += 2
	var dock := spawn("oem_socket_vc") as VehicleModule
	var module := spawn("veh_cluster",Vector3.UP*.024) as VehicleModule
	check(world.robotics.insert(dock,module).is_empty(),"Engage VC-1 latch")
	deny(module,dock,Vector3(.125,.016,0),Vector3(.2,.1,0),"Retained controller")
	world.queue_free()
	await physics_frame
	print("OEM weld geometry · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
