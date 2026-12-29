extends "res://scripts/world/facility.gd"
## Build only the selected department. Reuse the Facility interface without
## instantiating the Chamber, Hall, Hall delivery pad or world autosave writer.
const Plan = preload("res://scripts/builder/plan.gd")
const Shell = preload("res://scripts/builder/shell.gd")
const Library = preload("res://scripts/builder/library.gd")
const Kit = preload("res://scripts/builder/kit.gd")
const Files = preload("res://scripts/builder/files.gd")
const Checkpoint = preload("res://scripts/builder/checkpoint.gd")
const OTIS = preload("res://scenes/otis.tscn")
const UI = preload("res://scripts/ui/interaction_ui.gd")

var wake: Node
var wake_room := {}
var builder_doc := {}
var builder_items := {}
var builder_doors := {}
var start_id := ""
var play_point := Vector3.INF
var _test := {}
var _previous_slot := ""
var _start := Transform3D.IDENTITY
var _portals := []
var _room_index := {}
var _opening_graph := {}
var launch_usec := 0

static func create(doc: Dictionary, spawn_id: String = "", state: Dictionary = {}, point := Vector3.INF) -> Node3D:
	var world = load("res://scripts/builder/runtime.gd").new()
	world.name = "BuilderTest"
	world.builder_doc = doc.duplicate(true)
	world.start_id = spawn_id
	world.play_point = point
	world._test = state.duplicate(true)
	world._previous_slot = Files.slot_digest()
	world.load_approved_layout = false
	world.world_save_path = Files.root().path_join(Files.SLOT)
	world.set_meta("builder_world",true)
	var actor := OTIS.instantiate()
	actor.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(actor)
	var ui := UI.new()
	ui.name = "InteractionUI"
	ui.process_mode = Node.PROCESS_MODE_DISABLED
	ui.visible = false
	world.add_child(ui)
	# LayoutWorkspace and strap mode share this local coordinate origin.
	# It carries no Hall script, fixtures, geometry or second physics space.
	var datum := Node3D.new()
	datum.name = "EngineeringTestHall"
	world.add_child(datum)
	return world

func _ready() -> void:
	launch_usec = Time.get_ticks_usec()
	recovery.free()
	recovery = null
	$Otis.chassis = AndroidChassis.generate(0)
	$Otis.controls_enabled = false
	_stage.call_deferred()

func _complete(issue: String) -> void:
	world_ready = issue.is_empty()
	if world_ready:
		$Otis.process_mode = Node.PROCESS_MODE_INHERIT
		$Otis.controls_enabled = true
		$InteractionUI.process_mode = Node.PROCESS_MODE_INHERIT
		$InteractionUI.visible = true
		$Otis.camera.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	launch_usec = Time.get_ticks_usec()-launch_usec
	world_restored.emit(issue)

func _resolve_start() -> String:
	if start_id == "@point":
		if not play_point.is_finite(): return "Choose a point on a supported floor."
		_start.origin = play_point
	elif not _test.is_empty():
		# Continue restores the verified transform, including posture, later.
		_start = Plan.frame(builder_doc,builder_doc.rooms[0].id)
	else:
		var selected := {}
		for it: Dictionary in builder_doc.items:
			if it.kind=="spawn" and (start_id=="" or it.id==start_id):
				selected=it
				break
		if selected.is_empty(): return "Choose an Otis start or a checked floor point."
		start_id = selected.id
		_start = Plan.pose(builder_doc,selected)
	if location_at(_start.origin+Vector3.UP*.01)==null: return "Start lies outside the mapped department."
	return ""

func _stage() -> void:
	var doc := builder_doc
	for warning in Library.issues(doc):
		if warning.blocking:
			_complete(warning.message)
			return
	if doc.rooms.is_empty():
		_complete("Draw a room before Play.")
		return
	_index_rooms()
	var issue := _resolve_start()
	if issue!="":
		_complete(issue)
		return
	$Otis.transform = _start
	var shell := Node3D.new()
	shell.name = "Shell"
	add_child(shell)
	builder_doors = Shell.build(shell,doc)
	if not _test.is_empty():
		issue = Checkpoint.stage_doors(self,doc,_test)
		if issue!="":
			_complete(issue)
			return
	_services()
	await get_tree().physics_frame
	if not is_inside_tree(): return
	builder_items = Kit.install(self,doc,not _test.is_empty())
	if builder_items.get("error") is String:
		_complete(builder_items.error)
		return
	if not wake_room.is_empty():
		# Hold the articles over the Jolt staging step. Only an explicit
		# floating start runs the power cycle. A floor test remains supported.
		wake = load("res://scripts/awakening/cycle.gd").new()
		wake.name = "Awakening"
		add_child(wake)
		wake.stage(self,wake_room)
	_install_terminal()
	await get_tree().physics_frame
	if not is_inside_tree(): return
	if _test.is_empty():
		issue = check_spawn(_start)
		if issue!="":
			_complete(issue)
			return
		$Otis.global_transform = _start.translated(Vector3.UP*.006)
	_ambient()
	WorldEntities.register_authored(self)
	if not _test.is_empty():
		issue = Checkpoint.restore(self,doc,_test)
	if issue.is_empty() and wake:
		issue = wake.begin(_test.get("wake",{}))
	_test.clear()
	_complete(issue)

