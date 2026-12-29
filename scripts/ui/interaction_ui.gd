extends CanvasLayer
var probe_remote := ProbeRemote.new()
var link_strip: Control
var service := InteractionService.new()
var assembly_view := preload("res://scripts/ui/fabrication_inspector.gd").new()
var inspector_interval := 0.0
var inspector_text := ""
var crane_control := CraneRemoteControls.new()
var strap_mode := StrapMode.new()
var inventory: InventoryScreen
var container_search: ContainerSearch
var layout_editor: LayoutEditor
var wrench_meter := WrenchMeter.new()
var turning: ServiceFastener
var comms := Label.new()
var comms_time := 0.0
var hud: Control
var target: InteractableObject
var operator_menu: PanelContainer
var operator_menu_message: Label
var menu_target: InteractableObject
var target_distance: float = 0.0
var debug_visible: bool = false
var menu_open: bool = false
var prompt: Label
var help: Label
var debug_label: Label
var crosshair: Control
var tool_readout: Label
var equipment_readout: EquipmentDiagnostics
var mounted := preload("res://scripts/ui/mounted_inventory.gd").new()
var location_readout: Label
var panel: PanelContainer
var menu_items: VBoxContainer
var title: Label
var information: Label
var status: Label
var feedback_time: float = 0.0
var e_pending: bool = false
var e_options := false
var e_elapsed: float = 0.0
var e_consumed: bool = false
var menu_actions: Array[StringName] = []
@onready var otis: OtisController = get_parent().get_node("Otis")

var application_focused := true
var _mouse_mode_before_focus_loss := Input.MOUSE_MODE_VISIBLE

func _ready() -> void:
	probe_remote.actor = otis
	add_child(assembly_view)
	otis.equipment.presentation.hammer_contact.connect(apply_hammer_contact)
	otis.locomotion.feedback.connect(show_feedback)
	inventory = InventoryScreen.new()
	inventory.actor = get_parent().get_node("Otis")
	add_child(inventory)
	container_search = ContainerSearch.new()
	container_search.actor = otis
	inventory.add_child(container_search)
	inventory.search_requested.connect(open_container_search)
	inventory.opening.connect(cancel_hold)
	inventory.opening.connect(crane_control.disconnect_remote)
	inventory.opening.connect(strap_mode.leave)
	otis.equipment.changed.connect(crane_control.check_ownership.bind(otis))
	layout_editor = LayoutEditor.new()
	layout_editor.name = "LayoutEditor"
	var hall: Node3D = get_parent().get_node("EngineeringTestHall")
	layout_editor.configure(hall, otis)
	add_child(layout_editor)
	strap_mode.configure(otis, hall)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	layout_editor.active_changed.connect(func(enabled: bool) -> void:
		hud.visible = not enabled
		if enabled:
			crane_control.disconnect_remote()
			strap_mode.leave())
	var heading := Label.new()
	heading.text = "REQUISITION DENIED   /   DEVELOPMENT"
	heading.position = Vector2(24, 18)
	hud.add_child(heading)
	help = Label.new()
	help.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	help.offset_left = 24
	help.offset_right = -24
	help.offset_top = -74
	help.offset_bottom = -12
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	help.add_theme_font_size_override("font_size", 13)
	hud.add_child(help)
	equipment_readout = EquipmentDiagnostics.new()
	equipment_readout.workshop = otis.equipment.workshop
	equipment_readout.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	equipment_readout.offset_left = 18
	equipment_readout.offset_right = -18
	equipment_readout.offset_top = -109
	equipment_readout.offset_bottom = -82
	hud.add_child(equipment_readout)
	mounted.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	mounted.offset_left = 18
	mounted.offset_right = -18
	mounted.offset_top = -109
	mounted.offset_bottom = -82
	hud.add_child(mounted)
	otis.equipment.changed.connect(update_equipment_readout)
	update_equipment_readout()
	location_readout = InventoryScreen.label("", 12)
	location_readout.add_theme_color_override("font_color", EquipmentDiagnostics.READY)
	location_readout.add_theme_constant_override("outline_size", 4)
	location_readout.add_theme_color_override("font_outline_color", Color("#172024"))
	location_readout.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	location_readout.position += Vector2(24, -144)
	hud.add_child(location_readout)
	hud.add_child(comms)
	comms.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	comms.offset_left = -320
	comms.offset_right = 320
	comms.offset_top = -115
	comms.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	comms.add_theme_color_override("font_color", Color("#ade7e4"))
	comms.add_theme_constant_override("outline_size", 5)
	comms.mouse_filter = Control.MOUSE_FILTER_IGNORE
	comms.hide()
	hud.add_child(wrench_meter)
	wrench_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrench_meter.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	wrench_meter.position += Vector2(-WrenchMeter.WIDTH * 0.5, 70)
	wrench_meter.hide()
	crosshair = Control.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.position -= Vector2(8, 8)
	crosshair.size = Vector2(16, 16)
	crosshair.draw.connect(func() -> void:
		crosshair.draw_circle(crosshair.size * 0.5, 2.7, Color("#162021"), true, -1.0, true)
		crosshair.draw_circle(crosshair.size * 0.5, 1.8, Color.WHITE, true, -1.0, true))
	hud.add_child(crosshair)
	tool_readout = Label.new()
	tool_readout.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tool_readout.position += Vector2(-590, 24)
	tool_readout.size.x = 566
	tool_readout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tool_readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud.add_child(tool_readout)
	prompt = Label.new()
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	prompt.position += Vector2(-180, 25)
	prompt.size.x = 360
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(prompt)
	debug_label = Label.new()
	debug_label.position = Vector2(24, 62)
	debug_label.visible = false
	hud.add_child(debug_label)
	panel = PanelContainer.new()
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.055, 0.075, 0.085, 0.97)
	background.border_color = Color("526b73")
	background.set_border_width_all(1)
	background.set_corner_radius_all(4)
	panel.add_theme_stylebox_override("panel", background)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position += Vector2(-250, -170)
	panel.custom_minimum_size = Vector2(500, 0)
	hud.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)
	menu_items = VBoxContainer.new()
	column.add_child(menu_items)
	information = Label.new()
	information.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	information.custom_minimum_size.x = 450
	column.add_child(information)
	var close := Button.new()
	close.text = "Close  [Esc]"
	close.pressed.connect(close_menu)
	column.add_child(close)
	status = Label.new()
	status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	status.position += Vector2(24, -178)
	hud.add_child(status)
	for readout: Label in [heading, help, prompt, tool_readout, status, debug_label]:
		readout.add_theme_constant_override("outline_size", 4)
		readout.add_theme_color_override("font_outline_color", Color("#162021"))
		readout.add_theme_color_override("font_color", Color("#e2e6dc"))
	otis.equipment.feedback.connect(show_feedback)
	otis.placement.grab_feedback.connect(show_feedback)
	panel.hide()
	var settings := otis.placement.mechanical_settings
	settings.values.rotation.invert_horizontal = otis.placement.invert_horizontal_rotation
	settings.values.rotation.invert_vertical = otis.placement.invert_vertical_rotation
	settings.values.controls.mouse_sensitivity = otis.mouse_sensitivity
	settings.values.controls.precision_rotation_sensitivity = otis.placement.rotation_sensitivity
	settings.values.controls.ads_sensitivity_multiplier = otis.tool_aim_sensitivity
	settings.changed.connect(apply_mechanical_settings)
	if FileAccess.file_exists(MechanicalInteractionSettings.FILE_PATH):
		var issue := settings.load_file()
		if not issue.is_empty():
			show_feedback(issue)
	apply_mechanical_settings()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func update_equipment_readout() -> void:
	equipment_readout.refresh()

