class_name ScrapSupply
extends Node3D

signal delivered(part: InteractableObject)

const INDUSTRIAL_PAD := Vector3(0, 0, 9.5)
const INDUSTRIAL_PAD_WIDTH := 9.60
const INDUSTRIAL_PAD_DEPTH := 1.40
const MAX_QUANTITY := 12
const RACK_SIZE := Vector2(1.64,0.62)
const PROVENANCE := &"rd009_development_scrap"
const STOCK_SHADER := preload("res://data/materials/stock_steel.gdshader")
const EquipmentStock := preload("res://scripts/inventory/machine_module.gd")
var equipment_catalog := EquipmentStock.entries()
var catalog := ScrapCatalog.entries()
var vehicle_catalog := VehicleCatalog.entries()
var oem_catalog := OemCatalog.entries()
var reference_building := false
var delivery := Vector3(-4.65, 0.18, 4.88)
var industrial_delivery_hall: Node3D
var next_id := 1
var _vehicle_profiles := {}

func delivery_modes(index: int, vehicle := false) -> PackedStringArray:
	var entries := vehicle_catalog if vehicle else catalog
	if index < 0 or index >= entries.size():
		return []
	var entry := entries[index]
	var modes := PackedStringArray(["single"])
	if vehicle or not entry.get("industrial",false):
		modes.append("loose")
		if not vehicle and DeliverySkid.supports(entry):
			modes.append("pallet")
	return modes

func dispense(index: int) -> InteractableObject:
	var request := request_delivery(index)
	return request.parts[0] if request.ok else null

func dispense_probe() -> ObservationProbe:
	if busy() or not fits_world_limit(1): return null
	var finder := search(true)
	if finder == null or finder.congested: return null
	var entry := ObservationProbe.recipe()
	var profile := contact_profile(entry)
	var site := finder.find_site(profile.bounds,0.065,[0.0],profile.shapes)
	if site.is_empty(): return null
	set_meta(&"last_dispense_frame",Engine.get_physics_frames())
	var probe := create_article(entry,next_id,site.pose) as ObservationProbe
	delivered.emit(probe)
	return probe

func dispense_vehicle(index: int) -> InteractableObject:
	var request := request_delivery(index,1,"single",true)
	return request.parts[0] if request.ok else null

func dispense_oem(index: int) -> InteractableObject:
	var request := request_oem(index)
	return request.parts[0] if request.ok else null

func request_equipment(index: int) -> Dictionary:
	if busy(): return rejected("REQUEST ALREADY PROCESSING")
	if index < 0 or index >= equipment_catalog.size(): return rejected("INVALID EQUIPMENT")
	if not fits_world_limit(1): return rejected("FACILITY ARTICLE LIMIT REACHED")
	return _deliver(equipment_catalog[index],1,"single",true)

func request_oem(index: int) -> Dictionary:
	if busy():
		return rejected("REQUEST ALREADY PROCESSING")
	if index < 0 or index >= oem_catalog.size():
		return rejected("INVALID OEM PRODUCT")
	if not fits_world_limit(1):
		return rejected("FACILITY ARTICLE LIMIT REACHED")
	return _deliver(oem_catalog[index],1,"single",true)

func rejected(reason: String, probes := 0) -> Dictionary:
	return {"ok":false,"error":reason,"parts":[],"pallet":null,"probes":probes}

func fits_world_limit(count: int) -> bool:
	if next_id+count > WorldEntitySchema.MAX_ID:
		return false
	var authored: Dictionary = get_parent().get_meta(WorldEntities.AUTHORED,{})
	if next_id+count+authored.size() <= WorldEntitySchema.MAX_ENTITIES:
		return true
	# Serial numbers are never recycled. Count remaining live articles only
	# when a world is old enough to have approached the file format's limit.
	return WorldEntities.bodies(get_parent()).size()+count <= WorldEntitySchema.MAX_ENTITIES

func busy() -> bool:
	return reference_building or get_meta(&"last_dispense_frame",-1) == Engine.get_physics_frames()

func search(hall: bool) -> DeliverySearch:
	if hall:
		if not is_instance_valid(industrial_delivery_hall):
			return null
		var at := industrial_delivery_hall.global_transform.translated_local(INDUSTRIAL_PAD)
		return DeliverySearch.new(get_world_3d(),at,Vector2(INDUSTRIAL_PAD_WIDTH,INDUSTRIAL_PAD_DEPTH))
	return DeliverySearch.new(get_world_3d(),Transform3D(Basis.IDENTITY,Vector3(delivery.x,0,delivery.z)),RACK_SIZE)

