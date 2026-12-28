extends SceneTree
## Standalone matched-load measurements. Use profile.py for a clean import,
## process per scenario, version checks, raw logs and percentile tables.
const WARMUP := 90
const TICKS := 240

# Physics signal to late-priority node includes fixture inputs and game callbacks.
# Wall intervals additionally include engine work, rendering and scheduling.
class Meter extends Node:
	var physics_start := 0
	var frame_start := 0
	var previous := 0
	var physics_us: Array[int] = []
	var process_us: Array[int] = []
	var frame_us: Array[int] = []
	var draws: Array[int] = []

	func frame() -> void:
		frame_start = Time.get_ticks_usec()
		if previous:
			frame_us.append(frame_start - previous)
		previous = frame_start
		if DisplayServer.get_name() != "headless":
			draws.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))

	func _physics_process(_delta: float) -> void:
		physics_us.append(Time.get_ticks_usec() - physics_start)

	func _process(_delta: float) -> void:
		process_us.append(Time.get_ticks_usec() - frame_start)

var world: Node3D
var carts: Array[Dictionary] = []
var stock: Array[RigidBody3D] = []
var observer: Camera3D
var toolbox: PhysicalContainer
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok:
		failed = true
		push_error(message)
	return ok

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0] not in ["empty", "hall", "one", "three", "loaded", "stock32", "stock128", "ui"]:
		push_error("Expected one RD-030X scenario")
		quit(1)
		return
	var scenario := args[0]
	world = preload("res://scenes/facility.tscn").instantiate()
	world.chassis_seed = 42
	world.load_approved_layout = scenario != "empty"
	world.enter_at_hall = scenario != "ui"
	root.add_child(world)
	current_scene = world
	for tick in 120:
		await physics_frame
		if world.world_ready:
			break
	if check(world.world_ready and Engine.physics_ticks_per_second == 60, "Facility readiness or physics rate"):
		await setup(scenario)
	if not failed:
		for tick in WARMUP:
			await physics_frame
		await measure(scenario)
	# The probe also runs outside an archived parent project. Resolve
	# its own companion, after every timed sample and physical assertion.
	await preload("retire.gd").unload(self, world)
	quit(int(failed))

func setup(scenario: String) -> void:
	FacilityLighting.apply(world, "shift")
	if scenario == "ui":
		var actor := world.get_node("Otis") as OtisController
		actor.global_position = Vector3(0, 0.01, -4.1)
		actor.camera.look_at(world.get_node("Terminal").global_position)
		return
	var hall: Node3D = world.get_node("EngineeringTestHall")
	observer = Camera3D.new()
	hall.add_child(observer)
	observer.position = Vector3(0, 3.6, 14)
	observer.fov = 68
	observer.look_at(hall.to_global(Vector3(0, 0.35, 8)))
	observer.make_current()
	var supply: ScrapSupply = world.scrap_supply
	var count: int = {"one":1, "three":3, "loaded":1}.get(scenario, 0)
	for i in count:
		var rig := VehicleReference.build(supply)
		if not check(rig.ok, "Reference cart: " + rig.error):
			return
		var body: RigidBody3D = world.fastening.physics_root(rig.cluster)
		if not check(world.fastening.connected_members(body).size() == 13, "Missing bolted members"):
			return
		carts.append(rig)
		for tick in 12:
			await physics_frame
	if scenario == "loaded":
		toolbox = WorldEntities.resolve(world, "RD017-TOOLS") as PhysicalContainer
		if not check(toolbox != null and toolbox.storage.contains(WorldEntities.resolve(world, "RD017-SHIMS")), "Missing loaded box"):
			return
		toolbox.global_transform = carts[0].plates.back().global_transform.translated_local(Vector3.UP * 0.108)
		toolbox.linear_velocity = Vector3.ZERO
		toolbox.angular_velocity = Vector3.ZERO
		world.fastening.sync_body_transform(toolbox)
	if scenario.begins_with("stock"):
		var block: Dictionary
		for entry in supply.catalog:
			if entry.recipe == "solid_block_130mm":
				block = entry
		if not check(not block.is_empty(), "Missing block recipe"):
			return
		for i in int(scenario.trim_prefix("stock")):
			var site := Vector3(-1.875 + 0.25 * (i % 16), 0.16, 8.5 + 0.25 * floori(i / 16.0))
			stock.append(supply.create_article(block, supply.next_id, Transform3D(Basis.IDENTITY, hall.to_global(site))))

