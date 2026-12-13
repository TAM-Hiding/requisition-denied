extends SceneTree

class InputDriver extends OtisLocomotion:
	func input_active() -> bool:
		return actor.controls_enabled

var cues: Array[Dictionary] = []
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func count(cue: StringName, source: Node3D) -> int:
	return cues.filter(func(entry: Dictionary) -> bool: return entry.cue == cue and entry.source == source).size()

func heard_at(cue: StringName, point: Vector3) -> bool:
	return cues.any(func(entry: Dictionary) -> bool: return entry.cue == cue and Vector3(entry.point).distance_to(point) < 0.001)

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	var actor: OtisController = facility.get_node("Otis")
	if DisplayServer.get_name() == "headless":
		actor.remove_child(actor.locomotion)
		actor.locomotion.free()
		actor.locomotion = InputDriver.new()
		actor.add_child(actor.locomotion)
	var mixer: FacilitySound = facility.get_node("FacilityAudio")
	mixer.cue_started.connect(func(cue: StringName, source: Node3D, voice: AudioStreamPlayer3D):
		cues.append({"cue": cue, "source": source, "point": voice.global_position}))
	await frames(20)
	var wk := actor.equipment.workshop
	var belt: WorkshopWearable = facility.equipment_bench.packed_belt
	check(not wk.wear(belt).is_empty() and count(&"belt", actor) == 0, "A rejected belt transfer is silent")
	var pickup_point := belt.global_position
	check(actor.equipment.pick_up(belt).ok and count(&"pickup", actor) == 1, "A world pickup emits one handling sound")
	check(wk.wear(belt).is_empty() and count(&"belt", actor) == 1, "Securing the belt emits its attachment")
	check(wk.choose(2).is_empty() and count(&"dock_out", actor) == 1, "The thigh socket releases the Uni-Bolt")
	check(wk.choose(3).is_empty() and count(&"dock_in", actor) == 1 and count(&"tool_draw", actor) == 1, "Tool switching sounds both successful transfers")
	check(wk.choose(1).is_empty() and count(&"tool_stow", actor) == 1, "The wrench returns to worn storage")
	var rig := actor.equipment.rig()
	var holster := wk.find_attachment(WorkshopEquipmentBench.WRENCH_HOLSTER)
	var at_holster := rig.worn_anchor(holster).global_position
	check(heard_at(&"pickup", pickup_point) and heard_at(&"belt", rig.belt_visual.global_position),
		"Pickup and belt attachment originate at the original world item and worn belt")
	check(heard_at(&"dock_in", rig.thigh_visual.global_position) and heard_at(&"dock_out", rig.thigh_visual.global_position)
		and rig.thigh_visual.global_position.distance_to(actor.global_position) > 0.35,
		"Both dock sounds originate at the animated right thigh")
	check(heard_at(&"tool_draw", at_holster) and heard_at(&"tool_stow", at_holster)
		and at_holster.distance_to(rig.thigh_visual.global_position) > 0.2,
		"Wrench storage sounds originate at the equipped belt holster")
	var bench: WorkshopEquipmentBench = facility.equipment_bench
	var box: PhysicalContainer = bench.search_fixtures[1]
	var ui = facility.get_node("InteractionUI")
	var search: ContainerSearch = ui.container_search
	var refused := search.enter(box, ui.hud)
	check(not refused.is_empty() and count(&"latch", box) == 0, "An out-of-reach case stays silent")
	actor.global_position = bench.global_position + Vector3(0, 0.06, 1.8)
	actor.camera.look_at(box.global_position)
	check(search.enter(box, ui.hud).is_empty() and count(&"latch", box) == 1,
		"The case latch sounds at its actual world location on a successful search")
	search.leave()
	var hall: Node3D = facility.get_node("EngineeringTestHall")
	actor.global_position = hall.to_global(Vector3(0,0.04,6))
	actor.velocity = Vector3.ZERO
	await frames(8)
	Input.action_press("move_back")
	await frames(80)
	Input.action_release("move_back")
	check(count(&"step_concrete", actor) >= 1, "Crossing the hall floor generates concrete footfalls")
	await frames(20)
	var steps := count(&"step_concrete", actor)
	await frames(35)
	check(steps == count(&"step_concrete", actor), "Idle support cannot repeat footsteps")
	var move := actor.locomotion
	check(move.request_posture(OtisLocomotion.Posture.CROUCHING) and count(&"servo", actor) > 0, "A posture change articulates the chassis")
	move.request_posture(OtisLocomotion.Posture.STANDING)
	var before_land := count(&"land", actor)
	check(move.request_jump() and count(&"jump", actor) == 1, "An accepted jump produces mechanical takeoff")
	await frames(90)
	check(count(&"land", actor) > before_land, "Actual floor impact produces a landing")
	var wrench: InteractableObject = facility.get_node("Wrench")
	wrench.global_position = actor.global_position + Vector3(1.0, 1.2, 0)
	wrench.linear_velocity = Vector3.DOWN
	wrench.sleeping = false
	await frames(90)
	check(count(&"impact_concrete", wrench) == 1, "A loose wrench dropped onto the real hall slab makes one metal/concrete impact")
	await frames(80)
	check(count(&"impact_concrete", wrench) == 1, "Continuous resting contact stays silent")
	wrench.global_position = Vector3(-1.3, 1.2, 2.8)
	wrench.linear_velocity = Vector3.DOWN
	wrench.sleeping = false
	await frames(90)
	check(count(&"impact_steel", wrench) == 1, "The same wrench on a chamber plate uses a steel impact")
	var supply: ScrapSupply = facility.scrap_supply
	var casting := supply.create_article(supply.catalog.back(), supply.next_id,
		Transform3D(Basis.IDENTITY, hall.to_global(Vector3(2, 1.4, 8))))
	await frames(90)
	check(count(&"impact_stock", casting) == 1, "A dropped five-tonne casting produces a bounded industrial impact")
	check(PhysicalContactSound.impact_cue(&"steel", &"plastic", 0.2) == &"impact_plastic"
		and PhysicalContactSound.impact_cue(&"fabric", &"steel", 0.4) == &"impact_fabric"
		and PhysicalContactSound.impact_cue(&"container", &"concrete", 2) == &"impact_container",
		"Plastic, soft equipment and lightweight cases use their own responses")
	check(PhysicalContactSound.impact_cue(&"stock", &"steel", 55.0) == &"impact_stock"
		and PhysicalContactSound.impact_cue(&"stock", &"steel", 0.1) == &"impact_steel"
		and PhysicalContactSound.intensity(2, 0.1) < PhysicalContactSound.intensity(2, 45)
		and PhysicalContactSound.intensity(200, 5000) == 1,
		"Mass affects structural resonance and bounded impact strength")
	facility.queue_free()
	await process_frame
	print("Equipment, movement and physical audio: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
