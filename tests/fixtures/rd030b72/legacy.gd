extends "res://tests/fixtures/rd030b71/carrier.gd"
## Unmodified JSON capture from 8fb6db72 after carrier.gd's stowed drive.
## Only the test wrapper adds the four lookup keys outside the data.

func run() -> void:
	var raw := Marshalls.base64_to_raw(FileAccess.get_file_as_string("res://tests/fixtures/rd030b72/parent.b64").strip_edges())
	var record: Dictionary = JSON.parse_string(raw.decompress_dynamic(16000000,FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
	dock_id = record.dock
	rack_id = record.rack
	tool_id = record.gun
	recovered_id = int(record.serial)
	saved = record.data
	await restore()
	if not next_save.is_empty(): await resume_equipped()
	print("B.7.2 compatibility · %d checks · %d failures" % [checks,failures])
	quit(int(failures>0))

var next_save := {}
var count := 0
var condition := ""

func access(fresh: Node,dock: PhysicalContainer,tool: FasteningTool) -> void:
	var machine: Dictionary = fresh.machines.describe(dock)
	var arm: VehicleModule = machine.roles.arm[0]
	var rig: Dictionary = arm.get_meta(&"oem_rig")
	check(arm.fastened and rig.joints.size()==3,"Legacy cartridge and original links")
	for link in rig.joints:
		var key := WorldEntities.id_for(link)
		check(saved.entities.records.has(key) and WorldEntities.resolve(fresh,key)==link,"Original link "+key)
	for i in 45: await physics_frame
	check(fresh.robotics.act(machine.cluster,&"pilot_machine").is_empty(),"Resume legacy carrier")
	for i in 8: await physics_frame
	var pilot: OemPilot = fresh.optics.pilot
	var cell: MachineComponent = machine.batteries[0]
	var charge := cell.charge_wh
	cell.charge_wh = 9.0/3600./Engine.physics_ticks_per_second
	tap(KEY_2)
	check(not pilot.loadout.working(pilot.arm) and not pilot.held and dock.storage.contains(tool),"Standby without motor budget preserves socket")
	cell.charge_wh = charge
	tap(KEY_2)
	check(pilot.loadout.working(pilot.arm) and dock.storage.contains(tool),"Reach precedes transfer")
	await complete_reach(pilot,tool,dock)
	for i in 6: await physics_frame
	print("Legacy draw ",pilot.readout())
	check(pilot.equipped==tool and dock.storage.items().is_empty(),"Draw from restored socket")
	if pilot.equipped!=tool: return
	tool.configure_removal("Toggle",5.)
	tap(KEY_R)
	tap(KEY_V)
	for i in 5: await physics_frame
	check(tool.removing and tool.grade_index==1,"Mode and grade input")
	tap(KEY_1)
	await complete_reach(pilot,tool,dock)
	check(dock.storage.contains(tool) and not pilot.held,"Stow in migrated socket")
	tap(KEY_2)
	await complete_reach(pilot,tool,dock)
	check(pilot.equipped==tool and tool.removing and tool.grade_index==1,"Draw preserves state")
	var snapshot := WorldPersistence.capture(fresh)
	var issue := WorldPersistence.validate(snapshot.data) if snapshot.ok else String(snapshot.error)
	check(issue.is_empty(),"Capture equipped "+issue)
	if not issue.is_empty(): return
	count = tool.recovered.size()
	condition = tool.definition.condition
	mouse(MOUSE_BUTTON_LEFT,true)
	tap(KEY_ESCAPE)
	check(not pilot.control and not tool.has_meta(&"equipped_arm") and not tool.freeze,"Exit releases physical gun")
	next_save = snapshot.data

func resume_equipped() -> void:
	var restored := preload("res://scenes/facility.tscn").instantiate()
	restored.pending_world = JSON.parse_string(JSON.stringify(next_save,"",false,true))
	root.add_child(restored)
	current_scene = restored
	var issue: String = await restored.world_restored
	check(issue.is_empty(),"Continue equipped "+issue)
	if issue.is_empty():
		var loose := WorldEntities.resolve(restored,tool_id) as FasteningTool
		var socket := WorldEntities.resolve(restored,dock_id) as PhysicalContainer
		check(is_instance_valid(loose) and loose.state==InteractableObject.State.WORLD and not loose.storage_owner and not loose.freeze and socket.storage.items().is_empty(),"One loose gun")
		check(not restored.optics.active() and not loose.has_meta(&"equipped_arm"),"No stale pilot")
		check(loose.definition.condition==condition and loose.removing and loose.grade_index==1,"Condition, mode and grade")
		check(loose.recovered.size()==count and loose.recovered.any(func(b): return b.id==recovered_id),"Recovered serial")
	restored.queue_free()
	await process_frame

func complete_reach(pilot: OemPilot,tool: FasteningTool,dock: PhysicalContainer) -> void:
	var began := Engine.get_physics_frames()
	var previous := dock.storage.contains(tool)
	var changes := 0
	var unique := true
	for i in 155:
		if not pilot.loadout.working(pilot.arm): break
		await physics_frame
		var stored := dock.storage.contains(tool)
		unique = unique and stored != (pilot.equipped==tool)
		if stored!=previous:
			changes += 1
			previous = stored
	print("Socket ready ticks ",Engine.get_physics_frames()-began)
	check(unique and changes==1 and not pilot.loadout.working(pilot.arm),"Single transfer at the reachable socket")
