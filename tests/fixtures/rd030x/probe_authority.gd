extends SceneTree
## The SceneTree group can contain a second Facility, even in the same physics space.
const FACILITY := preload("res://scenes/facility.tscn")
const RETIRE := preload("res://tests/fixtures/rd030x/retire.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)
	return ok

func run() -> void:
	for separate in [true, false]:
		await exercise(separate)
		check(get_node_count() == 1, "All probe owners and viewports retired")
	print("RD-030X probe authority · %d checks · %d failures" % [checks, failures])
	quit(int(failures > 0))

func exercise(separate: bool) -> void:
	var first := FACILITY.instantiate() as Node3D
	root.add_child(first)
	current_scene = first
	var viewport := SubViewport.new()
	viewport.own_world_3d = separate
	root.add_child(viewport)
	var second := FACILITY.instantiate() as Node3D
	if not separate:
		second.position.x = 120.0
	viewport.add_child(second)
	for tick in 12:
		await physics_frame
	print("Two Facilities · separate World3D = ", separate)
	check((first.get_world_3d() != second.get_world_3d()) == separate, "Intended physics isolation")
	check(first.world_ready and second.world_ready, "Both Facilities initialized")
	var foreign: ObservationProbe = second.scrap_supply.dispense_probe()
	var panel: ScrapPanel = first.scrap_session.scrap_panel
	var ui := first.get_node("InteractionUI")
	var pilot: ProbeRemote = ui.probe_remote
	var actor: OtisController = first.get_node("Otis")
	var owner: ProbeRemote = second.get_node("InteractionUI").probe_remote
	var requests: Array[int] = []
	panel.pilot_requested.connect(func(item: ObservationProbe) -> void: requests.append(item.get_instance_id()))
	if check(foreign != null, "Second Facility dispenses OP/01"):
		panel.list_deployed_probes()
		check(panel.probe_links.item_count == 0, "Foreign OP/01 absent from empty local catalogue")
		panel.show_vehicle_catalog(false)
		var actions: Array = ui.available_actions(foreign)
		check(not &"remote_pilot" in actions and not &"probe_nest" in actions, "Foreign context actions unavailable")
		check(not pilot.start(foreign), "Direct pilot bypass denied")
		check(foreign.mode == "idle" and actor.controls_enabled and pilot.camera == null,
			"Denied request changes neither chassis nor controls")
		if pilot.active(): pilot.finish()
	var local: ObservationProbe = first.scrap_supply.dispense_probe()
	if check(local != null and foreign != null, "Both Facilities can deliver probes"):
		check(local.definition.object_id == foreign.definition.object_id, "Same serial exists in both worlds")
		panel.list_deployed_probes()
		var links := panel.probe_links
		check(links.item_count == 1 and links.get_item_metadata(0).get_ref() == local, "Only local serial listed")
		check(&"remote_pilot" in ui.available_actions(local), "Local context pilot available")
		# Keep the weak reference and Facility ancestry valid but change the physics space.
		var island := SubViewport.new()
		island.own_world_3d = true
		first.add_child(island)
		local.reparent(island)
		check(local.get_world_3d() != actor.get_world_3d() and first.is_ancestor_of(local), "Private staging space")
		panel.link_probe(0)
		check(requests.is_empty() and not pilot.start(local), "Stale link and direct cross-space start denied")
		if pilot.active(): pilot.finish()
		local.reparent(first)
		island.queue_free()
		panel.list_deployed_probes()
		panel.link_probe(0)
		check(requests == [local.get_instance_id()], "Revalidated local catalogue selection")
		check(owner.start(foreign), "Second owner retains local control")
		check(not pilot.start(foreign), "Cannot take over another session's active probe")
		if pilot.active(): pilot.finish()
		check(pilot.start(local), "First owner can pilot its own matching serial")
		var event := InputEventKey.new()
		event.physical_keycode = KEY_W
		event.pressed = true
		pilot.route(event)
		pilot.tick()
		check(not local.command.is_zero_approx() and foreign.command.is_zero_approx(), "Commands stay local")
	await RETIRE.unload(self, viewport)
	check(not owner.active() and owner.probe == null and owner.camera == null, "Exiting world releases pilot")
	if is_instance_valid(local):
		check(pilot.active() and pilot.probe == local and not actor.controls_enabled, "Surviving pilot unaffected")
		local.queue_free()
		await process_frame
		check(not pilot.active() and pilot.probe == null and pilot.camera == null and actor.controls_enabled
			and not actor.probe_piloting and actor.camera.is_current(), "Local probe removal restores Otis")
	await RETIRE.unload(self, first)
