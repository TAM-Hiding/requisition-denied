extends SceneTree
## Run with --headless --fixed-fps 60. Timings exclude construction and warmup.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world:=Node3D.new()
	root.add_child(world)
	current_scene=world
	var supply:=ScrapSupply.new()
	var system:=FasteningSystem.new()
	world.add_child(supply)
	world.add_child(system)
	var ground:=StaticBody3D.new()
	var shape:=BoxShape3D.new()
	shape.size=Vector3(25,0.10,25)
	var collision:=CollisionShape3D.new()
	collision.shape=shape
	ground.add_child(collision)
	ground.position.y=-0.05
	world.add_child(ground)
	var definitions:={}
	for entry: Dictionary in supply.catalog:
		definitions[entry.recipe]=entry
	for index in 12:
		var position:=Vector3(2*(index%4)-3,0.009,2*(index/4)-2)
		var base:=supply.create_article(definitions.flat_plate_750mm,supply.next_id,Transform3D(Basis.IDENTITY,position))
		base.lock_rotation=false
		base.can_sleep=false
		system.sync_body_transform(base)
		for z: float in [-0.13,0,0.13]:
			var at:=position+Vector3(0,0.054,z)
			var rail:=supply.create_article(definitions.square_tube_750mm,supply.next_id,Transform3D(Basis.IDENTITY,at))
			system.sync_body_transform(rail)
			var issue:=system.install(system.create_round(FasteningTool.GRADES[1]),at+Vector3(0.23,0.051,0.039),Vector3.DOWN,0.15)
			if issue!="":
				push_error(issue)
				quit(1)
				return
		var plate:=supply.create_article(definitions.flat_plate_280mm,supply.next_id,
			Transform3D(Basis.IDENTITY,position+Vector3.UP*0.110))
		plate.lock_rotation=false
		plate.can_sleep=false
	for tick in 180:
		await physics_frame
	var results:=PackedFloat64Array()
	for batch in 5:
		var start:=Time.get_ticks_usec()
		for tick in 360:
			await physics_frame
		results.append((Time.get_ticks_usec()-start)/360000.0)
	results.sort()
	print("Twelve active three-rail frames plus loose plates, physics-frame ms ",results," median ",results[2])
	world.free()
	await process_frame
	quit()
