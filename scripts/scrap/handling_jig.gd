extends "res://scripts/vehicles/vehicle_reference.gd"
## Development orders use ordinary articles, probing, crane controls and ownership.
const LABELS := ["A · Suspended cart", "B · Heavy stock and LD-3 pair",
	"C · Mating surfaces", "D · Powered service biped", "E · Unsolicited Supervisor",
	"F · Mantis", "G · Department of Clearance", "H · Lunchbox", "I · Existential Crisis",
	"J · Loaded LD-3", "K · Engineering · grip load", "L · Engineering · tool fit",
	"M · Service carrier","N · Walking work bay","O · Wayfarer Sprint","P · Live battery exchange",
	"Q · OEM service department","R · Loadmaster carrier","S · Grapple lane","T · Loadmaster walker"]

func order(source: ScrapSupply, id: int) -> Dictionary:
	if id == 16: return preload("res://scripts/scrap/service_department.gd").order(source)
	if id in [17,19]: return preload("res://scripts/scrap/fork_carrier.gd").order(source,id==19)
	if id == 18: return preload("res://scripts/scrap/grapple_bay.gd").order(source)
	if id == 15:
		return preload("res://scripts/scrap/power_carrier.gd").order(source)
	if id == 14:
		return preload("res://scripts/scrap/walking_bay.gd").sprint_order(source)
	if id == 13:
		return preload("res://scripts/scrap/walking_bay.gd").new().order(source)
	if id == 12:
		return preload("res://scripts/scrap/service_carrier.gd").new().order(source)
	if id == 9:
		return preload("res://scripts/robotics/loaded_biped.gd").assemble(source)
	if id == 10:
		return preload("res://scripts/scrap/climbing_jig.gd").new().order(source)
	if id == 11:
		return preload("res://scripts/scrap/service_jig.gd").new().order(source)
	if id >= 5 and id <= 8:
		return preload("res://scripts/scrap/shop_collection.gd").new().order_design(source,id-5)
	if id == 4:
		return preload("res://scripts/scrap/unsolicited_supervisor.gd").new().order(source)
	if id == 3:
		return OemPlatform.assemble(source,15)
	if id < 0 or id > 2: return source.rejected("Unknown jig.")
	if source.busy(): return source.rejected("Request already processing.")
	if not source.fits_world_limit([17,5,6][id]): return source.rejected("Facility article limit reached.")
	supply = source
	system = source.get_parent().fastening
	var crane: BridgeCrane = source.get_parent().overhead_crane
	var search := source.search(true)
	if search == null: return source.rejected("Hall unavailable.")
	var footprint := Vector3(4.5,.7,1.2) if id == 1 else Vector3(2.2,.6,1.25)
	if id == 0:
		if crane.rigged_body() != null: return source.rejected("OC-01 already rigged.")
		if not crane.maintenance.motion_allowed(&"hoist",1): return source.rejected("Service OC-01 hoist first.")
		# Reserve the floor under the default outlet. Never reposition a live hook.
		var floor_pose := source.industrial_delivery_hall.global_transform.translated_local(Vector3(-1.5,0,8))
		var hook := floor_pose.affine_inverse()*crane.hook_attachment().origin
		if Vector2(hook.x,hook.z).length() > .35 or hook.y < 2.6 or hook.y > 5.58:
			return source.rejected("Return OC-01 to X −1.5, Z 8, hook height 3–5.75 m.")
		search = DeliverySearch.new(source.get_world_3d(),floor_pose,Vector2(1.3,1.6))
		footprint = Vector3(1.2,2.45,1.5)
	var site := search.find_site(AABB(Vector3(-footprint.x*.5,0,-footprint.z*.5),footprint),.009,[0.0])
	if site.is_empty(): return source.rejected("Clear the floor under OC-01." if id == 0 else "Clear the Hall delivery pad.")
	datum = site.pose
	for entry: Dictionary in supply.catalog + supply.vehicle_catalog + supply.oem_catalog:
		recipes[entry.recipe] = entry
	var serial := supply.next_id
	supply.reference_building = true
	var issue := ""
	match id:
		0: issue = _cart(crane)
		1: issue = _drag()
		2: _mating()
	supply.reference_building = false
	if not issue.is_empty():
		for i in range(installed.size()-1,-1,-1): system.remove(installed[i])
		for part in parts:
			part.get_parent().remove_child(part)
			part.queue_free()
		system.reconcile()
		supply.next_id = serial
		return supply.rejected(issue)
	supply.set_meta(&"last_dispense_frame",Engine.get_physics_frames())
	for part in parts: supply.delivered.emit(part)
	return {"ok":true,"parts":parts,"bolts":installed}

