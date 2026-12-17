extends "res://tests/fixtures/rd030b71/carrier.gd"
## Real stock, attachment graph, InventoryScreen and viewport GUI drag events.
var screen: InventoryScreen
var pilot72: OemPilot

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 12: await physics_frame
	var order := preload("res://scripts/scrap/service_carrier.gd").new().order(world.scrap_supply)
	check(order.ok, "Order Hall M")
	if order.ok: await inventory_trial(order.parts)
	world.queue_free()
	await process_frame
	print("Mounted inventory · %d checks · %d failures" % [checks, failures])
	quit(int(failures > 0))

func frames() -> void:
	for i in 5: await process_frame

func pointer(point: Vector2, delta: Vector2, down: bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.global_position = point
	motion.position = point
	motion.relative = delta
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(motion,true)

func button(point: Vector2, down: bool) -> void:
	var click := InputEventMouseButton.new()
	click.global_position = point
	click.position = point
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = down
	click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(click,true)

func begin_drag(source: Control, target: Control) -> void:
	var a := source.get_global_rect().get_center()
	var b := target.get_global_rect().get_center()
	pointer(a,Vector2.ZERO,false)
	button(a,true)
	pointer(a + Vector2.RIGHT*24,Vector2.RIGHT*24,true)
	pointer(b,b-a-Vector2.RIGHT*24,true)
	check(root.gui_is_dragging(),"Native viewport drag from %s to %s" % [a,b])

func cell(owner: InteractableObject, index := 0) -> Button:
	return screen.grid.get_child(screen.mounted.slots.find(owner)).get_child(index)

func inventory_trial(stock: Array) -> void:
	var dock := stock[11] as PhysicalContainer
	var gun := stock[13] as FasteningTool
	var deck := stock[18] as InteractableObject
	var supply: ScrapSupply = world.scrap_supply
	var graph: FasteningSystem = world.fastening
	var actor: OtisController = world.get_node("Otis")
	var original := actor.equipment.container.items()
	var belt := actor.equipment.workshop.belt
	screen = world.get_node("InteractionUI").inventory
	pilot72 = world.optics.pilot
	for i in 120: await physics_frame
	var machine: Dictionary = world.machines.describe(stock[0])
	check(pilot72.start(machine.cluster).is_empty(),"Start pilot")
	for i in 60: await physics_frame
	press(KEY_W,true)
	tap(KEY_T)
	press(KEY_W,false)
	await frames()
	check(screen.active and screen.construct_pilot == pilot72 and pilot72.move == Vector2.ZERO,"T cancels motion")
	if not screen.active: return
	check(screen.mounted.slots == [dock] and screen.mounted.fittings.size() == 2,"Only installed storage, rail and finite rack")
	check(dock.storage.insert(gun).is_empty(),"Load original loose tool")
	var extra := supply.create_article(supply.equipment_catalog[1],supply.next_id,deck.global_transform.translated_local(Vector3(.22,.019,.015))) as PhysicalContainer
	graph.sync_body_transform(extra)
	var bolt := graph.create_round(FasteningTool.GRADES[0])
	var issue := graph.install(bolt,extra.to_global(Vector3(0,.019,.105)),-extra.global_basis.y,.1)
	check(issue.is_empty(),"Attach identical dock " + issue)
	await frames()
	check(screen.mounted.slots == [dock,extra],"Live graph adds real slot")
	if screen.mounted.slots != [dock,extra]: return
	var kg: float = world.machines.describe(stock[0]).mass_kg
	var point := cell(dock,1).get_global_rect().get_center()
	pointer(point, Vector2.ZERO, false)
	button(point,true)
	button(point,false)
	check(screen.selected == gun and screen.details.text.contains("MAGAZINE"),"Stock inspection with live magazine")
	begin_drag(cell(dock,1),cell(extra))
	button(cell(extra).get_global_rect().get_center(),false)
	await frames()
	check(dock.storage.items().is_empty() and extra.storage.items() == [gun] and gun.storage_owner == extra.storage,"Physical container transfer")
	if gun.storage_owner != extra.storage: return
	check(absf(world.machines.describe(stock[0]).mass_kg - kg)<.001,"No duplicate mass")
	begin_drag(cell(extra),cell(dock))
	button(cell(dock).get_global_rect().get_center(),false)
	await frames()
	check(screen.mounted.slots == [extra,dock] and pilot72.loadout.mounted_slots == [extra,dock] and extra.storage.contains(gun),"Reorder headings without moving contents")
	begin_drag(cell(extra,1),screen.slot_button)
	button(screen.slot_button.get_global_rect().get_center(),false)
	await frames()
	check(pilot72.equipped == gun and extra.storage.items().is_empty(),"Draw via hand drop " + pilot72._notice)
	if pilot72.equipped == gun:
		begin_drag(screen.slot_button,cell(extra))
		button(cell(extra).get_global_rect().get_center(),false)
		await frames()
		check(not pilot72.equipped and extra.storage.items() == [gun],"Stow via explicit hand drag " + pilot72._notice)
	if gun.storage_owner != extra.storage: return
	var spare := supply.create_article(supply.equipment_catalog[4],supply.next_id,dock.global_transform*ScrapSupply.EquipmentStock.DOCK_POSE)
	check(dock.storage.insert(spare).is_empty(),"Full loadout")
	await frames()
	tap(KEY_2)
	await frames()
	var hotbar: EquipmentDiagnostics = world.get_node("InteractionUI").mounted
	var key_label: Label = hotbar.row.get_child(1).get_child(0)
	check(pilot72.equipped == gun and key_label.get_theme_color("font_color") == EquipmentDiagnostics.ACTIVE,"Assigned shortcut highlighted with real tool in hand")
	tap(KEY_3)
	await frames()
	check(pilot72.equipped == gun and dock.storage.items() == [spare],"Occupied arm cannot displace either gun")
	tap(KEY_1)
	await frames()
	check(extra.storage.items() == [gun],"Hands returns to originating dock")
	if not extra.storage.contains(gun): return
	begin_drag(cell(extra,1),cell(dock))
	button(cell(dock).get_global_rect().get_center(),false)
	await frames()
	check(extra.storage.items() == [gun] and dock.storage.items() == [spare],"Refuse occupied destination")
	begin_drag(cell(extra,1),cell(dock))
	var payload: Variant = root.gui_get_drag_data()
	check(graph.remove(bolt),"Detach while dragging")
	await frames()
	check(not root.gui_is_dragging() and screen.mounted.slots == [dock],"Disconnect cancels viewport drag")
	screen.mounted.drop(Vector2.ZERO,payload,dock)
	button(Vector2.ZERO,false)
	check(extra.storage.items() == [gun] and dock.storage.items() == [spare],"Stale drag cannot change ownership")
	begin_drag(cell(dock,1),screen.slot_button)
	var camera := world.optics.selected as VehicleModule
	var condition := camera.definition.condition
	camera.definition.condition = "Broken"
	button(screen.slot_button.get_global_rect().get_center(),false)
	await frames()
	check(not screen.active and not world.optics.active() and dock.storage.items() == [spare],"Camera loss aborts transfer and closes UI")
	camera.definition.condition = condition
	check(pilot72.start(machine.cluster).is_empty(),"Re-enter original pilot")
	await frames()
	tap(KEY_T)
	await frames()
	if not screen.active: return
	await overflow(stock[10],dock)
	begin_drag(cell(dock,1),screen.slot_button)
	payload = root.gui_get_drag_data()
	for battery in machine.batteries: battery.charge_wh = 0.
	button(screen.slot_button.get_global_rect().get_center(),false)
	await frames()
	check(not screen.active and not world.optics.active() and dock.storage.items() == [spare],"Power loss before mouse release keeps tool secure")
	check(actor.controls_enabled and actor.equipment.container.items() == original and actor.equipment.workshop.belt == belt,"Otis keeps original gear")
	check(screen.show_inventory(world.get_node("InteractionUI").hud),"Reopen same screen as Otis")
	check(screen.belt_panel.visible and screen._preview_column.visible and not screen.construct_pilot,"Restored personnel panels")
	screen.mounted.drop(Vector2.ZERO,payload,dock)
	check(dock.storage.items() == [spare],"Closed provider rejects old drag")
	screen.hide_inventory()

func overflow(rail: WorkshopWearable, dock: PhysicalContainer) -> void:
	# Populate the existing six-cell rail with ordinary one-cell pouches.
	var bench: WorkshopEquipmentBench = world.equipment_bench
	var clips: Array[WorkshopWearable] = []
	for i in rail.mounting_cells:
		var clip := bench.attachment("UI-P%d" % i, "Utility pouch", 1, Vector3(.19,.10,.10), 1., &"", Vector3.ZERO)
		check(rail.check_mount(clip,i,0).is_empty(),"Accept clip %d" % i)
		rail.mount(clip,i,0)
		clips.append(clip)
	var gauge := bench.registry[&"RD016-GAUGE"]
	check(clips[5].storage.insert(gauge).is_empty(),"Load unbound rail pouch")
	await frames()
	var hud: EquipmentDiagnostics = world.get_node("InteractionUI").mounted
	check(screen.mounted.slots.size() == 7 and hud.row.get_child_count() == 6,"Hands and five keys, seven real T slots")
	if screen.mounted.slots.size() != 7: return
	check(cell(clips[5]).text.begins_with("T") and screen.mounted.slots[0] == dock,"Overflow stays accessible without stealing a hotkey")
	begin_drag(cell(clips[5],1),cell(clips[0]))
	button(cell(clips[0]).get_global_rect().get_center(),false)
	await frames()
	check(clips[0].storage.items() == [gauge] and clips[5].storage.items().is_empty(),"Transfer from unbound pouch")
	begin_drag(cell(clips[5]),cell(clips[0]))
	button(cell(clips[0]).get_global_rect().get_center(),false)
	await frames()
	check(screen.mounted.slots[1] == clips[5] and screen.mounted.slots[6] == clips[0] and gauge.storage_owner == clips[0].storage,"Swap shortcut with overflow slot")