func update_location_readout() -> void:
	var room: FacilityRoom = get_parent().location_at(otis.global_position)
	location_readout.text = room.readout() if room != null else "ICF-01 WAYFARER\nLOCATION UNREGISTERED"

func equipment_digit(event: InputEvent) -> int:
	return preload("res://scripts/actions/body_actions.gd").digit(event)

func use_equipment_hotkey(digit: int) -> void:
	cancel_hold()
	var issue := otis.equipment.request_hotkey(digit)
	if issue.is_empty() and otis.equipment.holster.active():
		crane_control.disconnect_remote()
		turning = null
	if not issue.is_empty():
		show_feedback("DENIED · " + issue)

func show_transmission(line: String) -> void:
	comms.text = "AURORA   /   " + line
	comms_time = 6.0
	comms.show()

func open_operator_menu() -> void:
	vehicle_operation().suspend_input()
	if operator_menu == null:
		operator_menu = PanelContainer.new()
		operator_menu.add_theme_stylebox_override("panel",InventoryScreen.style(Color("#1c2b30")))
		hud.add_child(operator_menu)
		operator_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		operator_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
		operator_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = 340
		operator_menu.add_child(column)
		column.add_child(InventoryScreen.label("OPERATOR CONTROLS",18))
		operator_menu_message = InventoryScreen.label("",14)
		operator_menu_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(operator_menu_message)
		for parked: bool in [true,false]:
			var selector := Button.new()
			selector.text = "Park" if parked else "Neutral"
			selector.pressed.connect(func() -> void:
				operator_menu_message.text = vehicle_operation().select_parking(vehicle_operation().controller,parked))
			column.add_child(selector)
		var resume := Button.new()
		resume.text = "Resume driving"
		resume.pressed.connect(close_operator_menu)
		column.add_child(resume)
		var save_quit := Button.new()
		save_quit.text = "Save Test" if get_parent().has_meta("builder_world") else "Save and Quit"
		save_quit.pressed.connect(save_operator_and_quit)
		column.add_child(save_quit)
	var operation := vehicle_operation()
	if operation.controller.parking_brake:
		operator_menu_message.text = "Parking brake engaged."
	elif operation.seated_neutral:
		operator_menu_message.text = "Neutral selected."
	else:
		operator_menu_message.text = "Service brake applied."
	operator_menu.show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_operator_menu() -> void:
	vehicle_operation().resume_input()
	operator_menu.hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func save_operator_and_quit() -> void:
	var issue := vehicle_operation().save_issue()
	if not issue.is_empty():
		operator_menu_message.text = issue
		return
	var facility := get_parent()
	if facility.has_meta("builder_world"):
		operator_menu_message.text = facility.save_world()
		return
	var result := WorldPersistence.save(facility, facility.world_save_path)
	if result.ok:
		get_tree().quit()
	else:
		operator_menu_message.text = "Save denied · " + String(result.error)

func vehicle_operation() -> VehicleOperation:
	return get_parent().get("vehicle_operation") as VehicleOperation

func _links_allowed() -> bool:
	if not application_focused or not otis.awakening or not get_parent().world_ready: return false
	var opening = get_parent().wake
	if not opening.consumed or opening.service.docked or get_tree().paused: return false
	if menu_open or layout_editor.active or inventory.active or container_search.visible or active_station()!=null: return false
	if get_parent().optics.active() or otis.vehicle_seated or crane_control.active() or strap_mode.active: return false
	var focus:=get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit: return false
	if probe_remote.active(): return true
	return gameplay_input_allowed() and not otis.physical_grip.active and not otis.physical_grip.pending \
		and not otis.placement.is_active() and not otis.equipment.holster.active() and not otis.equipment.dumping and not otis.view_camera.orbiting

