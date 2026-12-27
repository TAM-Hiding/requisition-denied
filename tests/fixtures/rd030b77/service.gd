extends "res://tests/fixtures/shop_build/collection.gd"
## Order through the terminal and operate a real E menu. Stage Otis at
## the rack label. No edits to fasteners, link placement or controller.
const Keys := preload("res://scripts/robotics/oem_actions.gd")
const Ability := preload("res://scripts/robotics/arm_capability.gd")
const Exchange := preload("res://scripts/robotics/rack_exchange.gd")
var world: Node
var parts: Array[InteractableObject] = []
var ids := []
var graph: FasteningSystem
var bench: Exchange

func ticks(n: int) -> void:
	for i in n: await physics_frame

func run() -> void:
	root.size = Vector2i(1280,720)
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await ticks(12)
	graph = world.fastening
	var panel: ScrapPanel = world.robotics_session.scrap_panel
	world.scrap_supply.delivered.connect(delivered)
	panel._tabs[3].pressed.emit()
	panel.select_stock(16)
	panel.dispense_button.pressed.emit()
	world.scrap_supply.delivered.disconnect(delivered)
	print("Q ",parts.size()," ",panel.feedback.text)
	check(parts.size()==39,"Terminal delivers Q with free case")
	if parts.size()>=39:
		for part in parts: ids.append(WorldEntities.id_for(part))
		await ticks(80)
		await operate()
	world.queue_free()
	await process_frame
	print("RS-1 · %d checks · %d failures"%[checks,failures])
	quit(int(failures>0))

func delivered(part: InteractableObject) -> void:
	parts.append(part)

func operate() -> void:
	var actor: OtisController = world.get_node("Otis")
	var ui = world.get_node("InteractionUI")
	var rack := parts[9] as VehicleModule
	var faces := Vector3i.ZERO
	for child in rack.get_children():
		# The compound root also carries copies of the attached limb shapes.
		if child.has_meta(&"fastener_body"): continue
		if child is CollisionShape3D and child.has_meta(&"oem_pad") and child.shape is BoxShape3D:
			var size: Vector3 = child.shape.size
			faces[size.min_axis_index()] += 1
	check(faces==Vector3i(2,1,2),"RS-1 has two shoulder lands, a hip plate and two receiver backings")
	var count := graph.installed_count()
	var view: Vector3 = rack.to_global(Vector3(0,1.65,-.123))
	actor.global_position = rack.to_global(Vector3(0,.015,-1.05))
	actor.velocity = Vector3.ZERO
	actor.global_rotation.y = atan2(actor.global_position.x-view.x,actor.global_position.z-view.z)
	graph.sync_body_transform(actor)
	actor.camera.make_current()
	await ticks(14)
	actor.camera.look_at(view)
	await ticks(3)
	ui.interact_with_target(false)
	await ticks(3)
	check(ui.menu_open and ui.menu_target==rack,"E on RS-1 nameplate")
	var index: int = ui.menu_actions.find(&"exchange_limbs")
	if index<0: return
	ui.menu_items.get_child(index).pressed.emit()
	await ticks(2)
	var dialog = world.robotics.editing
	bench = dialog.bay
	check(dialog.visible and bench.offers.size()==18,"Five racks and 18 serialised replacements · "+bench.issue)
	if bench.issue: return
	var old: VehicleModule = bench.parked.armL.part
	var head: VehicleModule = bench.offers["armLGA-1"].part
	# A drum is bulkier than a hand. A real obstruction on the incoming
	# shoulder must veto the whole two-side exchange before any bolt moves.
	var stop := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3.ONE*.025
	stop.add_child(box)
	world.add_child(stop)
	stop.global_transform = old.global_transform*head.get_node("HoistExit").transform
	graph.sync_body_transform(stop)
	var refusal := bench.exchange({"armR":"TA-1","armL":"GA-1"})
	check(refusal=="Obstructed work envelope" and graph.installed_count()==count and graph.between(rack,head)!=null and graph.between(parts[0],parts[4])!=null,"Blocked drum leaves all original bolts fitted · "+refusal)
	stop.free()
	for button in dialog.rows.get_child(0).get_children():
		if button is Button and button.text=="GA-1":
			button.pressed.emit()
			break
	await ticks(4)
	var machine: Dictionary = world.machines.describe(parts[0])
	check(head in machine.roles.arm and not old in machine.members and graph.between(rack,old)!=null,"Menu exchanges left only · "+dialog.note.text)
	dialog.binding.select(Keys.DEFAULTS.keys().find(&"fork_raise"))
	dialog.change.pressed.emit()
	var event := InputEventKey.new()
	event.physical_keycode = KEY_B
	event.pressed = true
	dialog._input(event)
	check(Keys.key_for(&"fork_raise")==KEY_B and Keys.matches(event,&"fork_raise"),"Physical rebind via stand")
	check(Keys.change(&"fork_raise",KEY_K)!="" and Keys.change(&"fork_raise",KEY_I)=="","Reject duplicate and restore binding")
	await ticks(28)
	dialog.restore.pressed.emit()
	print("RESTORE ",dialog.note.text," ",bench.issue)
	check(bench.parked.has("armL") and bench.parked.armL.part==old and graph.between(rack,head)!=null,"One-button recovery preserves serials")
	dialog.hide()
	await ticks(45)
	check(not ui.menu_open and actor.controls_enabled,"Return to floor operator")
	await change({"armL":"GA-1","armR":"TA-1","legL":"LD-2","legR":"LD-2"})
	machine = world.machines.describe(parts[0])
	check(machine.roles.arm.size()==2 and machine.roles.leg.size()==2 and graph.installed_count()==count,"Retained physical bolt count")
	var pilot: OemPilot = world.optics.pilot
	check(pilot.start(parts[6]).is_empty(),"Pilot mixed carrier")
	for part in machine.roles.arm:
		var grip = pilot.grips[part]
		grip.request(KEY_G)
		check(not grip.active() and not Ability.jaw(part),"No implicit hand on "+Ability.family(part))
	check(not bench.exchange({"armL":"WA-1"}).is_empty(),"Cannot exchange while piloting")
	world.optics.finish()
	await ticks(10)
	await change({"armL":"RA-1","armR":"MA-1","legL":"LW-1","legR":"LW-1"})
	var reach: VehicleModule = bench.parked.armL.part
	check(pilot.start(parts[6])=="","Power installed RA-1")
	if pilot.arm!=reach: key(world.optics,KEY_TAB)
	key(world.optics,KEY_I)
	await ticks(42)
	key(world.optics,KEY_I,false)
	world.optics.finish()
	await ticks(50)
	var stroke: float = reach.get_meta(&"oem_rig").extension
	check(stroke>.21,"Park a partly extended wrist")
	await resume()
	if not bench or not is_instance_valid(bench.frame): return
	var saved := bench.parked.get("armL",{}) as Dictionary
	check(not saved.is_empty() and absf(saved.part.get_meta(&"oem_rig").extension-stroke)<.002,"Retained stroke without re-running the motor")
	# Original serialized parts are now spread between three racks.
	await change({"armL":"WA-1","armR":"WA-1","legL":"LW-2","legR":"LW-2"})
	check(bench.parked.has("armL") and bench.parked.armL.part==parts[2] and bench.parked.armR.part==parts[4] and bench.parked.legL.part==parts[1] and bench.parked.legR.part==parts[3],"Exact original stock after Continue")
	check(graph.installed_count()==count and parts[0].global_basis.y.y>.99,"Reversible hardware, upright")
	await charge()

