extends SceneTree

const FACILITY := preload("res://scenes/facility.tscn")
var checks := 0
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, description: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(description)
	return ok

func fresh() -> Node3D:
	var facility := FACILITY.instantiate()
	root.add_child(facility)
	current_scene = facility
	for index in 6:
		await physics_frame
	return facility

func run() -> void:
	var scene := await fresh()
	var eq: EquipmentController = scene.get_node("Otis").equipment
	var shop := eq.workshop
	var bench: WorkshopEquipmentBench = scene.equipment_bench
	check(shop.wear(bench.packed_belt, true).is_empty(), "Wear loaded physical belt")
	var bagged := bench.registry[bench.LARGE] as WorkshopWearable
	check(shop.detach(bagged, false).is_empty(), "Store detached loaded pouch in satchel")
	check(eq.store_world(scene.crane_remote).ok, "Store equipment outside the old checkpoint catalog")
	check(shop.assign(8, shop.thigh_socket).is_empty() and shop.assign(2, null).is_empty() and shop.choose(8).is_empty(), "Draw remapped tool with a return origin")
	var active := eq.held_item() as FasteningTool
	active.load_grade(1)
	var magazine_id := active.rounds[4].id
	var reserve_id := active.recovered[2].id
	var box := WorldEntities.resolve(scene, "RD017-TOOLS") as PhysicalContainer
	var shim := box.storage.records()[0]
	var arranged := shim.internal_pose.rotated_local(Vector3.UP, PI)
	shim.internal_pose = arranged
	box.set_opened(true)
	shim.body.definition.condition = "Marked for inspection"
	var generated: Array[String] = []
	var supply: ScrapSupply = scene.scrap_supply
	for recipe in supply.catalog:
		if recipe.recipe in ["angle_iron_320mm", "industrial_flat_20ft", "industrial_round_20ft", "industrial_w12x50_30ft", "industrial_casting_5t"]:
			var pose := Transform3D(Basis(Vector3.UP, 0.43), Vector3(0, 2, 8 + generated.size() * 4))
			var article := supply.create_article(recipe, supply.next_id, pose)
			article.linear_velocity = Vector3(0.4, -0.3, 0.1)
			article.angular_velocity = Vector3(0.01, 0.04, 0.06)
			generated.append(WorldEntities.id_for(article))
	check(generated.size() == 5, "All representative stock types come from catalog recipes")
	var spare := WorldEntities.resolve(scene, "RD016-SPAREW") as WorkshopWearable
	spare.queue_free()
	var data := WorldEntities.capture(scene)
	if not check(not data.has("issue"), "Capture complete Facility: " + str(data.get("issue",""))):
		quit(1)
		return
	data = JSON.parse_string(JSON.stringify(data, "", true, true))
	check(data.removed.has("RD016-SPAREW"), "Removed authored entity has a tombstone")
	check(WorldEntities.validate(data).is_empty(), "Validate actual JSON numeric representations")
	var invalid := data.duplicate(true)
	invalid.records.erase("RD016-GAUGE")
	check(not WorldEntities.validate(invalid).is_empty(), "Missing authored equipment is rejected before construction")
	invalid = data.duplicate(true)
	invalid.records["RD016-P2"].mass += 0.5
	check(not WorldEntities.validate(invalid).is_empty(), "Inconsistent gross container mass rejected before construction")
	invalid = data.duplicate(true)
	invalid.records.erase("RD018-AURORA")
	invalid.removed.append("RD018-AURORA")
	check(not WorldEntities.validate(invalid).is_empty(), "Removed compulsory Aurora probe rejected")
	invalid = data.duplicate(true)
	invalid.records["RD016-UNI"].source = []
	check(not WorldEntities.validate(invalid).is_empty(), "Malformed discriminator type rejected")
	invalid = data.duplicate(true)
	invalid.records[generated[0]].definition = "unknown_recipe"
	check(not WorldEntities.validate(invalid).is_empty(), "Unknown stock recipe rejected")
	invalid = data.duplicate(true)
	invalid.records["RD-OC01-REMOTE"].order = invalid.records["RD016-P2"].order
	check(not WorldEntities.validate(invalid).is_empty(), "Conflicting satchel slots rejected")
	invalid = data.duplicate(true)
	invalid.records["RD016-P2"].owner = "RD016-P2"
	check(not WorldEntities.validate(invalid).is_empty(), "Cyclic ownership rejected")
	invalid = data.duplicate(true)
	invalid.records["RD016-UNI"].ammo.rounds[0].id = magazine_id
	check(not WorldEntities.validate(invalid).is_empty(), "Duplicate magazine serial rejected")
	var unknown := RigidBody3D.new()
	scene.add_child(unknown)
	check(WorldEntities.capture(scene).has("issue"), "Unsupported loose rigid body rejects a save")
	unknown.queue_free()
	var duplicate := InteractableObject.new()
	duplicate.definition = active.definition
	scene.add_child(duplicate)
	check(WorldEntities.capture(scene).has("issue"), "Duplicate live object identity rejects a save")
	scene.queue_free()
	await process_frame
	scene = await fresh()
	eq = scene.get_node("Otis").equipment
	shop = eq.workshop
	var issue := WorldEntities.restore(scene, data)
	if not check(issue.is_empty(), "Restore complete ownership and generated articles: " + issue):
		quit(1)
		return
	box = WorldEntities.resolve(scene, "RD017-TOOLS")
	check(box.opened and box.storage.records()[0].internal_pose.is_equal_approx(arranged) and box.storage.items()[0].definition.condition == "Marked for inspection", "Toolbox preserves physical arrangement, condition and lid")
	var view := BagView.new()
	scene.get_node("InteractionUI").add_child(view)
	view.container = box.storage
	check(view.open().is_empty() and view.interior.proxies[box.storage.items()[0]].transform.is_equal_approx(arranged), "Reopening physical search uses the restored arrangement")
	view.close()
	view.queue_free()
	var pouch := WorldEntities.resolve(scene, "RD016-P2") as WorkshopWearable
	check(eq.container.contains(pouch) and pouch.storage.items()[0].definition.object_id == &"RD016-HAMMER" and eq.container.contains(scene.crane_remote), "Nested hammer and remote preserve satchel ownership")
	active = eq.held_item() as FasteningTool
	check(active != null and active.rounds[4].id == magazine_id and active.recovered[2].id == reserve_id and active.system.valid_round(active.rounds[4]), "Active magazine and reserve keep issued serials and grade")
	check(shop.hand_origin == shop.thigh_socket.storage and not shop.bindings.has(2) and shop.bindings.get(8) == shop.thigh_socket.definition.object_id, "Integrated socket origin and remapped key survive")
	for id in generated:
		var body := WorldEntities.resolve(scene, id) as InteractableObject
		check(body != null and body.get_meta(&"stock_recipe") == data.records[id].definition and body.global_transform.is_equal_approx(InventoryItem.parse_pose(data.records[id].pose)) and body.linear_velocity.is_equal_approx(Vector3(0.4,-0.3,0.1)), "Recreated catalog body preserves pose and motion: " + id)
	check(WorldEntities.resolve(scene, "RD016-SPAREW") == null and scene.scrap_supply.next_id == data.next_scrap_id, "Consumed article stays absent and next serial is preserved")
	check(shop.choose(8).is_empty() and shop.thigh_socket.storage.contains(active), "Restored active gun stows in the same socket")
	var before := WorldEntities.bodies(scene).size()
	issue = WorldEntities.restore(scene, data)
	check(issue.is_empty() and WorldEntities.bodies(scene).size() == before, "Repeat restore does not duplicate articles or nested items: " + issue)
	scene.queue_free()
	await process_frame
	print("World entities: %d checks, %d failures" % [checks, failures])
	quit(int(failures > 0))
