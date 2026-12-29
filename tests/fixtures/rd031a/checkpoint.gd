extends "res://tests/validate_storage_cells.gd"
## Run in an empty profile. Repeat in a second process with -- --restore.
## Only the starting poses are scripted. The ray, magazine, hinges, sweep,
## socket, contact power, fastener graph and save publication are production.
const Plan = preload("res://scripts/builder/plan.gd")
const Library = preload("res://scripts/builder/library.gd")
const Runtime = preload("res://scripts/builder/runtime.gd")
const Files = preload("res://scripts/builder/files.gd")
const Kit = preload("res://scripts/builder/kit.gd")
const Checkpoint = preload("res://scripts/builder/checkpoint.gd")
const Retire = preload("res://tests/fixtures/rd030x/retire.gd")
const DRAW := 1375.0
const SECONDS := 2.75
var doc := Library.example()
var threshold: Vector3
var articles := {}
var graph: FasteningSystem
var service: RoboticsService
var slider: Node
var slot: String
var initial_wh: float

func run() -> void:
	var reader := OS.get_cmdline_user_args().has("--restore")
	doc.id = "cold_fixture_031a"
	slot = Files.root().path_join(Files.SLOT)
	initial_wh = Plan.get_record(doc,"pack").charge
	threshold = Plan.portal(doc,Plan.get_record(doc,"freight")).origin
	if FileAccess.file_exists(WorldPersistence.PATH) or (not reader and (FileAccess.file_exists(slot) or FileAccess.file_exists(slot+".bak"))):
		check(false,"Run only in an isolated profile without a previous slot.")
	elif reader:
		await _read()
	else:
		await _write()
	if is_instance_valid(facility): await Retire.unload(self,facility)
	check(not FileAccess.file_exists(WorldPersistence.PATH),"No Hall checkpoint created")
	print("RD-031A cold checkpoint · %s · %d checks · %d failures" % ["reader" if reader else "writer",checks,failures])
	quit(int(failures!=0))

func _start(state: Dictionary = {}) -> bool:
	facility = Runtime.create(doc,"upper",state)
	root.add_child(facility)
	current_scene = facility
	var issue: String = await facility.world_restored
	check(issue.is_empty(),"Stage department · "+issue)
	if not issue.is_empty(): return false
	otis = facility.get_node("Otis")
	articles = facility.builder_items
	slider = facility.builder_doors.freight
	graph = facility.fastening
	service = facility.robotics
	return true

func _place(body: RigidBody3D, pose: Transform3D) -> void:
	body.global_transform = pose
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.sleeping = false
	graph.sync_body_transform(body)

func _bolt(origin: Vector3, a: PhysicsBody3D, b: PhysicsBody3D) -> void:
	var gun: FasteningTool = articles.gun
	check(not gun.rounds.is_empty(),"Uni-Bolt loaded")
	if gun.rounds.is_empty(): return
	var round: InstalledFastener = gun.rounds.back()
	var status := gun.fire_ray(origin,Vector3.DOWN,otis)
	check(status.begins_with("INSTALLED") and round.a==a and round.b==b,"Bore both surfaces · "+status)
	check(not gun.rounds.has(round) and graph.between(a,b)!=null,"Transfer magazine round into graph")

func _power() -> void:
	var socket: VehicleModule = articles.receiver
	var pack: VehicleModule = articles.pack
	var face: StaticBody3D = articles.table.get_node("PlaceholderCollision")
	_bolt(socket.to_global(Vector3(.115,.09,.073)),socket,face)
	if failures: return
	var pose := socket.global_transform.translated_local(Vector3.UP*.115)
	var supply: ScrapSupply = facility.scrap_supply
	var wrong: VehicleModule
	for row in supply.oem_catalog:
		if row.recipe=="oem_bp_01":
			wrong = supply.create_article(row,supply.next_id,pose)
			break
	check(wrong!=null,"Acquire BP/01 for mismatch check")
	if wrong==null: return
	check(not service.insert(socket,wrong).is_empty() and service.latch(socket)==null,"Reject incompatible pack")
	wrong.free()
	_place(pack,pose)
	var issue := service.insert(socket,pack)
	check(issue.is_empty(),"Latch matching pack · "+issue)
	if failures: return
	check(service.withdraw(pack).is_empty() and not pack.fastened,"Release the physical pack")
	check(service.insert(socket,pack).is_empty(),"Reseat pack")
	var bus: Dictionary = facility.machines.describe(socket)
	check(bus.available_w>=DRAW and bus.batteries==[pack],"Live contacts on the attached receiver")
	MachinePower.draw(bus,DRAW,SECONDS)
	check(absf(pack.charge_wh-(initial_wh-DRAW*SECONDS/3600.))<.000001,"Metered charge decrement")

func _shelf() -> Vector3:
	var locker := Plan.get_record(doc,"locker")
	return Vector3(-.24*locker.w,.402*locker.h+.0375,0)

