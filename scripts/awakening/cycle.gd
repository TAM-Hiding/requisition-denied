extends Node
## Own the power cycle at the same boundary as the 60 Hz controller. Only
## the authored start and a supported rest are durable states.
const Plan = preload("res://scripts/builder/plan.gd")
const Kit = preload("res://scripts/builder/kit.gd")
const Files = preload("res://scripts/builder/files.gd")
const WARNING_END := 726
var world
var actor: OtisController
var room: Dictionary
var motion
var service
var display
var air_start := false
var restored_gravity := false
var consumed := false
var ticks := 0
var transition := 0
var start := ""
var articles := {}
var _pending_save := false
var _save_at := 0
var _initial := false

func stage(owner_world: Node3D, settings: Dictionary) -> void:
	process_physics_priority = -90
	world = owner_world
	actor = world.get_node("Otis")
	room = settings
	start = world.start_id
	var spawn := Plan.get_record(world.builder_doc,start)
	air_start = spawn.get("floating",false) and spawn.get("room")==room.id
	transition = WARNING_END + roundi(room.get("window",8.)*Engine.physics_ticks_per_second)
	motion = load("res://scripts/awakening/motion.gd").new()
	add_child(motion)
	motion.setup(world,actor)
	motion.zero_g = air_start
	service = load("res://scripts/awakening/service.gd").new()
	add_child(service)
	service.setup(world,actor,motion)
	service.completed.connect(_after_service)
	for item in Kit.articles(world.builder_doc):
		var body: RigidBody3D = world.builder_items[item.id]
		articles[body] = [body.gravity_scale,body.linear_damp,body.angular_damp,body.can_sleep,item]
		body.gravity_scale = 0.

func _velocity(item: Dictionary) -> Vector3:
	return Plan.frame(world.builder_doc,item.room).basis * Vector3(item.get("vx",0.),item.get("vy",0.),item.get("vz",0.))

func begin(saved: Dictionary) -> String:
	if not saved.is_empty():
		start = saved.start
		if saved.has("links"):
			world.get_node("InteractionUI").probe_remote.restore_links(saved.links)
		air_start = not saved.gravity
		var issue: String = service.restore(saved.service)
		if issue!="": return issue
		if saved.gravity: motion.restore_settled()
	restored_gravity = not air_start
	consumed = restored_gravity
	if air_start:
		actor.velocity = _velocity(Plan.get_record(world.builder_doc,start))
		world.aurora.cognition.scripted_exchange = true
		world.aurora.set_goal("Observe","ICF-01",world.aurora.global_position,actor.camera.global_position)
		world.aurora.decision_at = WARNING_END/60.
		_initial = saved.is_empty() and Files.slot_digest()=="missing"
	for body: RigidBody3D in articles:
		var item: Dictionary = articles[body][4]
		if item.get("floating",false) and saved.is_empty():
			body.linear_velocity = _velocity(item)
			body.angular_velocity = Vector3(.026,.011,.019).rotated(Vector3.UP,item.yaw)
	_update_gravity()
	display = load("res://scripts/awakening/readout.gd").new()
	add_child(display)
	display.setup(self)
	return ""

func _weightless(node: Node3D) -> bool:
	if restored_gravity: return false
	var volume: FacilityRoom = world.location_at(node.global_position)
	return volume!=null and volume.room_id==room.id

func _update_gravity() -> void:
	motion.zero_g = _weightless(actor)
	for body: RigidBody3D in articles:
		if not is_instance_valid(body) or not body.is_inside_tree(): continue
		var original: Array = articles[body]
		var floating := _weightless(body)
		var target: float = 0. if floating else original[0]
		if body.gravity_scale!=target: body.gravity_scale=target
		var nap: bool = not floating and original[3]
		if body.can_sleep!=nap: body.can_sleep=nap
		var damp: float = 0. if floating else original[1]
		if body.linear_damp!=damp: body.linear_damp=damp
		var angular: float = 0. if floating else original[2]
		if body.angular_damp!=angular: body.angular_damp=angular
	var factor := 0. if _weightless(world.aurora) else 1.
	if world.aurora.gravity_scale!=factor: world.aurora.gravity_scale=factor

func _physics_process(_delta: float) -> void:
	if not world.world_ready: return
	if _initial:
		_initial = false
		world.save_world()
	ticks += 1
	if not restored_gravity:
		if ticks>=transition:
			restored_gravity=true
			FacilitySound.play(actor,&"switch",1.)
		_update_gravity()
	if not consumed and restored_gravity and motion.settled():
		consumed=true
		display.landing(not motion.failed.is_empty())
		_pending_save=true
		_save_at=ticks+24
	if _pending_save and ticks>=_save_at and refusal()=="":
		var result: String = world.save_world()
		_pending_save=false
		if "refused" in result: world.get_node("InteractionUI").show_feedback(result)
	display.tick()

func _after_service() -> void:
	_pending_save=true
	_save_at=ticks+1

func refusal() -> String:
	if service.busy: return "Finish the cartridge exchange first. Last checkpoint retained."
	if motion.gripping(): return "Release your grip on solid support. Last checkpoint retained."
	if ticks>0 and (not consumed or not motion.settled()):
		return "Wait for gravity and a steady landing. Last checkpoint retained."
	return ""

func snapshot() -> Dictionary:
	return {"room":room.id,"gravity":restored_gravity,"consumed":consumed,"start":start,"service":service.snapshot(),
		"links":world.get_node("InteractionUI").probe_remote.snapshot_links()}