func request_delivery(index: int, quantity := 1, mode := "single", vehicle := false) -> Dictionary:
	if busy():
		return rejected("REQUEST ALREADY PROCESSING")
	if mode not in delivery_modes(index,vehicle) or quantity < 1 or quantity > MAX_QUANTITY or (mode == "single" and quantity != 1):
		return rejected("UNSUPPORTED DELIVERY OR QUANTITY")
	if not fits_world_limit(quantity+int(mode == "pallet")):
		return rejected("FACILITY ARTICLE LIMIT REACHED")
	var entry := vehicle_catalog[index] if vehicle else catalog[index]
	return _deliver(entry,quantity,mode,vehicle)

func _deliver(entry: Dictionary, quantity: int, mode: String, vehicle: bool) -> Dictionary:
	var hall: bool = vehicle or mode != "single" or entry.get("industrial",false)
	var finder := search(hall)
	if finder == null:
		return rejected("DELIVERY AREA UNAVAILABLE")
	if finder.congested:
		return rejected("DELIVERY AREA TOO CONGESTED",finder.probes)
	var rows: Array[Dictionary] = []
	if mode == "pallet":
		rows = plan_pallet(finder,entry,quantity)
	else:
		var profile := contact_profile(entry)
		var bounds: AABB = profile.bounds
		var y := -bounds.position.y + (0.025 if vehicle or mode == "loose" else 0.05)
		if not hall:
			y = maxf(delivery.y,-bounds.position.y+0.005)
		for i in quantity:
			var headings: Array = [0.0,PI/2.0,PI/12.0,-PI/12.0]
			if mode == "loose" and i % 3:
				headings.push_front(deg_to_rad(5.0 if i%3 == 1 else -5.0))
			var site := finder.find_site(bounds,y,headings,profile.shapes)
			if site.is_empty():
				break
			rows.append({"entry":entry,"pose":site.pose})
	if rows.size() != quantity + int(mode == "pallet"):
		return rejected("BULK DELIVERY REQUIRES ADDITIONAL CLEARANCE" if mode != "single" else "DELIVERY AREA FULL",finder.probes)
	# No physics tick or input callback runs between preflight and commit.
	set_meta(&"last_dispense_frame",Engine.get_physics_frames())
	var parts: Array[InteractableObject] = []
	var pallet: InteractableObject
	for row in rows:
		var body := create_article(row.entry,next_id,row.pose)
		if mode != "single":
			body.lock_rotation = false
		if mode == "pallet" and pallet == null:
			pallet = body
		else:
			parts.append(body)
	for part in parts:
		delivered.emit(part)
	return {"ok":true,"error":"","parts":parts,"pallet":pallet,"probes":finder.probes}

func plan_pallet(finder: DeliverySearch, entry: Dictionary, quantity: int) -> Array[Dictionary]:
	var rows := DeliverySkid.plan(entry,quantity)
	if rows.is_empty():
		return []
	var envelope: AABB
	for row: Dictionary in rows:
		var bounds: AABB = row.pose*contact_profile(row.entry).bounds
		envelope = envelope.merge(bounds) if envelope.has_volume() else bounds
	var site := finder.find_site(envelope,0.0,[0.0,PI/2.0])
	if site.is_empty():
		return []
	for row: Dictionary in rows:
		row.pose = site.pose*row.pose
	return rows

func contact_profile(entry: Dictionary) -> Dictionary:
	if not entry.has("module_kind"):
		var offset := Vector3(0,.008,-.015) if entry.recipe=="equip_tool" else Vector3.ZERO
		return {"bounds":AABB(offset-entry.size*0.5,entry.size),"shapes":entry.shapes}
	if entry.has("bounds"):
		return {"bounds":entry.bounds,"shapes":[]}
	if not _vehicle_profiles.has(entry.recipe):
		# Sample the module's real chassis, axle and casing once per recipe.
		var module := VehicleModule.new()
		module.configure(entry)
		var bounds: AABB
		for child in module.get_children():
			if child is CollisionShape3D:
				var own: AABB = child.transform*child.shape.get_debug_mesh().get_aabb()
				bounds = bounds.merge(own) if bounds.has_volume() else own
		module.free()
		# Keep the volume between the hub, yoke and flange clear of other cargo.
		_vehicle_profiles[entry.recipe] = {"bounds":bounds,"shapes":[]}
	return _vehicle_profiles[entry.recipe]

func reserve_reference(member_count: int) -> Dictionary:
	if busy():
		return rejected("REQUEST ALREADY PROCESSING")
	if not fits_world_limit(member_count):
		return rejected("FACILITY ARTICLE LIMIT REACHED")
	var finder := search(true)
	if finder == null:
		return rejected("DELIVERY AREA UNAVAILABLE")
	if finder.congested:
		return rejected("DELIVERY AREA TOO CONGESTED",finder.probes)
	var bounds := AABB(Vector3(-0.50,0.003,-0.69),Vector3(1.0,1.22,1.38))
	var site := finder.find_site(bounds,0.0,[0.0,PI/2.0])
	if site.is_empty():
		return rejected("MOVE VEHICLE OR STOCK TO CLEAR REFERENCE JIG",finder.probes)
	set_meta(&"last_dispense_frame",Engine.get_physics_frames())
	return {"ok":true,"pose":site.pose}