func _join(a: InteractableObject, b: InteractableObject, point: Vector3, direction := Vector3.DOWN) -> String:
	var start := datum*point
	var ray := datum.basis*direction
	var hit := system.probe(start,ray,.15)
	if not hit.issue.is_empty(): return hit.issue
	if hit.a != a or hit.b != b: return "Unexpected material in jig."
	var bolt := system.create_round(FasteningTool.GRADES[1])
	var issue := system.install(bolt,start,ray,.15)
	if issue.is_empty(): installed.append(bolt)
	return issue

## Match the completed geometry of tests/fixtures/rd022b/custom_vehicle.gd.
func _cart(crane: BridgeCrane) -> String:
	var beams: Array[InteractableObject] = []
	var plates: Array[InteractableObject] = []
	var eyes: Array[InteractableObject] = []
	var issue := ""
	for z: float in [-.43,0,.43]:
		var beam := make_part("flat_bar_650mm",Vector3(0,.509,z),Basis(Vector3.RIGHT,PI/2))
		beams.append(beam)
		if z == 0: continue
		for x: float in [-.285,.285]:
			var recipe := "veh_wheel_2_left" if signf(x)==signf(z) else "veh_wheel_2_right"
			var wheel := make_part(recipe,Vector3(x,.23,z))
			issue = _join(beam,wheel,Vector3(x,.525,z))
			if issue: return issue
	var rails: Array[InteractableObject] = []
	for x: float in [-.235,.235]:
		var rail := make_part("flat_bar_1250mm",Vector3(x,.527,0),Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP))
		rails.append(rail)
		for i in 3:
			issue = _join(rail,beams[i],Vector3(x,.543,(i-1)*.43))
			if issue: return issue
	for z: float in [-.43,0,.43]:
		var plate := make_part("flat_plate_750mm",Vector3(0,.545,z))
		plates.append(plate)
		for i in 2:
			issue = _join(plate,rails[i],Vector3(-.235 if i==0 else .235,.567,z+.06))
			if issue: return issue
	var battery := make_part("veh_battery_2",Vector3(0,.528,.233),Basis(Vector3.RIGHT,PI))
	issue = _join(battery,plates[2],Vector3(-.181,.509,.259),Vector3.UP)
	if issue: return issue
	var seat := make_part("veh_seat",Vector3(0,.562,0))
	issue = _join(seat,plates[1],Vector3(-.175,.58,-.158))
	if issue: return issue
	var cluster := make_part("veh_cluster",Vector3(.14,.562,-.43))
	issue = _join(cluster,plates[0],Vector3(.248,.58,-.392))
	if issue: return issue
	for x: float in [-.292,.292]:
		var eye := make_part("veh_eye",Vector3(x,.562,0))
		eyes.append(eye)
		issue = _join(eye,plates[1],Vector3(x+.055,.58,-.033))
		if issue: return issue
	issue = crane.attach_load(eyes[0],BridgeCrane.eye_marker(eyes[0]).global_position,
		eyes[1],BridgeCrane.eye_marker(eyes[1]).global_position)
	if issue.is_empty(): crane.adjust_hook_steps(9,false)
	return issue

func _drag() -> String:
	var plate := make_part("flat_plate_750mm",Vector3(-.15,.009,0))
	for i in [1,2]:
		var upper := make_part("flat_plate_750mm",Vector3(-.15,.009+.018*i,0))
		var issue := _join(upper,plate,Vector3(-.15+.15*(i-1),.022+.018*i,0))
		if issue: return issue
		plate = upper
	# Lay both limbs on their sides, one with the cartridge resting on the stack.
	make_part("oem_leg_3_left",Vector3(.12,.220,0),Basis(Vector3.BACK,-PI*.5))
	make_part("oem_leg_3_right",Vector3(-.65,.165,0),Basis(Vector3.BACK,PI*.5))
	return ""

func _mating() -> void:
	make_part("flat_plate_750mm",Vector3(-.61,.009,0))
	make_part("flat_plate_500mm",Vector3(.16,.009,0))
	make_part("angle_iron_650mm",Vector3(-.61,.065,-.4))
	make_part("square_tube_750mm",Vector3(-.61,.045,.4))
	make_part("triangular_gusset_240mm",Vector3(.16,.01,.42))
	make_part("oem_stub",Vector3(.78,0,0))
