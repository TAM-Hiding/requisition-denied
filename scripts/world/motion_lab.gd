extends Node3D
## Opt-in, transient stations. Keep the slab, hall layout and fixed anchor
## registry untouched. All task signs describe observations, never drive them.
const Trace := preload("res://scripts/ui/motion_trace.gd")
const ENTRY := 21.55
const SEAM := 18.288
const DUCT := 19.95
var stations: Node3D
var recorder: Trace
var request := 0
@onready var hall := get_parent()
@onready var world := hall.get_parent()

func _ready() -> void:
	process_physics_priority = 15
	set_physics_process(false)

func route(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	if recorder and recorder.enabled and event.is_action_pressed("locomotion_jump"):
		recorder._jump_edge = true
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	if key not in [KEY_F10,KEY_F11,KEY_F12] or event.alt_pressed or event.meta_pressed: return false
	if not world.get("world_ready") or get_viewport().gui_get_focus_owner() is LineEdit: return false
	var ui := world.get_node("InteractionUI")
	if not ui.application_focused or ui.menu_open or ui.active_station() or ui.inventory.active or ui.layout_editor.active or ui.container_search.visible: return false
	if key == KEY_F10:
		# Plain F10 belongs to the RD-024 grip fixture.
		if not event.ctrl_pressed: return false
		request = -1 if event.shift_pressed else 1
		set_physics_process(true)
	elif key == KEY_F11:
		if not recorder:
			recorder = Trace.new()
			recorder.name = "MotionTrace"
			add_child(recorder)
			recorder.setup(world)
		recorder.toggle()
		ui.show_feedback("Movement trace running · F12 export" if recorder.enabled else "Trace paused · F12 export")
	else:
		ui.show_feedback(recorder.save() if recorder else "Press F11 before reproducing the issue")
	return true

func _physics_process(_delta: float) -> void:
	set_physics_process(false)
	var issue := deploy() if request>0 else stow()
	request = 0
	world.get_node("InteractionUI").show_feedback(issue)

func _occupied() -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.94,2.58,1.93)
	q.shape = box
	q.transform = global_transform.translated_local(Vector3(-2,1.30,20.75))
	var exclude: Array[RID] = []
	if stations:
		for body: StaticBody3D in stations.find_children("*","StaticBody3D",true,false):
			exclude.append(body.get_rid())
	q.exclude = exclude
	var space := get_world_3d().direct_space_state
	if not space.intersect_shape(q,1).is_empty(): return true
	box.size = Vector3(1.88,2.58,1.84)
	q.transform = global_transform.translated_local(Vector3(0,1.30,DUCT-.75))
	return not space.intersect_shape(q,1).is_empty()

func stow() -> String:
	if not stations: return "Motion stations already clear"
	if _occupied(): return "Clear the stations before folding them away"
	stations.queue_free()
	stations = null
	return "Motion stations stowed"

func deploy() -> String:
	if stations:
		if _occupied(): return "Step clear before resetting the stations"
		stations.free()
		stations = null
	if _occupied(): return "Clear the centre-left floor under the mezzanine"
	stations = Node3D.new()
	stations.name = "Stations"
	add_child(stations)
	# Continuous top and wall face. Painted lines have no collision.
	_part("Bench",Vector3(1.68,.10,.74),Vector3(-4,1.,ENTRY-.37),hall.flange)
	for side in [-1.,1.]:
		_part("Stand",Vector3(.12,.95,.59),Vector3(-4+.68*side,.475,ENTRY-.37),hall.steel)
		_part("Portal",Vector3(.10,1.02,1.50),Vector3(.81*side,.51,DUCT-.75),hall.dado)
	_part("Wall",Vector3(1.6,2.11,.16),Vector3(-2,1.055,ENTRY-.08),hall.dado)
	_part("Duct",Vector3(1.72,.16,1.50),Vector3(0,1.10,DUCT-.75),hall.flange)
	for x in [-4.,-2.,0.]:
		var at := ENTRY if x!=0. else DUCT
		var h := 1. if x==-4. else (1.24 if x==-2. else 1.17)
		hall.box(stations,"Stripe",Vector3(1.50,.035,.004),Vector3(x,h,at+.001),hall.amber)
		hall.box(stations,"ToeLine",Vector3(1.42,.003,.035),Vector3(x,.002,at+(.36 if x!=0. else 1.58)),hall.amber)
	# Rail keeps the surface signs above the contact zones.
	_part("Header",Vector3(3.78,.38,.09),Vector3(-3,2.30,ENTRY-.06),hall.steel)
	_sign("01   LOOK DOWN + PAUSE\nPalm rests   /   Draw clears edge",-4,2.30,ENTRY)
	_sign("02   FACE THE WALL\nPalm meets stripe   /   Step away",-2,2.30,ENTRY)
	_sign("03   HOLD ALT + CRAWL\nStand beyond beam",0,1.1,DUCT+.008)
	_sign("04   CROSS JOINT + TURN\nFeet settle   /   F11 to inspect",0,1.1,DUCT-1.515,PI)
	# Mark the existing visual expansion joint. Leave its single collider intact.
	for x in [-1.55,1.55]:
		hall.box(stations,"Seam",Vector3(.34,.004,.08),Vector3(x,.002,SEAM),hall.amber)
	return "Motion stations ready · Walk under the mezzanine, then face the entrance"

func _part(title: String, size: Vector3, at: Vector3, surface: Material) -> void:
	var part: StaticBody3D = hall.box(stations,title,size,at,surface,true)
	part.set_meta(&"no_fasteners",true)

func _sign(caption: String, x: float, y: float, z: float, angle := 0.) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.font_size = 28 if x==0. else 36
	sign.pixel_size = .0026
	sign.modulate = Color("f4f2d9")
	sign.outline_size = 5
	sign.position = Vector3(x,y,z)
	sign.rotation.y = angle
	stations.add_child(sign)
