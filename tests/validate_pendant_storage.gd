extends SceneTree
## Three independent engine processes share one disposable checkpoint file.
## The first saves a connected pendant; the next saves it clipped to the belt.
class TestInput extends OtisLocomotion:
	func input_active() -> bool:
		return actor.controls_enabled

var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)
	return ok

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func tap(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		var path := "user://pendant-validation-%d.json" % OS.get_process_id()
		for phase: String in ["connected", "stowed", "restored"]:
			var output := []
			var code := OS.execute(OS.get_executable_path(), ["--headless", "--fixed-fps", "60", "--path", ProjectSettings.globalize_path("res://"),
				"--script", "res://tests/validate_pendant_storage.gd", "--", phase, path], output, true)
			print(String(output[0]).strip_edges())
			if not check(code == 0, "Pendant checkpoint phase " + phase):
				break
		for suffix in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
		print("Pendant cold restart: %d checks, %d failures" % [checks, failures])
		quit(1 if failures else 0)
		return
	var phase := args[0]
	var path := args[1]
	var f := preload("res://scenes/facility.tscn").instantiate()
	f.world_save_path = path
	f.enter_at_hall = true
	if phase != "connected":
		var candidate := WorldPersistence.load_candidate(path)
		if not check(candidate.ok, "Cold process reads previous world"):
			quit(1)
			return
		f.pending_world = candidate.data
	root.add_child(f)
	current_scene = f
	await frames(18)
	var actor: OtisController = f.get_node("Otis")
	var old := actor.locomotion
	actor.remove_child(old)
	old.free()
	actor.locomotion = TestInput.new()
	actor.add_child(actor.locomotion)
	var ui = f.get_node("InteractionUI")
	var remote: CraneRemote = f.crane_remote
	var fan: PlantSwitch = f.plant[&"extractor"]
	var rotor: ExtractorContact = fan.moving_part.get_parent().get_node("ExtractorContact")
	var eq := actor.equipment
	var wk := eq.workshop
	var deep: WorkshopWearable = f.equipment_bench.registry[WorkshopEquipmentBench.DEEP]
	if phase == "connected":
		check(eq.pick_up(deep).ok and eq.stow().ok and not eq.equip_first().ok and not eq.equip_item(deep).ok,
			"A general pouch can be carried and stored without becoming an active tool")
		check(eq.carry_item(deep).ok and eq.held_item() == deep and eq.drop().ok, "Explicit carry and drop keep the same pouch")
		check(wk.wear(f.equipment_bench.packed_belt,true).is_empty() and eq.pick_up(deep).ok and wk.install(deep,0,0).is_empty(),"Mount the pendant pouch")
		check(wk.assign(7,deep).is_empty() and eq.pick_up(remote).ok, "Assign the physical pouch and take the pendant")
		check(not wk.store_in(remote,wk.thigh_socket).is_empty() and not wk.store_in(remote,wk.find_attachment(WorkshopEquipmentBench.WRENCH_HOLSTER)).is_empty(),
			"Dedicated holsters retain their tool-specific fit")
		check(wk.store_in(remote,deep).is_empty(), "The physical pendant packs into the utility pouch")
		tap(KEY_7)
		await frames(60)
		tap(KEY_V)
		check(eq.held_item() == remote and wk.hand_origin == deep.storage and ui.crane_control.active(),"Draw and connect through actual input")
		fan.toggle_machine()
		check(WorldPersistence.save(f,path).ok,"Save an equipped connected pendant and commanded extractor")
	elif phase == "stowed":
		check(f.world_ready and remote == WorldEntities.resolve(f,"RD-OC01-REMOTE") and eq.held_item() == remote and wk.hand_origin == deep.storage,
			"A fresh Facility resolves the original pair and return pocket")
		check(not ui.crane_control.active() and wk.bindings.get(7) == deep.definition.object_id,"Binding survives with no live crane command")
		check(fan.commanded and fan.speed == 1 and rotor.blades.collision_layer == 0, "The resumed running fan uses its swept contact region")
		tap(KEY_V)
		var event := InputEventKey.new()
		event.physical_keycode = KEY_RIGHT
		event.pressed = true
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await frames(12)
		var speed: float = absf(remote.crane.trolley.velocity)
		tap(KEY_7)
		check(speed > 0.01 and not ui.crane_control.active() and is_zero_approx(remote.crane._trolley_demand) and absf(remote.crane.trolley.velocity) > 0.01,
			"The assigned key releases input immediately while crane motion brakes naturally")
		await frames(60)
		check(eq.held_item() == null and deep.storage.contains(remote) and remote.storage_owner == deep.storage, "Connected hotkey stows in the configured pouch")
		fan.toggle_machine()
		check(WorldPersistence.save(f,path).ok,"Save the belt-stored pendant and stopped extractor command")
	else:
		check(not fan.commanded and fan.speed == 0 and rotor.blades.collision_layer == 1,"The off command restores a solid stopped rotor")
		check(f.world_ready and deep.storage.contains(remote) and eq.held_item() == null and not ui.crane_control.active(),"Second cold restart restores clip ownership")
		tap(KEY_7)
		await frames(60)
		check(eq.held_item() == remote and remote.crane == f.overhead_crane and wk.hand_origin == deep.storage,"Configured hotkey draws the same paired device")
	f.queue_free()
	await process_frame
	print("Pendant %s: %d checks, %d failures" % [phase,checks,failures])
	quit(1 if failures else 0)
