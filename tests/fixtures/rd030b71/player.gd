extends "res://tests/fixtures/rd030b7/climb.gd"
## Real viewport events. No arm jogs or synthetic motion.
func send(code: Key, down := true, ctrl := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	event.ctrl_pressed = ctrl
	root.push_input(event)

func tap(code: Key) -> void:
	send(code)
	send(code,false)

func hold() -> void:
	var start := Time.get_ticks_usec()
	send(KEY_G)
	while Time.get_ticks_usec()-start < 210000: await physics_frame
	send(KEY_G,false)
	await physics_frame

func run() -> void:
	world = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 12: await physics_frame
	var frame := Frame.new()
	var kit := frame.order(world.scrap_supply)
	check(kit.ok,"Stock K")
	if kit.ok: await physical(frame,kit)
	world.queue_free()
	await process_frame
	print("Player controls · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

func physical(frame: Frame,kit: Dictionary) -> void:
	var machine: Dictionary = world.machines.describe(kit.parts[0])
	var pilot: OemPilot = world.optics.pilot
	var actor: OtisController = world.get_node("Otis")
	var original := actor.equipment.held_item()
	check(world.robotics.act(machine.cluster,&"pilot_machine").is_empty(),"Pilot via ordinary action")
	for i in 65: await physics_frame
	check(not pilot.engineering and world.optics.camera_relative,"Player defaults")
	tap(KEY_T)
	var screen: InventoryScreen = world.get_node("InteractionUI").inventory
	check(pilot.loadout.visible and screen.active and screen.construct_pilot==pilot and screen.grid.get_child_count()==0,"T opens empty robot inventory")
	check(not screen.belt_panel.visible and not screen.bag.active and not screen._preview_column.visible,"No Otis equipment or silhouette")
	tap(KEY_ESCAPE)
	check(not screen.active and pilot.control==machine.cluster,"Escape closes inventory first")
	tap(KEY_T)
	tap(KEY_1)
	tap(KEY_0)
	tap(KEY_T)
	check(not pilot.loadout.visible and pilot.control==machine.cluster and actor.equipment.held_item()==original and not actor.controls_enabled,"No hotbar leak")
	var arm := pilot.arm
	tap(KEY_G)
	await physics_frame
	check(not pilot.held and pilot._pending_g<0,"Short press does not close empty jaw")
	tap(KEY_J)
	check(arm.get_meta(&"oem_rig").targets.is_empty(),"No accidental jog")
	await hold()
	var portal: RigidBody3D = kit.parts[8].assembly_root()
	check(pilot.held==portal,"Hold G left "+pilot.status)
	tap(KEY_TAB)
	await hold()
	check(pilot.held==portal and pilot.grips[arm].held==portal,"Independent hold "+pilot.status)
	tap(KEY_C)
	var baseline := sole_height(frame)
	var peak := 0.
	send(KEY_SPACE)
	for i in 72:
		await physics_frame
		peak = maxf(peak,sole_height(frame)-baseline)
	send(KEY_SPACE,false)
	for i in 78: await physics_frame
	print("Player support clearance ",peak," m, ",pilot.readout())
	check(peak>.025 and sole_height(frame)-baseline<.015,"Space transfers weight then lowers")
	tap(KEY_G)
	check(not pilot.held and pilot.grips[arm].held==portal,"Only selected release")
	send(KEY_G,true,true)
	send(KEY_G,false,true)
	check(not pilot.grips[arm].held,"Explicit clear all")
	tap(KEY_ESCAPE)
	check(actor.controls_enabled and not pilot.control and pilot.grips.is_empty(),"Return cleanly")
