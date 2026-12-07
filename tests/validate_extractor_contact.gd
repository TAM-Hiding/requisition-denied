extends SceneTree
## Real Facility housing, CharacterBody3D locomotion and probe flight.
class TestInput extends OtisLocomotion:
	func input_active() -> bool:
		return actor.controls_enabled

var failures := 0
var checks := 0
var contact: ExtractorContact
var fan: PlantSwitch
var outward: Vector3
var facility: Node3D

func _initialize() -> void: run.call_deferred()
func frames(n: int) -> void:
	for i in n: await physics_frame
func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func ray(local: Vector3, depth: float) -> Dictionary:
	var from := contact.to_global(local + Vector3.BACK * 0.75)
	var to := contact.to_global(local + Vector3.BACK * depth)
	return contact.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1))

func enter_disc(body: RigidBody3D) -> float:
	body.global_position = contact.to_global(Vector3(1.02, -0.48, 0.16))
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.sleeping = false
	var peak := 0.0
	for frame in 10:
		await physics_frame
		peak = maxf(peak, body.linear_velocity.dot(outward))
	return peak

func run() -> void:
	facility = preload("res://scenes/facility.tscn").instantiate()
	root.add_child(facility)
	current_scene = facility
	await frames(12)
	fan = facility.plant[&"extractor"]
	contact = fan.moving_part.get_parent().get_node("ExtractorContact")
	outward = contact.global_basis.z
	var actor: OtisController = facility.get_node("Otis")
	var old := actor.locomotion
	actor.remove_child(old)
	old.free()
	actor.locomotion = TestInput.new()
	actor.add_child(actor.locomotion)
	check(ray(Vector3(1.89,0,0),-0.16).get("collider") == contact.housing, "A ray meets the octagonal stationary housing")
	check(ray(Vector3.ZERO,0).get("collider") == contact.housing, "The front hub obstructs the central opening")
	check(ray(Vector3(0.95,0.4,0),0).get("collider") == contact.housing, "A stationary brace blocks its visible span")
	var paddle := Vector3(0.17,0.57,0).rotated(Vector3.BACK,0.16) * 1.80
	check(ray(paddle,-0.13).get("collider") == contact.blades, "An exposed stopped blade is real geometry")
	var pose := Transform3D(actor.global_basis, contact.to_global(Vector3(0,0.91,0.9)))
	check(actor.test_move(pose,-outward * 1.0), "Otis's actual capsule cannot jump through the fan rim")
	var wrench: InteractableObject = facility.get_node("Wrench")
	var idle := await enter_disc(wrench)
	check(contact._struck.is_empty() and idle < 0.25, "An idle rotor imparts no running impulse")
	wrench.global_position = actor.global_position + Vector3(1,0.1,0)
	fan.toggle_machine()
	await frames(170)
	check(fan.phase == PlantSwitch.Phase.RUNNING and contact.blades.collision_layer == 0,"The rotating paddles switch to the bounded swept region")
	var full := await enter_disc(wrench)
	check(full > 2.3 and full < 4.1 and contact._struck.has(wrench.get_instance_id()), "A running rotor deflects a loose physical article once")
	var probe: AuroraProbe = facility.aurora
	var kick := await enter_disc(probe)
	var spin := probe.angular_velocity.length()
	check(kick > 1.3 and spin > 0.05 and probe.recover_until > probe.age, "Aurora receives an off-centre blow and her existing recovery state activates")
	actor.global_position = contact.to_global(Vector3(0.6,-0.92,0.30))
	actor.velocity = Vector3.ZERO
	var player_peak := 0.0
	for i in 12:
		await physics_frame
		player_peak = maxf(player_peak, actor.velocity.dot(outward))
	check(player_peak > 2.8 and player_peak < 4.6, "Otis receives a bounded outward velocity and moves free of the sweep")
	fan.toggle_machine()
	await frames(175)
	var coast_speed := fan.speed
	var coasting := await enter_disc(wrench)
	check(coast_speed > 0.1 and coast_speed < 0.45 and coasting > 0.25 and coasting < full * 0.55,
		"Coasting blades impart less velocity than a full-speed rotor")
	await frames(120)
	check(fan.phase == PlantSwitch.Phase.OFF and contact.blades.collision_layer == 1 and probe.angular_velocity.length() < maxf(spin,2.0),
		"Paddles settle at the displayed angle and Aurora recovers without a flight-controller reset")
	print("Extractor samples loose/full=",full," coast=",coasting," Aurora=",kick," spin=",spin," Otis=",player_peak)
	facility.queue_free()
	await process_frame
	print("Extractor contact: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