func command(scenario: String, tick: int) -> void:
	for rig in carts:
		var throttle := minf(0.65, (tick + 1.0) / 50.0)
		world.vehicle_drive.command(rig.cluster, Vector2(0, throttle) if tick < 170 else Vector2.ZERO, 0, tick >= 170)
	if tick % 120 == 0:
		for block in stock:
			block.apply_central_impulse(Vector3.UP * block.mass * 2.0)
	if scenario == "ui":
		var ui := world.get_node("InteractionUI")
		match tick % 60:
			0: check(ui.inventory.show_inventory(ui.hud), "Inventory did not open")
			15: ui.inventory.hide_inventory()
			30: check(world.terminal_session.enter(), "Terminal did not open")
			45: world.terminal_session.leave()

func snapshot() -> Dictionary:
	var bytes := OS.get_static_memory_usage()
	var asleep := 0
	var frozen := 0
	var bodies := world.find_children("*", "RigidBody3D", true, false)
	for body in bodies:
		if body.freeze:
			frozen += 1
		elif body.sleeping:
			asleep += 1
	var batches := world.find_children("*", "MultiMeshInstance3D", true, false)
	var copies := 0
	for batch in batches:
		if batch.multimesh:
			copies += batch.multimesh.instance_count
	var meshes := {}
	var overrides := {}
	var instances := world.find_children("*", "MeshInstance3D", true, false)
	for item in instances:
		if item.mesh:
			meshes[item.mesh] = true
		if item.material_override:
			overrides[item.material_override] = true
	return {
		"bodies":bodies.size(), "frozen":frozen, "sleeping":asleep, "awake":bodies.size()-frozen-asleep,
		"batches":batches.size(), "batched_instances":copies,
		"mesh_instances":instances.size(), "distinct_meshes":meshes.size(), "distinct_overrides":overrides.size(),
		"nodes":get_node_count(), "resources":int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"static_bytes":bytes
	}

func measure(scenario: String) -> void:
	var meter := Meter.new()
	meter.process_priority = 100000
	meter.process_physics_priority = 100000
	var starts: Array[Vector3] = []
	for rig in carts:
		starts.append(rig.cluster.global_position)
	var awake_stock := {}
	var initial := snapshot()
	world.add_child(meter)
	process_frame.connect(meter.frame)
	var wall_us: Array[int] = []
	var start := Time.get_ticks_usec()
	for tick in TICKS:
		meter.physics_start = Time.get_ticks_usec()
		command(scenario, tick)
		await physics_frame
		if not stock.is_empty() and tick % 15 == 0:
			var awake := 0
			for block in stock:
				if not block.sleeping and not block.freeze:
					awake += 1
			awake_stock[tick + 1] = awake
		wall_us.append(Time.get_ticks_usec() - meter.physics_start)
	var elapsed := Time.get_ticks_usec() - start
	process_frame.disconnect(meter.frame)
	check(meter.physics_us.size() == TICKS and meter.frame_us.size() == TICKS-1 and meter.process_us.size() == TICKS, "Use --fixed-fps 60")
	if observer:
		check(root.get_camera_3d() == observer, "Hall observer lost camera")
	if not stock.is_empty():
		check(awake_stock.values().max() == stock.size(), "Impulse did not wake all stock")
	var travel: Array[float] = []
	for i in carts.size():
		travel.append(carts[i].cluster.global_position.distance_to(starts[i]))
		check(travel[i] > 0.7, "Cart did not drive")
	if toolbox:
		var deck: Node3D = carts[0].plates.back()
		var at := deck.to_local(toolbox.global_position)
		check(absf(at.x) < 0.12 and absf(at.z) < 0.12 and at.y > 0.06 and at.y < 0.16, "Box left deck")
	if scenario == "ui":
		check(world.get_node("Otis").controls_enabled, "Otis did not regain input")
	for block in stock:
		check(is_instance_valid(block) and not block.freeze and block.global_position.y > 0.0, "Missing loose block")
	print("RD030X ", JSON.stringify({
		"scenario":scenario, "ticks":TICKS, "warmup":WARMUP, "wall_us":elapsed, "hz":Engine.physics_ticks_per_second,
		"physics":root.find_world_3d().direct_space_state.get_class(), "display":DisplayServer.get_name(),
		"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(), "device":RenderingServer.get_video_adapter_name(),
		"viewport":str(root.size), "lighting":world.get_meta("lighting_mode"),
		"start":initial, "end":snapshot(), "travel_m":travel, "stock":stock.size(),
		"tick_us":wall_us, "frame_us":meter.frame_us, "physics_us":meter.physics_us,
		"process_us":meter.process_us, "awake_stock":awake_stock, "draws":meter.draws
	}))