func _index_rooms() -> void:
	for r: Dictionary in builder_doc.rooms:
		register_room(r.name,r.id,self,AABB(Vector3(-r.w*.5,-.08,-r.d*.5),Vector3(r.w,r.h+.08,r.d)))
		var room: FacilityRoom = rooms.back()
		if r.get("shape")=="cylinder":
			room.footprint = Plan.outline(builder_doc,r)
		if r.get("wake",false): wake_room=r
		room.transform = Plan.frame(builder_doc,r.id)
		room.sector = builder_doc.name
		room.set_meta("builder_room",true)
		_room_index[r.id] = room
		_opening_graph[r.id] = []
	for l: Dictionary in builder_doc.links:
		if l.b=="" or l.kind=="window": continue
		var t: Transform3D = Plan.portal(builder_doc,l)
		var thickness: float = Plan.get_record(builder_doc,l.a).t
		_portals.append({"inv":t.affine_inverse(),"box":AABB(Vector3(-l.w*.5,-.08,-thickness*.5-.001),Vector3(l.w,l.h+.08,thickness+.002)),"link":l})
		if l.kind not in ["door","opening"] or l.w<.85 or l.h<.85: continue
		for a in [l.a,l.b]:
			_opening_graph[a].append({"id":l.id,"to":l.b if a==l.a else l.a,"normal":t.basis.z if a==l.a else -t.basis.z,
				"center":t.origin+Vector3.UP*minf(1.65,l.h*.52)})

func location_at(point: Vector3) -> FacilityRoom:
	for room: FacilityRoom in rooms:
		if room.contains_point(point): return room
	for p: Dictionary in _portals:
		var at: Vector3 = p.inv*point
		if p.box.has_point(at): return _room_index[p.link.a if at.z<=0 else p.link.b]
	return null

func _services() -> void:
	administration = AdministrativeSession.new()
	add_child(administration)
	fastening = FasteningSystem.new()
	fastening.name = "FasteningSystem"
	add_child(fastening)
	fastening.bolt_failed.connect($InteractionUI.show_bolt_failure)
	fastening.set_visual_scale_percent($Otis.placement.mechanical_settings.values[MechanicalInteractionSettings.VISUAL_SCALE_KEY])
	scrap_supply = ScrapSupply.new()
	scrap_supply.name = "ScrapSupply"
	add_child(scrap_supply)
	equipment_bench = WorkshopEquipmentBench.new()
	equipment_bench.name = "EquipmentBench"
	equipment_bench.position = _start.origin
	$EngineeringTestHall.add_child(equipment_bench)
	machines = MachineNetwork.new(self)
	vehicle_drive = VehicleDrive.new()
	vehicle_drive.name = "VehicleDrive"
	add_child(vehicle_drive)
	vehicle_drive.configure(self)
	vehicle_operation = VehicleOperation.new()
	vehicle_operation.name = "VehicleOperation"
	add_child(vehicle_operation)
	vehicle_operation.configure(self)
	machines.capability_providers.append(vehicle_drive.describe_drive)
	machines.owner_for = vehicle_operation.control_owner
	optics = OemOptics.new()
	add_child(optics)
	optics.configure(self)
	robotics = RoboticsService.new()
	add_child(robotics)
	robotics.configure(self)
	machines.capability_providers.append(robotics.describe)
	fusion.configure(self)

func _install_terminal() -> void:
	for it: Dictionary in builder_doc.items:
		if it.kind!="terminal": continue
		var terminal := TerminalWorkstation.new()
		terminal.name = "Terminal"
		terminal.definition = preload("res://data/objects/terminal.tres")
		terminal.transform = Plan.pose(builder_doc,it).translated_local(Vector3(0,1.6,-.3))
		terminal.set_meta("design_id",it.id)
		add_child(terminal)
		terminal_session = TerminalInteraction.new()
		terminal_session.name = "TerminalInteraction"
		add_child(terminal_session)
		terminal_session.configure($Otis,terminal,administration,terminal.screen,terminal.view_anchor,terminal.display)
		terminal_session.active_changed.connect($InteractionUI.set_terminal_active)
		builder_items[it.id] = terminal
		break