func _physics_process(delta: float) -> void:
	if otis.awakening:
		if not link_strip:
			link_strip=preload("res://scripts/probe/link_strip.gd").new()
			hud.add_child(link_strip)
			tool_readout.position.y=44
		link_strip.refresh(probe_remote,_links_allowed(),delta)
	comms_time = maxf(0, comms_time - delta)
	comms.visible = comms_time > 0
	if not get_parent().optics or not get_parent().optics.pilot.control: mounted.hide()
	equipment_readout.visible = not probe_remote.active()
	location_readout.visible = not probe_remote.active()
	update_location_readout()
	if get_parent().get("optics") != null and get_parent().optics.active():
		var optics: OemOptics = get_parent().optics
		equipment_readout.hide()
		location_readout.hide()
		prompt.text = ""
		if optics.pilot.control:
			var pilot := optics.pilot
			mounted.present(pilot)
			help.text = pilot.help_text()
			crosshair.position = optics.camera.get_viewport().get_visible_rect().get_center() - crosshair.size * .5
			crosshair.modulate = Color.WHITE
			crosshair.visible = not pilot.engineering or pilot.aim_assist
			var camera_mode := "Chase · Wheel %.0f%%" % (100./optics.zoom) if optics.external else "Onboard"
			camera_mode += " · %s %s" % [otis.placement.mechanical_settings.values.controls.pilot_steering_key,optics.steering.label()]
			tool_readout.text = "%s · %s\n%s" % [camera_mode,"View-relative" if optics.camera_relative else "Body-relative",pilot.readout()]
			return
		help.text = "Mouse Look · Ctrl+1–0 Views · Ctrl+Tab Primary · E Return"
		tool_readout.text = optics.status
		crosshair.hide()
		return
	if get_parent().get("robotics") != null:
		get_parent().robotics.project(menu_target if menu_open else (otis.placement._grab if otis.placement.is_grabbing() else null))
	# Menus can consume the button releases while normal tool ticks are paused.
	if get_parent().welder != null and get_parent().welder.held and (
			probe_remote.active() or otis.vehicle_seated or inventory.active
			or container_search.visible or layout_editor.active or menu_open):
		get_parent().fusion.clear()
	if probe_remote.active():
		probe_remote.tick(delta)
		if probe_remote.active():
			var op := probe_remote.probe
			status.hide()
			debug_label.hide()
			crosshair.modulate = Color.WHITE
			crosshair.position = (get_viewport().get_visible_rect().size-crosshair.size)*.5
			crosshair.show()
			prompt.text = op.status
			help.text = "WASD Move   LMB / RMB Down / Up   Shift Boost   Ctrl Precision   Q / R or wheel tilt Roll\nE Attach / Detach   Space Jump   N Nest   V Optics profile   C Camera   Esc Return"
			tool_readout.text = "OP/01   %s   ·   %s" % [op.mode.to_upper(), "FPV" if probe_remote.fpv else "Inspection"]
			if otis.awakening:
				var slot := probe_remote.channel(op)
				tool_readout.text += "   /   " + ("SHIFT + %d"%((slot+1)%10) if slot>=0 else "UNASSIGNED")
				help.text += "   Shift+1–0 Switch   F2 Links"
			wrench_meter.hide()
			return
	var operation := vehicle_operation()
	if operation != null and not operation.last_status.is_empty():
		show_feedback(operation.last_status)
		operation.last_status = ""
	if not otis.vehicle_seated and operator_menu != null and operator_menu.visible:
		close_operator_menu()
	if otis.vehicle_seated:
		target = null
		if debug_visible:
			debug_label.text = inspect_assembly(operation.seat, delta)
			if get_parent().aurora != null:
				debug_label.text += "\n" + get_parent().aurora.diagnostics()
		crosshair.hide()
		wrench_meter.hide()
		prompt.text = ""
		help.text = "W/S Drive   A/D Strafe   Q/E Turn   Shift Precision   Space Brake   P Park   N Neutral   ·   MMB Free-look   C Camera   F Dismount   Esc Controls"
		tool_readout.text = operation.drive_readout(operation.seat) if is_instance_valid(operation.seat) else "Seat detached"
		feedback_time = maxf(0, feedback_time - delta)
		status.visible = feedback_time > 0
		return
	crane_control.update(otis, crane_context_ready())
	strap_mode.update(strap_context_ready())
	if inventory.active or container_search.visible or layout_editor.active or not application_focused or active_station() != null:
		turning = null
		wrench_meter.hide()
		return
	var tool := otis.equipped_tool()
	if tool != null:
		tool.update_removal(delta, gameplay_input_allowed())
	var ram: StructuralTestRam = get_parent().test_ram
	var aim := {}
	var crane_active := crane_control.active()
	var pendant := crane_control.held_remote(otis)
	if otis.equipment.holster.active():
		tool_readout.text = ("Drawing " if otis.equipment.holster.drawing else "Stowing ") + otis.equipment.holster.item.definition.display_name
	elif crane_active:
		tool_readout.text = crane_control.status_text()
	elif strap_mode.active:
		tool_readout.text = strap_mode.status_text()
	elif pendant != null:
		tool_readout.text = "OC-01 REMOTE  •  V Connect"
	elif tool != null and gameplay_input_allowed():
		aim = tool.aim_feedback(otis.camera, otis)
		tool_readout.text = tool.hud_text() + "\nLMB Use  •  RMB Aim  •  R Mode  •  V Grade  •  B Refill"
		var guidance: String = aim.issue
		if guidance.is_empty():
			guidance = "REMOVE BOLT #%d" % aim.bolt.id if tool.removing else "INSTALL UNI-BOLT"
		if aim.get("structural", false):
			guidance += " · ANCHOR TO FIXED SUPPORT"
		if not tool.removing and tool.rounds.is_empty():
			guidance = "MAGAZINE EMPTY"
		tool_readout.text += "\n" + guidance
		if ram and ram.drive != StructuralTestRam.Drive.IDLE:
			tool_readout.text += "\n" + ram.hud_text()
	elif ram and (ram.drive != StructuralTestRam.Drive.IDLE or debug_visible):
		tool_readout.text = ram.hud_text() + "\nF5 Drive  •  F6 / Shift+F6 Force  •  F7 Reset"
	else:
		tool_readout.text = ""
	var placing := otis.placement.is_active()
	var socket := otis.placement.installation_candidate()
	var mount_issue := ""
	if otis.physical_grip.active:
		help.text = "WASD Apply effort  •  Shift+WASD Reposition  •  G / Esc Let go"
		if otis.physical_grip.held_guard():
			help.text += "  •  Space Climb over"
	elif crane_active:
		help.text = "V Disconnect  •  1 Stow  •  X Drop  •  C Camera"
	elif strap_mode.active:
		help.text = "H / Esc Exit Strap Mode  •  LMB Select  •  E Connect at Hook  •  RMB Clear / Release"
	elif pendant != null and not otis.view_camera.orbiting:
		help.text = "V Connect  •  1 Stow  •  X Drop  •  E Context"
	elif placing:
		help.text = "Wheel Range  •  G Place  •  Esc Cancel"
		if otis.placement.is_grabbing():
			help.text += "  •  1 Stow  •  X Drop Tool" if tool != null else "  •  Tool belt hotkey"
		help.text += "  •  Hold Middle Mouse Rotate"
		if otis.placement.mechanical_settings.values.alignment.enabled:
			help.text += "  •  B Square  •  J Mate face  •  Hold Ctrl Free"
	elif otis.view_camera.orbiting:
		help.text = "Q/E or wheel tilt Orbit  •  K Return to gameplay camera"
	elif tool != null:
		help.text = "Hold G Grab  •  1 Stow  •  X Drop Tool  •  E Context  •  F3 Debug"
	else:
		help.text = "WASD Move / Shift+W Sprint / Space Jump-Climb / Alt Crouch-Hold Crawl  •  E Context  •  Hold E Stow  •  T Inventory  •  1 Stow  •  Hold G Grip  •  Shift+G Precision fabrication  •  G Drop held item  •  Esc Cursor  •  F3 Debug  •  Terminal Settings"
	if not crane_active and not strap_mode.active and not placing and not otis.view_camera.orbiting:
		help.text += "  •  C Camera  •  K Orbit"
		if otis.view_camera.third_person:
			help.text += "  •  MMB Look  •  Shift+C Shoulder"
		if layout_editor.can_enter():
			help.text += "  •  L Layout"
		if strap_mode.can_enter():
			help.text = "H Strap Mode  •  " + help.text
	if otis.awakening and _links_allowed():
		help.text = "Shift+1–0 OP/01   •   F2 Links   •   " + help.text
	status.visible = feedback_time > 0 or tool != null or not placing or not otis.placement.valid or socket != null
	advance_hold(delta)
	if gameplay_input_allowed():
		otis.physical_grip.advance()
		otis.placement.advance_drop()
	else:
		otis.physical_grip.pending = false
		otis.placement.clear_gesture()
		if otis.placement.rotating:
			otis.placement.set_rotating(false)
	feedback_time = maxf(0, feedback_time - delta)
	if feedback_time == 0:
		status.text = ""
	if menu_open:
		if not is_instance_valid(menu_target) or menu_target.state not in [InteractableObject.State.WORLD, InteractableObject.State.MOVING]:
			close_menu()
		elif menu_actions != available_actions(menu_target):
			rebuild_actions()
	var hit := {} if crane_active or strap_mode.active else otis.target_hit()
	target = null
	target_distance = 0.0
	if not hit.is_empty() and hit.collider is InteractableObject:
		target = hit.collider
		target_distance = otis.camera.global_position.distance_to(hit.position)
	crosshair.visible = not crane_active and not menu_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
		and not otis.view_camera.orbiting \
		and (otis.view_camera.third_person or not otis.equipment.presentation.sight_replaces_crosshair()) \
		and aim.get("issue") != "TOOL OBSTRUCTED"
	var active_view := get_viewport().get_camera_3d()
	var center := get_viewport().get_visible_rect().get_center()
	var aim_point: Variant = aim.get("prone_point")
	if aim_point is Vector3 and active_view != null and not active_view.is_position_behind(aim_point):
		center = active_view.unproject_position(aim_point)
	crosshair.position = center - crosshair.size * 0.5
	crosshair.modulate = Color("a2e7df") if target != null else Color.WHITE
	if operation != null and is_instance_valid(operation.designating):
		prompt.text = "Go there · aim at hall floor and left-click · Esc cancel"
	elif menu_open or crane_active or strap_mode.active:
		prompt.text = ""
	elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		prompt.text = "Left-click to resume"
	elif otis.physical_grip.active:
		prompt.text = otis.physical_grip.status
	elif otis.placement.is_supported_grab():
		prompt.text = "SUPPORTED ROTATION" if otis.placement.rotating else "SUPPORTED GRAB"
		if not otis.placement.alignment.feedback.is_empty():
			prompt.text += "  ·  " + otis.placement.alignment.feedback
	elif otis.placement.is_seating():
		prompt.text = "SEATING  •  Esc Cancel"
	elif socket != null:
		mount_issue = otis.placement.installation_feedback(socket)
		prompt.text = ("K Exit orbit to install" if otis.view_camera.orbiting
			else "[E] Install  •  %s" % otis.placement.installation_name()) if mount_issue.is_empty() else mount_issue
	elif placing:
		var placement := otis.placement
		prompt.text = "%s  |  %s" % [
			"ROTATING" if placement.rotating else "PLACEMENT", "CLEAR" if placement.valid else "BLOCKED"]
		if not placement.alignment.feedback.is_empty(): prompt.text += "  ·  " + placement.alignment.feedback
	elif target != null and not otis.view_camera.orbiting:
		prompt.text = "[E] Equip service belt  •  [Shift+E] Options" if otis.equipment.workshop.can_wear_from_world(target) else "[E]  " + target.definition.display_name
		if otis.awakening and target is ObservationProbe:
			prompt.text += "\nCtrl+Shift+digit   Bind link"
	else:
		prompt.text = ""
	if not placing and not otis.physical_grip.active and not otis.view_camera.orbiting and otis.equipment.held_item() == null and otis.physical_grip.in_reach(hit):
		prompt.text += "   [Hold G] Grip"
	if gameplay_input_allowed() and not placing and not otis.physical_grip.active and not otis.view_camera.orbiting:
		var door := hit.get("collider") as LockerDoor
		var service_hit := otis.target_hit(false) if target is AuroraProbe else hit
		var panel := service_target(service_hit)
		var disconnect := hit.get("collider") as PlantSwitch
		if disconnect:
			prompt.text = "[E] " + disconnect.status_text()
		if door:
			prompt.text = "[E] Locker door"
		if panel:
			var i := panel.hardware_at(service_hit.position)
			if i >= 0:
				prompt.text = panel.hint(i)
			var held := otis.equipment.held_item()
			if i >= 0 and turning != null and panel.bolts[i] == turning and held != null and held.definition.properties.get("workshop_kind") == &"wrench" and Input.is_action_pressed("tool_primary"):
				var result := panel.wrench_step(turning,held,service_hit.position,delta,Input.get_axis("ui_left","ui_right"))
				if not result.is_empty():
					if turning.condition == ServiceFastener.Condition.BROKEN:
						get_parent().activity.emit("break", service_hit.position)
					show_feedback(result)
					turning = null
			else:
				turning = null
		else:
			turning = null
	else:
		turning = null
	wrench_meter.display(turning)
	prompt.modulate = Color("eda79a") if otis.placement.is_active() and not otis.placement.valid else Color.WHITE
	var actions: Array[StringName] = []
	if target != null:
		actions = target.query_actions()
	var target_id: StringName = target.definition.object_id if target != null else &"none"
	if target == null and debug_visible and hit.get("collider") is StaticBody3D:
		target_id = StringName(assembly_view.identity(hit.collider))
		target_distance = otis.camera.global_position.distance_to(hit.position)
	if hit.get("collider") is PoweredBarrier:
		target_id = hit.collider.barrier_id
		target_distance = otis.camera.global_position.distance_to(hit.position)
	debug_label.text = "TARGET  %s\nDISTANCE  %s\nACTIONS  %s\nINSPECTED OBJECTS  %d" % [
		target_id,
		"%.2f m" % target_distance if target_id != &"none" else "—", str(actions), otis.knowledge.inspected_object_count()]
	if debug_visible and get_parent().aurora != null:
		debug_label.text += "\n" + get_parent().aurora.diagnostics()
		if get_parent().has_meta("builder_world"):
			debug_label.text += "\nF6  Edit   ·   F7  Save Test"
		elif OS.is_debug_build():
			debug_label.text += "\nF6  Save Facility state   ·   F9  Audition Aurora"
			debug_label.text += "\nCtrl+F10  Hall motion stations   ·   F11  Movement trace   ·   F12  Export"
	var held := otis.equipment.held_item()
	debug_label.text += "\nMOBILITY  %s\nSTATE  %s\nEQUIPPED  %s\nSTORED  %d\nMOVING  %s" % [
		target.mobility_name() if target != null else "—",
		target.state_name() if target != null else "—",
		held.definition.object_id if held != null else &"none",
		otis.equipment.stored_items().size(), str(otis.placement.is_grabbing())]
	debug_label.text += "\nPOSTURE  %s · SPRINT %s · CLIMB %s · LOAD %.0f%%" % [
		OtisLocomotion.Posture.keys()[otis.locomotion.posture], otis.locomotion.sprinting,
		otis.locomotion.climbing, otis.locomotion.load_modifiers.ratio * 100.0]
	debug_label.text += "\nEQUIPMENT STATE  " + ("HELD" if held != null else ("STOWED" if not otis.equipment.stored_items().is_empty() else "EMPTY"))

	debug_label.text += "\nHELD OBSTRUCTED  %s\nMOVEMENT LIMIT  %.2f m/s" % [
		str(otis.equipment.presentation.obstructed), otis.locomotion.current_speed]

	debug_label.text += "\nEQUIPMENT POSE  " + HeldItemPresentation.Pose.keys()[otis.equipment.presentation.requested_pose]

	if debug_visible:
		var fastening: FasteningSystem = get_parent().fastening
		var part := target as PhysicsBody3D
		if part == null and otis.placement.is_grabbing():
			part = otis.placement._grab
		if part == null:
			part = hit.get("collider") as PhysicsBody3D
		var inspection := inspect_assembly(part, delta)
		if not inspection.is_empty():
			debug_label.text = inspection + "\n" + debug_label.text
		if target != null:
			var assembly_root := target.assembly_root()
			var assembly := "INDEPENDENT"
			if target.fastened:
				if is_instance_valid(assembly_root):
					var mass := "anchored" if fastening.anchored(assembly_root) else "%.2f kg" % assembly_root.mass
					assembly = "%s · %s · %d direct links" % [assembly_root.name, mass, fastening.incident(target).size()]
				else:
					assembly = "INVALID · NO LIVE ROOT"
			debug_label.text += "\nASSEMBLY  " + assembly
		if otis.placement.is_grabbing() and otis.placement.contact_body != "":
			debug_label.text += "\nGRIP CONTACT  %s · %.2f N·s" % [otis.placement.contact_body, otis.placement.contact_impulse_ns]
		if not otis.placement.last_grab_feedback.is_empty():
			debug_label.text += "\nMOVE  " + otis.placement.last_grab_feedback
		debug_label.text += get_parent().environmental_diagnostics()
		debug_label.text += fastening.diagnostics(aim, target)
		if otis.placement.mechanical_settings.values.debug.show_alignment_diagnostics:
			if socket != null:
				debug_label.text += otis.placement.alignment_diagnostics(socket, mount_issue)
			elif placing:
				debug_label.text += "\nMOUNT  " + ("SEATING" if otis.placement.is_seating() else "NO CANDIDATE")
	if get_parent().welder != null:
		get_parent().fusion.tick(self,hit,delta)