func change(request: Dictionary) -> void:
	var problem := bench.exchange(request)
	check(problem.is_empty(),"Exchange "+str(request)+" "+problem)
	await ticks(46)
	bench.refresh()
	for slot in request:
		check(bench.parked.has(slot) and bench.parked[slot].family==request[slot],"Independent station "+slot)

func resume() -> void:
	var snapshot := WorldPersistence.capture(world)
	var error := String(WorldPersistence.validate(snapshot.data)) if snapshot.ok else String(snapshot.error)
	check(error.is_empty(),"Bench save "+error)
	if error: return
	var checkpoint: Dictionary = JSON.parse_string(JSON.stringify(snapshot.data,"",false,true))
	bench = null
	world.queue_free()
	await ticks(4)
	world = preload("res://scenes/facility.tscn").instantiate()
	world.pending_world = checkpoint
	root.add_child(world)
	current_scene = world
	error = await world.world_restored
	check(error.is_empty(),"Continue "+error)
	if error: return
	await ticks(76)
	graph = world.fastening
	var found := {}
	for item in WorldEntities.bodies(world): found[WorldEntities.id_for(item)] = item
	parts.clear()
	for id in ids: parts.append(found[id])
	bench = Exchange.new(world,parts[9])
	check(bench.issue.is_empty() and bench.parked.armL.family=="RA-1" and bench.parked.armR.family=="MA-1","Mixed equipment retained "+bench.issue)

func charge() -> void:
	var donor := parts[20] as VehicleModule
	var dock := parts[21] as VehicleModule
	var supply: ScrapSupply = world.scrap_supply
	var pack: VehicleModule = supply.create_article(supply.oem_catalog.filter(func(row): return row.recipe=="oem_bp_04")[0],
		supply.next_id,dock.global_transform.translated_local(Vector3.UP*.13))
	pack.charge_wh = 0.
	graph.sync_body_transform(pack)
	var problem: String = world.robotics.insert(dock,pack)
	check(problem.is_empty(),"Seat empty pack "+problem)
	var start := donor.charge_wh
	await ticks(60)
	print("Transfer ",start-donor.charge_wh," → ",pack.charge_wh)
	check(absf(start-donor.charge_wh-1000./3600.)<.006 and absf(pack.charge_wh-.25)<.006,"Conserved donor charge less DC losses")
	var before := pack.charge_wh
	check(world.robotics.withdraw(pack)=="","Remove recipient")
	await ticks(6)
	check(pack.charge_wh==before,"No wireless charge")
