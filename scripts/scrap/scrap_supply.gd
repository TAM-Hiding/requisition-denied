class_name ScrapSupply
extends Node3D

const INDUSTRIAL_PAD := Vector3(0, 0, 9.5)
const INDUSTRIAL_PAD_WIDTH := 9.60
const INDUSTRIAL_PAD_DEPTH := 1.24
const DELIVERY_MASK := 1 | 2 | 16
const PROVENANCE := &"rd009_development_scrap"
const STOCK_SHADER := preload("res://data/materials/stock_steel.gdshader")
var catalog := ScrapCatalog.entries()
var vehicle_catalog := VehicleCatalog.entries()
var reference_building := false
var delivery := Vector3(-4.65, 0.18, 4.88)
var industrial_delivery_hall: Node3D
var next_id := 1

func dispense(index: int) -> InteractableObject:
	if index < 0 or index >= catalog.size():
		return null
	var entry := catalog[index]
	var industrial: bool = entry.get("industrial", false)
	var pose := Transform3D(Basis.IDENTITY, delivery)
	if industrial:
		if not is_instance_valid(industrial_delivery_hall) or industrial_pad_occupied():
			return null
		var center := INDUSTRIAL_PAD + Vector3.UP * (float(entry.size.y) * 0.5 + 0.05)
		pose = industrial_delivery_hall.global_transform * Transform3D(Basis.IDENTITY, center)
	var space := get_world_3d().direct_space_state
	for component: Array in entry.shapes:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = component[0]
		query.transform = pose * component[2]
		query.collision_mask = DELIVERY_MASK
		query.margin = 0.005
		if not space.intersect_shape(query, 1).is_empty():
			return null
	# Reserve the pad until the next physics frame can see the new shapes.
	if get_meta(&"last_dispense_frame", -1) == Engine.get_physics_frames():
		return null
	set_meta(&"last_dispense_frame", Engine.get_physics_frames())
	return create_article(entry, next_id, pose)

func dispense_vehicle(index: int) -> InteractableObject:
	if index < 0 or index >= vehicle_catalog.size() or not is_instance_valid(industrial_delivery_hall):
		return null
	if reference_building or industrial_pad_occupied() or get_meta(&"last_dispense_frame", -1) == Engine.get_physics_frames():
		return null
	var entry := vehicle_catalog[index]
	var bottom: float = entry.wheel_radius if entry.wheel_radius > 0 else 0.008
	var center := INDUSTRIAL_PAD + Vector3.UP * (bottom + 0.025)
	set_meta(&"last_dispense_frame", Engine.get_physics_frames())
	return create_article(entry, next_id, industrial_delivery_hall.global_transform * Transform3D(Basis.IDENTITY, center))

## Rebuild directly from the same stock recipe without dispensing at an occupied pad.
func create_article(entry: Dictionary, serial: int, pose: Transform3D) -> InteractableObject:
	var part: InteractableObject = VehicleModule.new() if entry.has("module_kind") else InteractableObject.new()
	part.name = "Scrap_%d" % serial
	part.definition = ObjectDefinition.new()
	part.definition.object_id = StringName("RD-SCRAP-%d" % serial)
	part.definition.display_name = entry.title
	part.definition.mass_kg = entry.mass
	part.definition.properties["inventory_icon"] = entry.icon
	part.definition.properties[&"center_of_mass_local"] = entry.get("center_of_mass", Vector3.ZERO)
	part.definition.mobility = ObjectDefinition.Mobility.MOVABLE
	part.definition.description = "%s %s." % [
		entry.get("description", "Rigid steel development stock."), dimensions(entry.size)]
	# Report one point to retain the individual exterior manifolds of the
	# compound section in Jolt. No contact monitor or event callbacks are needed.
	if entry.category in ["Round tubing", "Square tubing", "Angle iron"]:
		part.max_contacts_reported = 1
	part.set_meta(PROVENANCE, true)
	part.set_meta(&"stock_recipe", entry.recipe)
	next_id = maxi(next_id, serial + 1)
	var origin := pattern_origin(part.definition.object_id)
	if part is VehicleModule:
		part.configure(entry)
	for component: Array in entry.get("shapes", []):
		var collision := CollisionShape3D.new()
		collision.name = "CollisionShape3D" if part.get_child_count() == 0 else "StockCollider"
		collision.shape = component[0]
		collision.transform = component[2]
		part.add_child(collision, true)
		if component[1] != null:
			add_model(part, component[1], component[2], origin)
	if entry.has("mesh"):
		add_model(part, entry.mesh, Transform3D.IDENTITY, origin)
	# Use the same world parent as authored loose parts.
	part.transform = (get_parent() as Node3D).global_transform.affine_inverse() * pose
	get_parent().add_child(part)
	if entry.get("industrial", false):
		# Industrial articles are free bodies on delivery, including roll around bar stock.
		part.lock_rotation = false
	return part

func industrial_pad_occupied() -> bool:
	# Reserve the floor footprint too, including stock thinner than the delivery gap.
	var occupancy := BoxShape3D.new()
	occupancy.size = Vector3(INDUSTRIAL_PAD_WIDTH, 0.90, INDUSTRIAL_PAD_DEPTH)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = occupancy
	var center := INDUSTRIAL_PAD + Vector3.UP * 0.455
	query.transform = industrial_delivery_hall.global_transform * Transform3D(Basis.IDENTITY, center)
	query.collision_mask = DELIVERY_MASK
	query.margin = 0.001
	return not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


static func pattern_origin(id: StringName) -> Vector3:
	# Keep each coordinate small enough for stable interpolation on the
	# compatibility renderer. The same persisted ID always picks the same patch.
	var digest := String(id).sha256_text()
	return Vector3(digest.substr(0,4).hex_to_int(), digest.substr(4,4).hex_to_int(), digest.substr(8,4).hex_to_int()) / 1024.0

func add_model(part: InteractableObject, mesh: Mesh, pose: Transform3D, origin: Vector3) -> void:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	var finish := ShaderMaterial.new()
	finish.shader = STOCK_SHADER
	finish.set_shader_parameter("pattern_origin", origin)
	finish.set_shader_parameter("mesh_to_piece", pose)
	finish.set_shader_parameter("cast_finish", part.get_meta(&"stock_recipe") == "industrial_casting_5t")
	model.material_override = finish
	model.transform = pose
	part.add_child(model)

func clear_loose() -> int:
	var count := 0
	for part in get_parent().get_children():
		if part is InteractableObject and part.has_meta(PROVENANCE) and not part.is_queued_for_deletion() \
				and part.state == InteractableObject.State.WORLD and not part.fastened and not part.freeze:
			part.queue_free()
			count += 1
	return count

static func dimensions(size: Vector3) -> String:
	return "%.0f × %.0f × %.0f mm" % [size.x * 1000, size.y * 1000, size.z * 1000]