func _ambient() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("#18282a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("#becdd2")
	env.environment.ambient_light_energy = .43
	add_child(env)
	var sound := FacilitySound.new()
	sound.name = "FacilityAudio"
	add_child(sound)
	sound.get_node("DeepVent").position = rooms[0].position+Vector3.UP*2
	sound.get_node("ServiceFeed").position = rooms.back().position+Vector3.UP*1.5
	aurora = AuroraProbe.new()
	aurora.name = "Aurora"
	aurora.position = _survey_start()
	add_child(aurora)
	aurora.transmission.connect($InteractionUI.show_transmission)
	aurora.following = true

func _survey_start() -> Vector3:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := SphereShape3D.new()
	shape.radius = .32
	query.shape = shape
	query.collision_mask = 19
	if wake and wake.air_start:
		for sign_x in [1.,-1.]:
			var pos := _start * Vector3(sign_x*1.12,1.4,-1.78)
			query.transform = Transform3D(Basis.IDENTITY,pos)
			if location_at(pos) and get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return pos
	for side in [1.,-1.]:
		for angle in [1.1,1.9,.5,2.8]:
			var point := _start.origin + Vector3(1.38*side,1.56,0).rotated(Vector3.UP,angle)
			query.transform = Transform3D(Basis.IDENTITY,point)
			if location_at(point) and get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return point
	return _start.origin+Vector3.UP*2.19

func check_spawn(t: Transform3D) -> String:
	var actor: OtisController = $Otis
	var body: CollisionShape3D = actor.get_node("CollisionShape3D")
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body.shape
	query.collision_mask = actor.collision_mask
	query.exclude = [actor.get_rid()]
	query.transform = (t*body.transform).translated(Vector3.UP*.006)
	var obstacle := space.intersect_shape(query,1)
	if not obstacle.is_empty():
		var target: Node = obstacle[0].collider
		while not target.has_meta("design_id") and target.get_parent()!=self and target.get_parent()!=null:
			target=target.get_parent()
		return "Start %s blocked at %.3f m by %s." % [start_id,t.origin.y,target.get_meta("design_id",target.name)]
	if wake and wake.air_start and _start.is_equal_approx(t):
		return ""
	query.motion = Vector3.DOWN*.025
	var cast := space.cast_motion(query)
	if cast[0]>=1: return "Start %s has no support at %.3f m." % [start_id,t.origin.y]
	for offset in [Vector3.ZERO,Vector3.RIGHT*.22,Vector3.LEFT*.22,Vector3.FORWARD*.22,Vector3.BACK*.22]:
		var from: Vector3 = t.origin+offset+Vector3.UP*.03
		var ray := PhysicsRayQueryParameters3D.create(from,from-Vector3.UP*.055,actor.collision_mask,[actor.get_rid()])
		var floor_hit := space.intersect_ray(ray)
		if floor_hit.is_empty() or not floor_hit.collider is StaticBody3D or floor_hit.normal.y < .98:
			return "Start %s needs level support at %.3f m. Check the landing." % [start_id,t.origin.y]
	return ""

## Resolve the next available portal, not an arbitrary point in a Hall.
func survey_target(position_now: Vector3, goal: Vector3, eye: Vector3) -> Vector3:
	var source := location_at(position_now)
	var dest := location_at(eye)
	if not source or not dest: return position_now
	if source==dest:
		return goal if location_at(goal)==dest else eye.lerp(position_now,.48)
	var queue := [source.room_id]
	var first := {source.room_id:{}}
	while queue.size():
		var next: String = queue.pop_front()
		for port: Dictionary in _opening_graph[next]:
			if first.has(port.to): continue
			var door: Node = builder_doors.get(port.id)
			if door and (not door.opened or door.moving): continue
			first[port.to] = port if next==source.room_id else first[next]
			if port.to==dest.room_id:
				var hop: Dictionary = first[port.to]
				var d: Vector3 = position_now - hop.center
				if d.slide(hop.normal).length()>.34 and d.dot(hop.normal)<-.55:
					return hop.center-hop.normal*.95
				return hop.center+hop.normal*1.1
			queue.append(port.to)
	return position_now

func world_status() -> String:
	return "BUILDER · SAVE TEST  /  F7\n" + builder_doc.name + "\n" + last_world_report

func save_world() -> String:
	if not world_ready: return "Wait for the department to finish loading."
	var state: Dictionary = Checkpoint.capture(self,builder_doc)
	var issue: String = Files.save_test(builder_doc,state,_previous_slot)
	if issue.is_empty(): _previous_slot = Files.slot_digest()
	last_world_report = "Builder test saved · F6 Edit · F8 Continue Test" if issue=="" else "Save Test refused · "+issue
	return last_world_report

func environmental_diagnostics() -> String:
	return "\nBUILDER  ·  %d spaces  ·  %d ports" % [rooms.size(),builder_doc.links.size()]
