class_name VehicleReference
extends RefCounted
## The delivery jig holds parts in contact just long enough to perform the same
## surface probes and bolt installations as the handheld Uni-Bolt.
const DECK_Y := 0.399
const MODULE_Y := DECK_Y + 0.017
const AXLE_Y := DECK_Y - 0.219
const WHEEL_X := 0.28
const WHEEL_Z := 0.431
var supply: ScrapSupply
var system: FasteningSystem
var datum: Transform3D
var recipes := {}
var parts: Array[InteractableObject] = []
var holes: Array[Dictionary] = []
var installed: Array[InstalledFastener] = []

static func build(source: ScrapSupply) -> Dictionary:
	var jig := VehicleReference.new()
	return jig.assemble(source)

func make_part(recipe: String, offset: Vector3, orientation := Basis.IDENTITY) -> InteractableObject:
	var article := supply.create_article(recipes[recipe],supply.next_id,datum*Transform3D(orientation,offset))
	article.lock_rotation = false
	system.sync_body_transform(article)
	parts.append(article)
	return article

func drill(first: InteractableObject, second: InteractableObject, origin: Vector3) -> void:
	holes.append({"a":first,"b":second,"origin":datum*origin})

func assemble(source: ScrapSupply) -> Dictionary:
	supply = source
	if supply.reference_building or not is_instance_valid(supply.industrial_delivery_hall) or supply.industrial_pad_occupied() or supply.get_meta(&"last_dispense_frame",-1) == Engine.get_physics_frames():
		return {"ok":false,"error":"Clear the Engineering Test Hall delivery pad first."}
	system = supply.get_parent().get("fastening") as FasteningSystem
	if system == null:
		return {"ok":false,"error":"Uni-Bolt service unavailable."}
	datum = supply.industrial_delivery_hall.global_transform * Transform3D(Basis.IDENTITY,ScrapSupply.INDUSTRIAL_PAD)
	var box := BoxShape3D.new()
	box.size = Vector3(1.0,1.22,1.38)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = datum.translated_local(Vector3.UP*0.615)
	query.collision_mask = ScrapSupply.DELIVERY_MASK
	if not supply.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		return {"ok":false,"error":"Reference jig clearance obstructed."}
	supply.reference_building = true
	supply.set_meta(&"last_dispense_frame",Engine.get_physics_frames())
	for entry: Dictionary in supply.catalog + supply.vehicle_catalog:
		recipes[entry.recipe] = entry
	var plates: Array[InteractableObject] = []
	var wheels: Array[InteractableObject] = []
	var eyes: Array[InteractableObject] = []
	var spine := make_part("flat_bar_1250mm",Vector3(0,DECK_Y-0.018,0),Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP))
	for z: float in [-WHEEL_Z,0.0,WHEEL_Z]:
		var plate := make_part("flat_plate_750mm",Vector3(0,DECK_Y,z))
		plates.append(plate)
		drill(plate,spine,Vector3(0.017,DECK_Y+0.014,z+0.08))
		if z == 0:
			continue
		for x: float in [-WHEEL_X,WHEEL_X]:
			var recipe := "veh_wheel_1_left" if signf(x) == signf(z) else "veh_wheel_1_right"
			var wheel := make_part(recipe,Vector3(x,AXLE_Y,z))
			wheels.append(wheel)
			drill(plate,wheel,Vector3(x,DECK_Y+0.014,z+0.038))
	var seat := make_part("veh_seat",Vector3(0,MODULE_Y,0))
	drill(seat,plates[1],Vector3(-0.175,MODULE_Y+0.025,-0.158))
	var battery := make_part("veh_battery_1",Vector3(-0.169,MODULE_Y,-WHEEL_Z))
	drill(battery,plates[0],Vector3(-0.298,MODULE_Y+0.028,-WHEEL_Z))
	var cluster := make_part("veh_cluster",Vector3(0.149,MODULE_Y,-WHEEL_Z))
	drill(cluster,plates[0],Vector3(0.257,MODULE_Y+0.028,-WHEEL_Z))
	for x: float in [-0.284,0.284]:
		var eye_z := -0.03
		var eye := make_part("veh_eye",Vector3(x,MODULE_Y,eye_z))
		eyes.append(eye)
		drill(eye,plates[1],Vector3(x+0.055,MODULE_Y+0.026,eye_z-0.033))
	var down := datum.basis * Vector3.DOWN
	for hole in holes:
		var hit := system.probe(hole.origin,down,0.14)
		var issue: String = hit.issue
		if issue.is_empty() and (hit.a != hole.a or hit.b != hole.b):
			issue = "Unexpected material at %s / %s" % [hole.a.definition.display_name,hole.b.definition.display_name]
		if issue.is_empty():
			var bolt := system.create_round(FasteningTool.GRADES[1])
			issue = system.install(bolt,hole.origin,down,0.14)
			if issue.is_empty():
				installed.append(bolt)
		if not issue.is_empty():
			for i in range(installed.size()-1,-1,-1):
				system.remove(installed[i])
			for part in parts:
				part.queue_free()
			supply.reference_building = false
			return {"ok":false,"error":"%s / %s: %s" % [hole.a.definition.display_name,hole.b.definition.display_name,issue]}
	supply.reference_building = false
	return {"ok":true,"error":"","parts":parts,"cluster":cluster,"seat":seat,"wheels":wheels,
		"batteries":[battery],"plates":plates,"eyes":eyes,"spine":spine}