func inspect_assembly(part: PhysicsBody3D, delta: float) -> String:
	var facility := get_parent()
	var system: FasteningSystem = facility.fastening
	var changed: bool = part != assembly_view.selected or system.connection_revision != assembly_view.revision
	assembly_view.inspect(part, system)
	if not is_instance_valid(assembly_view.solver):
		return assembly_view.summary
	inspector_interval -= delta
	if changed or inspector_interval <= 0.0:
		inspector_interval = 0.2
		var placement := otis.placement
		var handling := "Anchored" if assembly_view.anchor_count > 0 else "Free"
		if placement.is_grabbing() and system.physics_root(placement._grab) == assembly_view.solver:
			handling = "Supported drag" if placement.is_supported_grab() else "Hand-held"
			if not placement.contact_body.is_empty():
				handling += " · Contact %s (%.1f N·s)" % [placement.contact_body, placement.contact_impulse_ns]
			elif not placement.valid:
				handling += " · Release obstructed"
		elif placement.actor.equipment.placing and placement.actor.equipment.held_item() == part:
			handling = "Placing"
		var crane: BridgeCrane = facility.overhead_crane
		var rigging := "No sling"
		if crane and crane.rigged_body() == assembly_view.solver:
			rigging = "Leg 1 %.0f N" % crane.rigging.first_tension_n
			if crane.rigging.second_length_m > 0:
				rigging += "  ·  Leg 2 %.0f N" % crane.rigging.second_tension_n
		inspector_text = assembly_view.summary + "\n" + handling + "  ·  " + rigging
		if crane: inspector_text += "\n" + crane.lift_diagnostic(part)
		inspector_text += "\nBolt endpoints   cyan · parts     amber · fixed"
	return inspector_text