func _write() -> void:
	if not await _start(): return
	await frames(30)
	_power()
	if failures: return
	var locker: LayoutPlaceholder = articles.locker
	for door in locker.doors: door.toggle()
	check(slider.toggle(),"Operate loading entrance")
	await frames(100)
	check(slider.opened and not slider.moving,"Door fully retracted")
	for door in locker.doors: check(absf(door.rotation.y)>1.9,"Open real locker hinges")
	_place(articles.probe,locker.global_transform.translated_local(_shelf()+Vector3.UP*.002))
	locker.doors[0].toggle()
	_place(articles.plate1,Transform3D(Basis.IDENTITY,threshold+Vector3(-.034,.009,0)))
	_place(articles.plate2,Transform3D(Basis.IDENTITY,threshold+Vector3(.034,.027,0)))
	_bolt(threshold+Vector3.UP*.09,articles.plate2,articles.plate1)
	if failures: return
	await frames(100)
	check(slider.obstructed() and not slider.toggle(),"Threshold interlock protects stock")
	check(otis.equipment.pick_up(articles.gun).ok,"Pick up the partially loaded tool")
	if not _publish(true): return
	check(otis.equipment.stow().ok,"Stow gun before moving to the other room")
	otis.global_position = Plan.frame(doc,"store").origin+Vector3.UP*.01
	otis.velocity = Vector3.ZERO
	graph.sync_body_transform(otis)
	await frames(18)
	if not _publish(false): return
	var before := FileAccess.get_sha256(slot)
	var backup := FileAccess.get_sha256(slot+".bak")
	var envelope := Files.test(doc)
	check("another session" in Files.save_test(doc,envelope.state,"missing"),"Reject an old session before staging")
	var stale := WorldSaveFile.publish(slot,envelope,"missing",true,Files._envelope)
	check(not stale.is_empty(),"Reject stale concurrent publication after staging")
	if envelope.has("error"):
		check(false,envelope.error)
		return
	var invalid: Dictionary = envelope.state.duplicate(true)
	invalid.environment.aurora.cognition.perception.records = [{"kind":"contact","entity":"@probe","room":"hall","count":1,"age":0}]
	check(not Files.save_test(doc,invalid).is_empty(),"Reject an observation outside the department")
	invalid = envelope.state.duplicate(true)
	invalid.entities.records[invalid.items.pack].charge_wh = -1.
	check(not Files.save_test(doc,invalid).is_empty(),"Reject invalid energy")
	var duplicate: Dictionary = envelope.state.duplicate(true)
	duplicate.items.plate1 = duplicate.items.plate2
	check(not Files.save_test(doc,duplicate).is_empty(),"Reject duplicate article")
	var altered := doc.duplicate(true)
	altered.name += " changed"
	check(Files.test(altered).has("error") and Files.revision(Files.snapshot())==Files.revision(doc),"Revision mismatch preserves snapshot")
	check(before==FileAccess.get_sha256(slot) and backup==FileAccess.get_sha256(slot+".bak"),"Both checkpoints intact")

func _publish(upper: bool) -> bool:
	var state := Checkpoint.capture(facility,doc)
	check(not state.has("error"),"Capture · "+str(state.get("error","")))
	if failures: return false
	_inspect(state,upper)
	if failures: return false
	var issue := Files.save_test(doc,state)
	check(issue.is_empty(),"Publish test · "+issue)
	return issue.is_empty()

