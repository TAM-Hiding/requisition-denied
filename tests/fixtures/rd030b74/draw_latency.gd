extends SceneTree
## Optional paired trace. Run by absolute path on the imported parent and candidate.
class TestInput extends OtisLocomotion:
	func input_active() -> bool:
		return actor.controls_enabled

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := preload("res://scenes/facility.tscn").instantiate()
	world.enter_at_hall = true
	root.add_child(world)
	current_scene = world
	while not world.world_ready: await physics_frame
	for i in 15: await physics_frame
	var actor: OtisController = world.get_node("Otis")
	actor.locomotion.free()
	actor.locomotion = TestInput.new()
	actor.add_child(actor.locomotion)
	var eq := actor.equipment
	var transfer = eq.get("holster")
	var bench: WorkshopEquipmentBench = world.equipment_bench
	eq.workshop.wear(bench.packed_belt,true)
	for i in 5: await physics_frame
	for key in [KEY_2,KEY_1,KEY_3,KEY_1,KEY_4,KEY_1]:
		var prev := eq.held_item()
		var owner := -1
		for down in [true,false]:
			var e := InputEventKey.new()
			e.physical_keycode = key
			e.pressed = down
			root.push_input(e,true)
		for i in 70:
			if owner==-1 and eq.held_item()!=prev: owner=i
			if not transfer or not transfer.active():
				print("Key ",key-KEY_0," owner tick ",owner," ready tick ",i)
				break
			await physics_frame
	world.queue_free()
	await process_frame
	quit()