func toggle_development_overlay() -> void:
	debug_visible = not debug_visible
	get_parent().fastening.load_debug = debug_visible
	apply_mechanical_settings()
	debug_label.visible = debug_visible
	if not debug_visible:
		assembly_view.clear_selection()

func service_target(hit: Dictionary) -> ServicePanel:
	var part := hit.get("collider") as MechanicalComponent
	if part != null and part.installed_mount != null and otis.camera.global_position.distance_to(hit.position) <= 1.8:
		return part.service_panel
	return null

func report_storage_opened(point: Vector3) -> void:
	get_parent().activity.emit("locker", point)

func maintenance_input(event: InputEvent) -> bool:
	if turning != null and event is InputEventMouseMotion and Input.is_action_pressed("tool_primary"):
		# Mouse travel is a displacement, independent of event and physics rates.
		turning.balance = clampf(turning.balance + event.relative.x * 0.005, -1, 1)
		return true
	if otis.placement.is_active() or otis.view_camera.orbiting:
		return false
	if event.is_action_released("tool_primary"):
		turning = null
	if not (event.is_action_pressed("tool_primary") or event.is_action_pressed("interact") or (event is InputEventKey and event.pressed and event.keycode == KEY_F8)):
		return false
	var hit := otis.target_hit(not event.is_action_pressed("tool_primary"))
	var target_body := hit.get("collider") as PhysicsBody3D
	if event.is_action_pressed("interact") and InteractionService.is_control(target_body):
		var feedback := InteractionService.operate_control(target_body,report_storage_opened)
		if not feedback.is_empty(): show_feedback(feedback)
		return true
	var panel := service_target(hit)
	if event is InputEventKey and event.keycode == KEY_F8 and panel != null:
		panel.configure((panel.configuration + 1) % ServicePanel.CONFIGURATIONS.size())
		show_feedback(ServicePanel.CONFIGURATIONS[panel.configuration])
		return true
	if not event.is_action_pressed("tool_primary") or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return false
	var held := otis.equipment.held_item()
	var kind: StringName = held.definition.properties.get("workshop_kind", &"") if held != null else &""
	var i := panel.hardware_at(hit.position) if panel else -1
	if kind == &"hammer":
		otis.equipment.presentation.start_hammer(hit if target_body != null and otis.camera.global_position.distance_to(hit.position) <= 1.8 else {})
		return true
	if i < 0 or held is FasteningTool:
		return false
	if kind == &"wrench" and panel.bolts[i].condition == ServiceFastener.Condition.SEIZED and (i != 0 or panel.bend == 0):
		turning = panel.bolts[i]
		FacilitySound.play(held,&"wrench_engage",1.0,hit.position)
	else:
		var before: int = panel.bolts[i].condition
		show_feedback(panel.take_bolt(i))
		if before != panel.bolts[i].condition:
			FacilitySound.play(target_body,&"bolt_out",1.0,hit.position)
	return true

