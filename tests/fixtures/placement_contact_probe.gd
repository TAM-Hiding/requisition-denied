extends SceneTree
## Operator diagnostic. Prints signed surface gaps in millimetres.
## godot --headless --fixed-fps 60 --script tests/fixtures/placement_contact_probe.gd

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for tick in count:
		await physics_frame

func bottom(item: PlacementClearance) -> float:
	var lowest := INF
	for shape: CollisionShape3D in item.shapes:
		var vertices: PackedVector3Array = shape.shape.get_debug_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex: Vector3 in vertices:
			lowest = minf(lowest, (shape.global_transform * vertex).y)
	return lowest

func sample(supply: ScrapSupply, part_index: int, surface: Transform3D) -> void:
	var stock := supply.dispense(part_index)
	if stock == null:
		push_error("Delivery obstructed for %s" % supply.catalog[part_index].title)
		return
	var clearance := PlacementClearance.new()
	if not clearance.configure(stock):
		push_error("Unsupported stock clearance shape.")
		stock.queue_free()
		return
	var roll := 0.0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--roll-deg="):
			roll = arg.trim_prefix("--roll-deg=").to_float()
	surface.basis = surface.basis.rotated(surface.basis.x, deg_to_rad(roll))
	var half_height: float = supply.catalog[part_index].size.y * 0.5
	var start := surface.translated(Vector3.UP * (half_height + 0.07))
	if not is_zero_approx(roll):
		# The rotated section may exceed its original half-height.
		for part in clearance.shapes:
			var bounds := Transform3D(surface.basis, Vector3.ZERO) * part.transform * part.shape.get_debug_mesh().get_aabb()
			start.origin.y = maxf(start.origin.y, surface.origin.y - bounds.position.y + 0.07)
	var preview := clearance.slide(start, Vector3.DOWN * 0.20)
	var tangent := surface.basis.x
	var slide := clearance.slide(preview, tangent * 0.23 + Vector3.DOWN * 0.08)
	stock.freeze = true
	stock.global_transform = preview
	await frames(4)
	var held := bottom(clearance) - surface.origin.y
	stock.lock_rotation = false
	stock.freeze = false
	stock.linear_velocity = Vector3.ZERO
	stock.angular_velocity = Vector3.ZERO
	stock.sleeping = false
	var lowest := INF
	for tick in 420:
		await physics_frame
		lowest = minf(lowest, bottom(clearance) - surface.origin.y)
	print("%s | held %.2f | slide %.2f | lowest %.2f | final %.2f" % [supply.catalog[part_index].title,
		held * 1000, tangent.dot(slide.origin - preview.origin) * 1000, lowest * 1000,
		(bottom(clearance) - surface.origin.y) * 1000])
	stock.queue_free()
	await frames(3)

func run() -> void:
	var facility := preload("res://scenes/facility.tscn").instantiate()
	facility.enter_at_hall = true
	root.add_child(facility)
	current_scene = facility
	await frames(10)
	var table: LayoutPlaceholder
	for fixture: LayoutPlaceholder in facility.get_node("InteractionUI").layout_editor.workspace.items.values():
		if fixture._type == "fabrication_table_long":
			table = fixture
			break
	if table == null:
		push_error("Approved layout did not produce the long fabrication table.")
		quit(1)
		return
	var top := table.to_global(Vector3.UP * table._base_size.y)
	var supply := facility.scrap_supply as ScrapSupply
	for support: Vector3 in [top, Vector3(2, 0, 9)]:
		var ray := PhysicsRayQueryParameters3D.create(support + Vector3.UP * 0.40, support + Vector3.DOWN * 0.30, 1)
		var hit := table.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or Vector3(hit.position).distance_to(support) > 0.001:
			push_error("Unexpected support contact at %s." % support)
			quit(1)
			return
		print("Surface at ", hit.position, " · ", hit.collider.name)
		for i in supply.catalog.size():
			if supply.catalog[i].title in ["Small flat plate", "Short square tubing", "Short round tubing", "Flat Bar — 20 ft"]:
				await sample(supply, i, Transform3D(table.global_basis, support))
	facility.queue_free()
	await process_frame
	quit()