func _inspect(state: Dictionary, upper: bool) -> void:
	var expected: Transform3D = InventoryItem.parse_pose(state.environment.otis.pose)
	var room := "shop" if upper else "store"
	check(state.environment.otis.room==room and facility.location_at(otis.global_position).room_id==room,"Correct room "+room)
	check(otis.global_transform.is_equal_approx(expected) and absf(expected.origin.y-(3. if upper else 0.))<.015,"Exact Otis stance and floor")
	var locker: LayoutPlaceholder = articles.locker
	check(absf(locker.doors[0].rotation.y)<.001 and locker.doors[1].rotation.y< -1.9,"Independent locker leaves")
	var dimensions := Plan.get_record(doc,"locker")
	for i in 2:
		var leaf: LockerDoor = locker.doors[i]
		var server: Transform3D = PhysicsServer3D.body_get_state(leaf.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM)
		check(server.is_equal_approx(leaf.global_transform),"Hinge and physical body agree before next physics step")
		var at := Vector3(-.24*leaf.handedness*dimensions.w,.52*dimensions.h,-.525*dimensions.d)
		var ray := PhysicsRayQueryParameters3D.create(locker.to_global(at+Vector3.FORWARD*.1),locker.to_global(at+Vector3.BACK*.1))
		var hit := locker.get_world_3d().direct_space_state.intersect_ray(ray)
		check(hit.get("collider")==leaf if i==0 else hit.is_empty(),"Physical left compartment shut and right clear")
	check(locker.to_local(articles.probe.global_position).distance_to(_shelf())<.006,"Physical OP/01 on the middle shelf")
	for article in Kit.articles(doc):
		var id: String = state.items[article.id]
		check(WorldEntities.resolve(facility,id)==articles[article.id],"Persistent serial "+id)
		if article.kind=="gun":
			var ammo: Dictionary = state.entities.records[id].ammo
			check(articles.gun.rounds.size()==FasteningTool.CAPACITY-2,"Only unspent rounds in the magazine")
			var rounds := WorldEntities.rounds(articles.gun,articles.gun.rounds)
			var match_rounds: bool = rounds.size()==ammo.rounds.size()
			for n in mini(rounds.size(),ammo.rounds.size()):
				if rounds[n].id!=int(ammo.rounds[n].id) or rounds[n].grade!=int(ammo.rounds[n].grade):
					match_rounds = false
			check(match_rounds,"Retain round identities and grades")
			if upper:
				check(otis.equipment.held_item()==articles.gun,"Hand owns gun on landing")
			else:
				check(articles.gun.storage_owner==otis.equipment.container,"Satchel owns gun in store")
			continue
		var pose: Transform3D = InventoryItem.parse_pose(state.entities.records[id].pose)
		check(pose.origin.distance_to(articles[article.id].global_position)<.0002,"Restore article pose "+id)
	check(slider.opened and state.doors.freight,"Freight open")
	check(articles.plate1.global_position.x<threshold.x and articles.plate2.global_position.x>threshold.x,"Assembly spans threshold")
	check(state.connections.bolts.size()==2 and state.connections.latches.size()==1,"Unique physical connections")
	for row: Dictionary in state.connections.bolts:
		var a := WorldEntities.resolve(facility,row.a) as PhysicsBody3D
		var b := WorldEntities.resolve(facility,row.b) as PhysicsBody3D
		var joint := graph.between(a,b)
		check(joint!=null and joint.id==row.group and joint.bolts.size()==1,"Restored group %s" % row.group)
		if joint==null or joint.bolts.is_empty(): continue
		var bolt := joint.bolts[0]
		var head: Transform3D = InventoryItem.parse_pose(row.head)
		check(bolt.id==row.id and bolt.a==a and bolt.b==b and bolt.local_a.is_equal_approx(head.origin)
			and bolt.local_b.is_equal_approx(WorldEntities.vector(row.back)) and bolt.local_orientation.is_equal_approx(head.basis),"Bolt %s and both local endpoints" % row.id)
		check(graph.physics_root(a)==graph.physics_root(b) and WorldEntities.id_for(graph.physics_root(a))==row.root,"Retain physical root")
	var pack: VehicleModule = articles.pack
	var socket: VehicleModule = articles.receiver
	var link := service.latch(socket)
	check(link!=null and link.b==pack and facility.machines.describe(socket).batteries==[pack],"Retained electrical bank")
	check(absf(pack.charge_wh-(initial_wh-DRAW*SECONDS/3600.))<.000001,"Exact measured energy")
	print("Checkpoint · ",room," ",otis.global_position," · ",pack.charge_wh," Wh · ",state.items)

func _read() -> void:
	for upper: bool in [false,true]:
		var envelope := Files.test(doc,upper)
		check(not envelope.has("error"),"Read checkpoint · "+str(envelope.get("error","")))
		if failures: return
		doc = envelope.doc
		if not await _start(envelope.state): return
		_inspect(envelope.state,upper)
		if failures: return
		await frames(5)
		check(slider.obstructed() and not slider.toggle(),"Recovered interlock still blocks closing")
		var carrier := graph.physics_root(articles.plate1) as RigidBody3D
		_place(carrier,carrier.global_transform.translated(Vector3.RIGHT*.9))
		await frames(8)
		check(graph.between(articles.plate1,articles.plate2)!=null and not slider.obstructed(),"Move complete recovered assembly")
		check(slider.toggle(),"Close clear entrance")
		check(Checkpoint.capture(facility,doc).has("error"),"Refuse mid-sweep save")
		await frames(100)
		check(not slider.opened and not slider.moving,"Closed and stationary")
		check(slider.toggle(),"Reopen after moving assembly")
		await frames(100)
		check(slider.opened and not slider.moving,"Fully open again")
		check(not Checkpoint.capture(facility,doc).has("error"),"Can save after resumed play")
		if upper: await _stationary_actor()
		await Retire.unload(self,facility)

func _stationary_actor() -> void:
	otis.global_position = threshold+Vector3.UP*.003
	otis.velocity = Vector3.ZERO
	graph.sync_body_transform(otis)
	await frames(16)
	var before := otis.global_position
	var state := Checkpoint.capture(facility,doc)
	check(not state.has("error") and slider.obstructed(),"Stationary Otis occupies open doorway")
	if failures: return
	await Retire.unload(self,facility)
	if not await _start(state): return
	check(otis.global_position.distance_to(before)<.0001 and slider.opened and slider.obstructed(),
		"Continue at the centre of the threshold before time resumes")
	await frames(4)
	check(otis.global_position.distance_to(before)<.01 and not slider.toggle(),
		"No delayed impulse or closing through Otis")