## Rebuild directly from the same stock recipe without dispensing at an occupied pad.
func create_article(entry: Dictionary, serial: int, pose: Transform3D) -> InteractableObject:
	var part: InteractableObject
	if entry.recipe == "equip_tool":
		var facility := get_parent() as Node3D
		var tool: FasteningTool = facility.make_uni_bolt(StringName("RD-SCRAP-%d" % serial),"Scrap_%d" % serial,facility,Vector3.ZERO,true)
		tool.set_meta(PROVENANCE,true)
		tool.set_meta(&"no_fasteners",true)
		tool.set_meta(&"stock_recipe",entry.recipe)
		tool.global_transform = pose
		tool.lock_rotation = false
		next_id = maxi(next_id,serial+1)
		return tool
	if entry.recipe == "equip_rail":
		part = EquipmentStock.RAIL.new()
	elif entry.category == "Equipment":
		part = EquipmentStock.new()
		part.system = get_parent().fastening
	elif entry.recipe == "op01":
		part = ObservationProbe.new()
	elif entry.has("module_kind"):
		part = VehicleModule.new()
	else:
		part = InteractableObject.new()
	part.name = "Scrap_%d" % serial
	part.definition = ObjectDefinition.new()
	part.definition.object_id = StringName("RD-SCRAP-%d" % serial)
	part.definition.display_name = entry.title
	part.definition.mass_kg = entry.mass
	part.definition.properties["inventory_icon"] = entry.icon
	part.definition.properties[&"center_of_mass_local"] = entry.get("center_of_mass", Vector3.ZERO)
	part.definition.mobility = ObjectDefinition.Mobility.MOVABLE
	if part is ObservationProbe:
		part.definition.mobility = ObjectDefinition.Mobility.CARRYABLE
	part.definition.description = "%s %s." % [
		entry.get("description", "Rigid steel development stock."), dimensions(entry.size)]
	# Report one point to retain the individual exterior manifolds of the
	# compound section in Jolt. No contact monitor or event callbacks are needed.
	if entry.category in ["Round tubing", "Square tubing", "Angle iron"] or entry.recipe == DeliverySkid.ID:
		part.max_contacts_reported = 1
	# A plate is one box when loose. Its thin upper face needs separate
	# contacts when combined with other shapes on a fabricated chassis.
	if entry.category == "Flat plate":
		part.set_meta(FasteningSystem.SUPPORT_FACE,true)
	part.set_meta(PROVENANCE, true)
	part.set_meta(&"stock_recipe", entry.recipe)
	next_id = maxi(next_id, serial + 1)
	var origin := pattern_origin(part.definition.object_id)
	if part is VehicleModule:
		part.configure(entry)
	for component: Array in entry.get("shapes", []):
		var collision := CollisionShape3D.new()
		collision.name = "CollisionShape3D" if part.get_child_count() == 0 else "StockCollider"
		collision.shape = component[0].duplicate() if entry.category=="Equipment" else component[0]
		collision.transform = component[2]
		part.add_child(collision, true)
		if component[1] != null:
			add_model(part, component[1], component[2], origin)
	if entry.category=="Equipment": EquipmentStock.decorate(part,entry)
	if entry.recipe == DeliverySkid.ID:
		DeliverySkid.mark_lift_points(part)
	if entry.has("mesh"):
		add_model(part, entry.mesh, Transform3D.IDENTITY, origin)
	# Use the same world parent as authored loose parts.
	part.transform = (get_parent() as Node3D).global_transform.affine_inverse() * pose
	get_parent().add_child(part)
	if entry.get("industrial", false):
		# Industrial articles are free bodies on delivery, including roll around bar stock.
		part.lock_rotation = false
	return part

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
			if part.has_meta(&"machine_module"):
				if part is WorkshopWearable and not part.mounts.is_empty(): continue
				if part is PhysicalContainer and (not part.storage.items().is_empty() or not part.rounds.is_empty()): continue
			if part.has_meta(&"oem_rig") and part.get_meta(&"oem_rig").joints.any(
					func(link): return link.fastened or link.freeze or link.has_meta(CraneRigging.ATTACHED_META)):
				continue
			part.queue_free()
			count += 1
	return count

static func dimensions(size: Vector3) -> String:
	return "%.0f × %.0f × %.0f mm" % [size.x * 1000, size.y * 1000, size.z * 1000]