func apply_hammer_contact(expected: PhysicsBody3D) -> void:
	if not gameplay_input_allowed() or otis.placement.is_active() or otis.view_camera.orbiting:
		return
	var hit := otis.target_hit(false)
	if hit.get("collider") != expected or otis.camera.global_position.distance_to(hit.position) > 1.8:
		return
	var held := otis.equipment.held_item()
	if held == null or held.definition.properties.get("workshop_kind") != &"hammer":
		return
	get_parent().activity.emit("hammer", hit.position)
	var panel := service_target(hit)
	var cue: StringName = &"hammer_steel"
	if panel != null or expected is LockerDoor:
		cue = &"hammer_sheet"
	else:
		match PhysicalContactSound.surface(expected):
			&"concrete": cue = &"hammer_concrete"
			&"container", &"fabric", &"plastic": cue = &"hammer_soft"
	FacilitySound.play(expected,cue,1.0,hit.position)
	if panel != null and panel.strike_corner(hit.position):
		show_feedback("Flange cleared" if panel.bend == 0 else "Flange moved")
	else:
		if expected is RigidBody3D and not expected.freeze:
			expected.apply_impulse(-otis.camera.global_basis.z * minf(1.5, expected.mass * 0.9), hit.position - expected.global_position)
		show_feedback("Impact")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var lab := get_node_or_null("../EngineeringTestHall/MotionLab")
		if lab and lab.route(event):
			get_viewport().set_input_as_handled()
			return
	if inventory and inventory.construct_pilot:
		inventory.route(event)
		return
	if get_parent().get("optics") != null and get_parent().optics.route(event):
		get_viewport().set_input_as_handled()
		return
	if get_parent().get("robotics") != null and is_instance_valid(get_parent().robotics.editing) and get_parent().robotics.editing.visible:
		return
	if probe_remote.consume_pilot_release(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and _links_allowed() and probe_remote.link_key(event):
		get_viewport().set_input_as_handled()
		return
	if probe_remote.active():
		probe_remote.route(event)
		get_viewport().set_input_as_handled()
		return
	if application_focused and debug_visible and OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_F6:
				show_feedback(get_parent().save_world())
				get_viewport().set_input_as_handled()
				return
			KEY_F9:
				var probe: AuroraProbe = get_parent().aurora
				if is_instance_valid(probe) and probe.get("cognition").audition_voice():
					show_feedback("Auditioning Aurora’s selected voice")
				else:
					show_feedback("Stand nearby and wait for Aurora’s current line to finish")
				get_viewport().set_input_as_handled()
				return
	if not application_focused:
		get_viewport().set_input_as_handled()
		return
	if get_parent().welder != null and not menu_open and not layout_editor.active and not inventory.active and not container_search.visible and not crane_control.active() and not strap_mode.active and active_station() == null and get_parent().fusion.route(event,self):
		get_viewport().set_input_as_handled()
		return
	if otis.physical_grip.active:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("drop_item"):
			otis.physical_grip.release()
			get_viewport().set_input_as_handled()
			return
		if event.is_action("drop_item") or event.is_action("interact") or event.is_action("tool_primary") or event.is_action("tool_secondary_aim"):
			get_viewport().set_input_as_handled()
			return
		if equipment_digit(event) > 0:
			show_feedback("Release grip before changing tools.")
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("inventory_toggle") or event.is_action_pressed("camera_orbit") or event.is_action_pressed(StrapMode.TOGGLE) or (event is InputEventKey and event.pressed and event.physical_keycode == KEY_L):
			otis.physical_grip.release()
	if event.is_action_pressed("ui_cancel"):
		otis.physical_grip.pending = false
	if event.is_action_pressed("ui_cancel") and otis.placement.is_grabbing():
		cancel_hold()
		otis.placement.cancel()
		otis.placement.report_grab("Grip released.")
		get_viewport().set_input_as_handled()
		return
	var operation := vehicle_operation()
	if operator_menu != null and operator_menu.visible:
		if event.is_action_pressed("ui_cancel"):
			close_operator_menu()
			get_viewport().set_input_as_handled()
		return
	if otis.vehicle_seated and event.is_action_pressed("ui_cancel"):
		open_operator_menu()
		get_viewport().set_input_as_handled()
		return
	if otis.vehicle_seated and event.is_action_pressed("debug_overlay"):
		toggle_development_overlay()
		get_viewport().set_input_as_handled()
		return
	if otis.vehicle_seated and operation.route(event):
		get_viewport().set_input_as_handled()
		return
	if container_search.visible:
		container_search.route(event)
		return
	if inventory.active:
		inventory.route(event)
		return
	if layout_editor.active:
		if layout_editor.route(event):
			get_viewport().set_input_as_handled()
		return
	if layout_editor.has_development_access() and event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_L and not menu_open and active_station() == null and otis.controls_enabled \
			and not otis.locomotion.climbing and not otis.placement.is_active():
		if layout_editor.can_enter():
			suspend_tool_input()
			cancel_hold()
			layout_editor.enter()
		else:
			show_feedback("Layout mode is available on the hall floor or mezzanine.")
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("inventory_toggle") and active_station() == null and not menu_open:
		if not event.is_echo():
			cancel_hold()
			inventory.show_inventory(hud)
		get_viewport().set_input_as_handled()
		return
	var terminal := active_station()
	if terminal != null:
		if terminal.snapshot_picker_visible():
			return
		if event.is_action("ui_cancel") and event.is_echo():
			get_viewport().set_input_as_handled()
			return
		terminal.route(event)
		get_viewport().set_input_as_handled()
		return
	if menu_open and menu_target is MaintenanceAccessPoint and event.is_action_pressed("interact"):
		if menu_actions.has(&"repair"):
			perform_action(&"repair")
		get_viewport().set_input_as_handled()
		return
	if otis.equipment.holster.active():
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("drop_item") or event.is_action_pressed("drop_tool"):
			otis.equipment.holster.cancel()
		elif event.is_action_pressed("tool_primary") or event.is_action_pressed("tool_secondary_aim") or event.is_action_pressed("crane_toggle") or FasteningTool.command(event)!=FasteningTool.Command.NONE:
			show_feedback("Finish changing tools.")
			get_viewport().set_input_as_handled()
			return
	if handle_crane_input(event) or handle_strap_input(event):
		get_viewport().set_input_as_handled()
		return
	if operation != null and not menu_open and operation.route(event):
		get_viewport().set_input_as_handled()
		return
	if not menu_open and otis.view_camera.route(event, turning != null or crane_control.active() or strap_mode.active):
		cancel_hold()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.echo:
		return
	if event.is_action_released("tool_secondary_aim"):
		otis.set_tool_aiming(false)
	var digit := equipment_digit(event)
	if gameplay_input_allowed() and digit > 0:
		use_equipment_hotkey(digit)
		get_viewport().set_input_as_handled()
		return
	if gameplay_input_allowed() and (maintenance_input(event) or handle_fastening_input(event)):
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("debug_overlay"):
		toggle_development_overlay()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		cancel_hold()
		otis.placement.clear_gesture()
		if otis.placement.is_active():
			otis.placement.cancel()
		elif menu_open:
			close_menu()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("drop_item") and gameplay_input_allowed():
		cancel_hold()
		if otis.equipment.held_item() == null and not otis.placement.is_active() and not (event is InputEventWithModifiers and event.shift_pressed):
			otis.physical_grip.press()
		else:
			otis.placement.press_drop()
		get_viewport().set_input_as_handled()
	elif event.is_action_released("drop_item"):
		if otis.physical_grip.pending:
			otis.physical_grip.advance()
			otis.physical_grip.pending = false
		if gameplay_input_allowed():
			otis.placement.release_drop()
		else:
			otis.placement.clear_gesture()
		get_viewport().set_input_as_handled()
	elif otis.placement.is_active() and gameplay_input_allowed() and handle_placement_controls(event):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and gameplay_input_allowed():
		e_pending = true
		e_options = event is InputEventWithModifiers and event.shift_pressed
		e_elapsed = 0
		e_consumed = false
		get_viewport().set_input_as_handled()
	elif event.is_action_released("interact"):
		if e_pending and not e_consumed and gameplay_input_allowed():
			interact_with_target(e_options)
		cancel_hold()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and not menu_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()

func interact_with_target(options: bool) -> void:
	var workshop := otis.equipment.workshop
	if not options and workshop.can_wear_from_world(target):
		if service.permitted(otis, otis.camera, target, otis.interaction_distance):
			var issue := workshop.wear(target, true)
			show_feedback("Equipped %s." % target.definition.display_name if issue.is_empty() else issue)
		return
	var station := station_for(target)
	if station == null or not station.enter():
		open_menu(target)

func crane_context_ready() -> bool:
	return not inventory.active and not layout_editor.active and not otis.view_camera.orbiting \
		and not otis.placement.is_active() and gameplay_input_allowed()

func handle_crane_input(event: InputEvent) -> bool:
	crane_control.check_ownership(otis)
	if not crane_context_ready():
		crane_control.disconnect_remote()
		return false
	var item := crane_control.held_remote(otis)
	if item == null:
		return false
	if event.is_action_pressed(&"crane_toggle") and not event.is_echo():
		if crane_control.active():
			crane_control.disconnect_remote()
		elif crane_control.connect_remote(item, otis):
			strap_mode.leave()
			cancel_hold()
			otis.placement.clear_gesture()
		else:
			show_feedback("Enter the Engineering Test Hall to connect to OC-01.")
		return true
	if event.is_action_pressed(&"equip_first") and not event.is_echo():
		cancel_hold()
		use_equipment_hotkey(1)
		return true
	if event.is_action_pressed(&"drop_tool") and not event.is_echo():
		cancel_hold()
		otis.equipment.drop()
		return true
	if not crane_control.active():
		return false
	if not item.in_range(otis):
		crane_control.disconnect_remote()
		return false
	if event.is_action_pressed(&"ui_cancel"):
		crane_control.disconnect_remote()
		return true
	if event.is_action_pressed(&"camera_orbit"):
		crane_control.disconnect_remote()
		return false
	# Wearable hotkeys use the ordinary equipment transaction. Its changed
	# signal releases the crane only after an ownership transfer succeeds.
	if equipment_digit(event) > 0:
		return false
	return crane_control.route(event) or event.is_action(&"interact") or event.is_action(&"drop_item") \
		or event.is_action(&"precision_rotate")

func strap_context_ready() -> bool:
	return not crane_control.active() and crane_context_ready()


func handle_strap_input(event: InputEvent) -> bool:
	if event.is_action_pressed(StrapMode.TOGGLE) and not event.is_echo():
		if strap_mode.active:
			strap_mode.leave()
		elif strap_context_ready():
			if strap_mode.enter():
				cancel_hold()
				suspend_tool_input()
				otis.placement.clear_gesture()
				otis.set_tool_aiming(false)
			else:
				show_feedback("Strap Mode is available in the Engineering Test Hall.")
		return true
	if not strap_mode.active:
		return false
	if not strap_context_ready() or event.is_action_pressed(&"camera_orbit") or event.is_action_pressed(&"drop_item"):
		strap_mode.leave()
		return false
	return strap_mode.route(event, show_feedback)


func handle_placement_controls(event: InputEvent) -> bool:
	if otis.placement.alignment_input(event): return true
	if event.is_action("interact") or event.is_action("equip_first"):
		if event.is_action_pressed("interact") and otis.placement.installation_candidate() != null:
			otis.placement.install_grab()
		return true
	if event.is_action("precision_rotate"):
		if otis.tool_aiming:
			return true
		otis.placement.set_rotating(event.is_action_pressed("precision_rotate"))
		return true
	if event.is_action_pressed("precision_range_in"):
		if not otis.tool_aiming:
			otis.placement.adjust_distance(1)
		return true
	if event.is_action_pressed("precision_range_out"):
		if not otis.tool_aiming:
			otis.placement.adjust_distance(-1)
		return true
	return false

func handle_fastening_input(event: InputEvent) -> bool:
	var tool := otis.equipped_tool()
	if event.is_action_pressed("drop_tool") and tool != null:
		otis.set_tool_aiming(false)
		tool.update_removal(0.0, false)
		otis.equipment.drop()
		return true
	var ram: StructuralTestRam = get_parent().test_ram
	if ram and ram.handle_shortcut(event):
		show_feedback(ram.hud_text())
	elif tool == null:
		return false
	else:
		var command := FasteningTool.command(event)
		if command == FasteningTool.Command.NONE: return false
		var result := tool.operate(command,fire_equipped.bind(tool),otis.set_tool_aiming)
		if not result.is_empty(): show_feedback(result)
	return true

func fire_equipped(tool: FasteningTool) -> String:
	if otis.placement.is_seating() or otis.placement.is_supported_grab():
		return "Finish the current mechanical operation first."
	return tool.use(otis.camera,otis)

func set_terminal_active(active: bool) -> void:
	if active:
		crane_control.disconnect_remote()
		strap_mode.leave()
		suspend_tool_input()
	cancel_hold()
	otis.set_tool_aiming(false)
	otis.equipment.presentation.set_station_active(active)
	hud.visible = not active

func active_station() -> TerminalInteraction:
	for station: TerminalInteraction in [get_parent().terminal_session, get_parent().ram_session, get_parent().scrap_session, get_parent().robotics_session]:
		if is_instance_valid(station) and station.active:
			return station
	return null

func station_for(object: InteractableObject) -> TerminalInteraction:
	for station: TerminalInteraction in [get_parent().terminal_session, get_parent().ram_session, get_parent().scrap_session, get_parent().robotics_session]:
		if is_instance_valid(station) and station.is_target(object):
			return station
	return null

func gameplay_input_allowed() -> bool:
	return application_focused and not menu_open and active_station() == null and not otis.locomotion.climbing and otis.locomotion.input_active()

func cancel_hold() -> void:
	e_pending = false
	e_elapsed = 0
	e_consumed = false

func advance_hold(delta: float) -> void:
	if not e_pending or e_consumed:
		return
	if not gameplay_input_allowed():
		cancel_hold()
		return
	e_elapsed += delta
	if e_elapsed >= otis.interact_hold_threshold:
		e_consumed = true
		if not otis.placement.is_grabbing():
			use_equipment_hotkey(1)

func show_feedback(message: String) -> void:
	status.text = message
	feedback_time = 3.5

func open_menu(object: InteractableObject) -> void:
	if otis.placement.is_active() or not service.permitted(otis, otis.camera, object, otis.interaction_distance):
		return
	cancel_hold()
	otis.placement.clear_gesture()
	menu_target = object
	menu_open = true
	otis.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title.text = object.definition.display_name
	information.text = "Choose an action."
	rebuild_actions()
	panel.show()
	if object is MaintenanceAccessPoint:
		perform_action(&"inspect")

func available_actions(item: InteractableObject) -> Array[StringName]:
	var result := item.query_actions()
	if item is ObservationProbe and ProbeRemote.can_link(otis, item):
		result.push_front(&"remote_pilot")
		result.append(&"probe_nest")
	if item is VehicleModule:
		result.append_array(get_parent().robotics.actions(item))
		result.append_array(vehicle_operation().actions(item))
	return result

func rebuild_actions() -> void:
	menu_items.show()
	menu_actions = available_actions(menu_target)
	for child in menu_items.get_children():
		menu_items.remove_child(child)
		child.queue_free()
	for action in menu_actions:
		var button := Button.new()
		button.text = "Machine Diagnostics" if action == &"vehicle_diagnostics" else String(action).replace("_", " ").capitalize()
		if action == &"pilot_machine": button.text = "Pilot Machine · Development"
		if action == &"rotate_forward": button.text = "Rotate Forward 90°"
		var use_terminal: bool = action == &"use_terminal" and station_for(menu_target) != null
		var repair_component: bool = action == &"repair" and menu_target is MaintenanceAccessPoint
		button.disabled = action not in [&"inspect", &"pick_up", &"move", &"remove", &"store", &"open_search", &"follow_me", &"wait_here", &"return_to_me", &"resume_independent_activity"] and action not in RoboticsService.ACTIONS and action not in VehicleOperation.ACTIONS and not use_terminal and not repair_component
		if action in [&"fit_attachment",&"remove_attachment"]: button.disabled = false
		if action in [&"probe_nest",&"remote_pilot"]:
			button.disabled = false
			button.text = "Nest" if action == &"probe_nest" else "Remote Pilot"
		if repair_component:
			button.text += "  [E]"
		if button.disabled:
			button.text += " — unavailable in RD-002"
		button.pressed.connect(perform_action.bind(action))
		menu_items.add_child(button)
	if menu_items.get_child_count() > 0:
		menu_items.get_child(0).grab_focus()

func open_container_search(item: InteractableObject) -> void:
	var issue := container_search.enter(item, hud)
	if not issue.is_empty():
		show_feedback("DENIED · " + issue)

func perform_action(action: StringName) -> void:
	if action in [&"fit_attachment",&"remove_attachment"] and menu_target is WorkshopWearable and menu_target.get_meta(&"machine_module","")=="equip_rail":
		if not service.permitted(otis,otis.camera,menu_target,otis.interaction_distance): return
		var message: String = menu_target.operate(otis.equipment,action==&"remove_attachment")
		close_menu()
		show_feedback(message)
		return
	if menu_target is ObservationProbe and action in [&"remote_pilot",&"probe_nest"]:
		var item := menu_target as ObservationProbe
		if not ProbeRemote.can_link(otis, item): return
		if not service.permitted(otis,otis.camera,item,otis.interaction_distance): return
		close_menu()
		if action == &"remote_pilot":
			if not probe_remote.start(item): show_feedback("Release the current interaction before piloting.")
		else:
			show_feedback("OP/01 nesting" if item.nest() else item.status)
		return
	if menu_target is VehicleModule and action in RoboticsService.ACTIONS:
		var module := menu_target as VehicleModule
		if not service.permitted(otis,otis.camera,module,otis.interaction_distance): return
		if action == &"exchange_limbs" and module.module_kind==&"service_stand":
			var bench := preload("res://scripts/robotics/rack_panel.gd").new()
			get_parent().robotics.editing = bench
			add_child(bench)
			bench.open(self,module)
			return
		if action == &"assign_camera":
			get_parent().robotics.edit_camera(module,self)
			return
		close_menu()
		var outcome: String = get_parent().robotics.act(module,action)
		if not outcome.is_empty(): show_feedback(outcome)
		return
	if menu_target is VehicleModule and action in VehicleOperation.ACTIONS:
		var operation := vehicle_operation()
		var message := operation.act(menu_target,action)
		if action == &"vehicle_diagnostics":
			menu_items.hide()
			information.text = message
		else:
			close_menu()
			if not message.is_empty(): show_feedback(message)
		return
	if menu_target is AuroraProbe and action in [&"follow_me", &"wait_here", &"return_to_me", &"resume_independent_activity"] and service.permitted(otis, otis.camera, menu_target, otis.interaction_distance):
		menu_target.command(action)
		close_menu()
		return
	if action == &"open_search" and service.permitted(otis, otis.camera, menu_target, otis.interaction_distance):
		var item := menu_target
		close_menu()
		open_container_search(item)
		return
	var station := station_for(menu_target)
	if action == &"use_terminal" and station != null:
		close_menu()
		station.enter()
		return
	var result := service.request(action, otis, otis.camera, menu_target, otis.interaction_distance, otis.knowledge)
	if result.ok and action != &"inspect":
		close_menu()
		if action == &"repair":
			show_feedback(result.message)
	elif result.ok:
		information.text = "%s\n\n%s\n\nRecorded in Otis’s knowledge." % [result.information.name, result.information.description]
	else:
		information.text = result.message

func close_menu() -> void:
	cancel_hold()
	menu_open = false
	menu_target = null
	panel.hide()
	otis.controls_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and application_focused:
		application_focused = false
		probe_remote.finish()
		if is_instance_valid(otis) and vehicle_operation() != null:
			vehicle_operation().suspend_input()
		crane_control.disconnect_remote()
		strap_mode.leave()
		if is_instance_valid(inventory):
			inventory.bag.cancel_gestures()
			container_search.bag.cancel_gestures()
			inventory.turn_left = false
			inventory.turn_right = false
		suspend_tool_input()
		_mouse_mode_before_focus_loss = Input.mouse_mode
		if is_instance_valid(otis) and is_instance_valid(otis.equipment):
			otis.set_tool_aiming(false)
		cancel_hold()
		if is_instance_valid(otis) and is_instance_valid(otis.placement):
			otis.placement.set_input_suspended(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and not application_focused:
		application_focused = true
		if is_instance_valid(otis) and vehicle_operation() != null and not (operator_menu != null and operator_menu.visible):
			vehicle_operation().resume_input()
		cancel_hold()
		if is_instance_valid(otis) and is_instance_valid(otis.placement):
			otis.placement.set_input_suspended(active_station() != null or inventory.active or container_search.visible or layout_editor.active)
		Input.mouse_mode = _mouse_mode_before_focus_loss

func apply_mechanical_settings() -> void:
	var values := otis.placement.mechanical_settings.values
	otis.placement.pickup_debug = debug_visible and values.pickup.show_clearance_diagnostics
	otis.placement.invert_horizontal_rotation = values.rotation.invert_horizontal
	otis.placement.invert_vertical_rotation = values.rotation.invert_vertical
	otis.mouse_sensitivity = values.controls.mouse_sensitivity
	OemOptics.Steering.bind_key(MechanicalInteractionSettings.STEERING_KEYS[values.controls.pilot_steering_key])
	otis.placement.rotation_sensitivity = values.controls.precision_rotation_sensitivity
	otis.tool_aim_sensitivity = values.controls.ads_sensitivity_multiplier
	var tools: Array[FasteningTool] = [get_parent().bolt_tool as FasteningTool]
	var bench := get_parent().get("equipment_bench") as WorkshopEquipmentBench
	if bench != null:
		tools.append(bench.registry.get(WorkshopEquipmentBench.UNI) as FasteningTool)
	for tool in tools:
		if is_instance_valid(tool):
			tool.configure_removal(values.controls.removal_behavior, values.controls.removal_seconds)
	var fastening: FasteningSystem = get_parent().fastening
	if is_instance_valid(fastening):
		fastening.set_visual_scale_percent(values[MechanicalInteractionSettings.VISUAL_SCALE_KEY])


func show_bolt_failure(bolt: InstalledFastener) -> void:
	show_feedback("BOLT #%d FAILED UNDER LOAD · GROUP #%d · %s · %.0f / %.0f" % [
		bolt.id, bolt.group_id, bolt.failure_source, bolt.load_estimate, bolt.grade.strength])


func suspend_tool_input() -> void:
	if is_inside_tree() and get_parent().get("welder") != null:
		get_parent().fusion.clear()
	if is_instance_valid(otis):
		otis.physical_grip.release()
	if is_instance_valid(otis) and is_instance_valid(otis.equipment):
		otis.equipment.holster.cancel()
		var tool := otis.equipped_tool()
		if tool != null:
			tool.update_removal(0.0, false)
