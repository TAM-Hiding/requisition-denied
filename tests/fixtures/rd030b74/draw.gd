extends SceneTree

# Headless windows cannot capture a mouse. Preserve the gameplay input
# dispatcher, numeric bindings, transfer clock and the actual ownership graph.
class TestInput extends OtisLocomotion:
	func input_active() -> bool:
		return actor.controls_enabled

var world: Node3D
var eq: EquipmentController
var shop: WorkshopEquipment
var rig: WayfarerRig
var gun: FasteningTool
var checks := 0
var failures := 0
var snapshots: Array[Dictionary] = []
var serial := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1

func wait_ticks(n: int) -> void:
	for i in n: await physics_frame

func tap(code: int) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)

func trigger(down: bool) -> void:
	var event := InputEventAction.new()
	event.action = &"tool_primary"
	event.pressed = down
	root.push_input(event,true)

func snapshot() -> void:
	var state := WorldPersistence.capture(world)
	var error := WorldPersistence.validate(state.data) if state.ok else String(state.error)
	check(error.is_empty(),"Draw checkpoint "+error)
	if error.is_empty(): snapshots.append(JSON.parse_string(JSON.stringify(state.data,"",false,true)))

func round_trip(key: Key, save := false) -> void:
	var mount := shop.find_attachment(shop.bindings[key-KEY_0])
	var tool := mount.quick_draw_item()
	var id := tool.definition.object_id
	tap(key)
	if save: trigger(true)
	check(eq.holster.active() and eq.held_item()==null,"Reach before transfer "+id)
	if not eq.holster.active(): return
	await wait_ticks(16)
	var dock := eq.holster.dock_target(rig)
	var socket := eq.transfer_socket(rig)
	var miss := dock.origin.distance_to(socket.global_position)
	print("Reach ",id," key ",key-KEY_0," miss mm ",miss*1000.," cell ",eq.holster.cell)
	check(miss<.004 and mount.storage.contains(tool),"Contact precedes draw "+id)
	if save: snapshot()
	await wait_ticks(7)
	check(eq.held_item()==tool and tool.storage_owner==null and shop.hand_origin==mount.storage,"Transfer once "+id)
	if save:
		snapshot()
		trigger(false)
		trigger(true)
		check(world.get_node("InteractionUI").status.text=="Finish changing tools.","Reject premature trigger")
		trigger(false)
		var handle := tool.to_global(WorkshopEquipmentVisual.grip_center(tool))
		check(tool.visible and handle.distance_to(eq.transfer_socket(rig).global_position)<.004,"First person model follows carrying hand")
	await wait_ticks(35)
	check(not eq.holster.active() and eq.held_item()==tool,"Ready "+id)
	if save:
		check(gun.rounds.back().id==serial and rig.passive.weight==0.,"Passive rest yields while drawing and held fire conserves the round")
	tap(KEY_1)
	await wait_ticks(33)
	check(eq.held_item()==tool and eq.holster.active(),"Stow retains tool while returning "+id)
	await wait_ticks(27)
	check(not eq.holster.active() and not eq.held_item() and mount.storage.contains(tool),"Stow "+id)

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	world.enter_at_hall = true
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	await wait_ticks(15)
	var actor: OtisController = world.get_node("Otis")
	actor.locomotion.free()
	actor.locomotion = TestInput.new()
	actor.add_child(actor.locomotion)
	eq = actor.equipment
	shop = eq.workshop
	rig = eq.rig()
	var bench: WorkshopEquipmentBench = world.equipment_bench
	gun = bench.registry[WorkshopEquipmentBench.UNI]
	serial = gun.rounds.back().id
	check(shop.wear(bench.packed_belt,true).is_empty(),"Wear loaded belt")
	await wait_ticks(5)
	await round_trip(KEY_2)
	await round_trip(KEY_3)
	await round_trip(KEY_4)
	var deep: WorkshopWearable = bench.registry[WorkshopEquipmentBench.DEEP]
	check(eq.pick_up(deep).ok and shop.install(deep,0,0).is_empty(),"Mount left pouch")
	check(shop.assign(6,deep).is_empty() and shop.transfer(gun,deep.storage).is_empty(),"Move Uni-Bolt")
	await round_trip(KEY_6,true)
	tap(KEY_T)
	await wait_ticks(5)
	var screen: InventoryScreen = world.get_node("InteractionUI").inventory
	var panel := screen.belt_panel
	var point := Vector2(4+4.5*(panel.rail.size.x-8)/6.,34)
	check(screen.active and panel.can_rail_drop(point,{"item":deep}),"T accepts loaded pouch")
	panel.drop_on_rail(point,{"item":deep})
	await wait_ticks(4)
	tap(KEY_T)
	await wait_ticks(5)
	check(not screen.active and shop.belt.mounts[deep].x==4,"Rearrange to right")
	var hall: Node3D = world.get_node("EngineeringTestHall")
	var lab: Node3D = hall.get_node("MotionLab")
	print(lab.deploy())
	actor.global_transform = Transform3D(Basis.IDENTITY,hall.to_global(Vector3(-4.,.035,21.94)))
	actor.camera.rotation.x = -.82
	actor.velocity = Vector3.ZERO
	await wait_ticks(58)
	var feet := actor.global_position
	check(rig.passive.weight==1. and rig.passive.reason=="bench","Bench palm before moved draw")
	await round_trip(KEY_6)
	check(actor.global_position.distance_to(feet)<.002 and not actor.physical_grip.active,"Bench transfer leaves feet planted")
	actor.camera.rotation.x = 0.
	actor.global_position += Vector3.BACK*1.25
	await wait_ticks(25)
	var wrench := shop.find_attachment(shop.bindings[3])
	check(shop.rearrange(wrench,0,0).is_empty(),"Move wrench around left hip")
	await round_trip(KEY_3)
	check(shop.rearrange(wrench,5,0).is_empty(),"Move wrench around right hip")
	await round_trip(KEY_3)
	check(shop.rearrange(deep,0,180).is_empty(),"Reverse pocket while loaded")
	await round_trip(KEY_6)
	tap(KEY_6)
	await wait_ticks(8)
	tap(KEY_1)
	await wait_ticks(12)
	check(not eq.held_item() and not eq.holster.active() and deep.storage.contains(gun),"Reverse before draw")
	tap(KEY_6)
	await wait_ticks(9)
	tap(KEY_6)
	await wait_ticks(23)
	check(not eq.holster.active() and deep.storage.contains(gun),"Repeated binding reverses an uncommitted reach")
	tap(KEY_6)
	await wait_ticks(10)
	tap(KEY_T)
	await wait_ticks(3)
	check(screen.active and not eq.holster.active() and deep.storage.contains(gun),"Inventory cancels an uncommitted draw")
	tap(KEY_T)
	await wait_ticks(3)
	tap(KEY_6)
	await wait_ticks(23)
	trigger(true)
	tap(KEY_3)
	await wait_ticks(155)
	trigger(false)
	check(gun.rounds.back().id==serial,"Held fire never crosses the tool change")
	check(deep.storage.contains(gun) and eq.held_item()==bench.registry[WorkshopEquipmentBench.WRENCH],"Queued switch returns previous item")
	tap(KEY_1)
	await wait_ticks(60)
	tap(KEY_6)
	await wait_ticks(5)
	var wall := StaticBody3D.new()
	var block := CollisionShape3D.new()
	block.shape = BoxShape3D.new()
	block.shape.size = Vector3(.12,.04,.12)
	wall.add_child(block)
	world.add_child(wall)
	wall.add_collision_exception_with(actor)
	wall.global_position = eq.holster.dock_target(rig).origin+Vector3.UP*.09
	await wait_ticks(42)
	check(not eq.held_item() and deep.storage.contains(gun),"Blocked extraction")
	wall.queue_free()
	await wait_ticks(2)
	tap(KEY_6)
	await wait_ticks(24)
	check(eq.drop().ok and not eq.holster.active() and gun.state==InteractableObject.State.WORLD,"Drop after transfer")
	check(eq.pick_up(gun).ok and shop.transfer(gun,deep.storage).is_empty(),"Reset test article")
	tap(KEY_6)
	await wait_ticks(8)
	check(shop.detach(deep,false).is_empty(),"Remove pocket during draw")
	await wait_ticks(17)
	check(not eq.holster.active() and deep.storage.contains(gun) and gun.rounds.back().id==serial,"Detached pocket keeps the same rounds")
	world.queue_free()
	await process_frame
	for i in snapshots.size():
		world = preload("res://scenes/facility.tscn").instantiate()
		world.pending_world = snapshots[i]
		root.add_child(world)
		current_scene = world
		var issue: String = await world.world_restored
		check(issue.is_empty(),"Continue "+issue)
		if issue.is_empty():
			eq = world.get_node("Otis").equipment
			gun = world.equipment_bench.registry[WorkshopEquipmentBench.UNI]
			var pocket := eq.workshop.find_attachment(eq.workshop.bindings[6])
			check(not eq.holster.active() and gun.rounds.back().id==serial,"No stale motion or ammunition change")
			check((eq.held_item()==gun)==(i==1) and pocket.storage.contains(gun)==(i==0),"Single restored owner")
		world.queue_free()
		await process_frame
	print("B.7.4 transfer · %d checks, %d failures" % [checks,failures])
	quit(int(failures>0))
