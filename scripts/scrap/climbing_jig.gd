extends "res://scripts/scrap/shop_collection.gd"
## Portable pull-up frame and a legless pair of MA-3s. Nothing is fixed.
const TOTAL := 15
const FLAT := Basis(Vector3.RIGHT,PI/2)
const FOOT := Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP)
const FACE := Basis(Vector3.RIGHT,-PI/2)

func order(source: ScrapSupply) -> Dictionary:
	if source.busy(): return source.rejected("Request already processing.")
	if not source.fits_world_limit(TOTAL): return source.rejected("Facility article limit reached.")
	var search := source.search(true)
	if search == null or search.congested: return source.rejected("Hall unavailable.")
	var site := search.find_site(AABB(Vector3(-.65,0,-.50),Vector3(1.30,1.35,.9)),.009,[0.,PI])
	if site.is_empty(): return source.rejected("Clear the Hall delivery pad.")
	supply = source
	system = source.get_parent().fastening
	datum = site.pose
	for entry: Dictionary in supply.catalog + supply.vehicle_catalog + supply.oem_catalog:
		recipes[entry.recipe] = entry
	var serial := supply.next_id
	var first_weld := system.next_weld
	supply.reference_building = true
	var issue := fabricate()
	if issue.is_empty() and parts.size()!=TOTAL: issue = "Unexpected article count."
	supply.reference_building = false
	if not issue.is_empty():
		for i in range(installed.size()-1,-1,-1): system.remove(installed[i])
		for group in weld_groups: system.connections.erase(group)
		system.rebuild()
		for part in parts:
			part.get_parent().remove_child(part)
			part.queue_free()
		system.next_weld = first_weld
		supply.next_id = serial
		return source.rejected("Pull-up frame: "+issue)
	supply.set_meta(&"last_dispense_frame",Engine.get_physics_frames())
	for part in parts: supply.delivered.emit(part)
	return {"ok":true,"parts":parts,"bolts":installed}

func fabricate() -> String:
	var issue := ""
	var body := make_part("flat_plate_750mm",Vector3(0,.233,0),FACE)
	for side: float in [-1,1]:
		var foot := make_part("flat_bar_320mm",Vector3(side*.285,.009,-.035),FOOT)
		for edge: float in [-1,1]:
			var p := Vector3(side*.285-.03,.018,.009*edge)
			issue = fillet(foot,body,p,p+Vector3.RIGHT*.06,Vector3(0,1,edge))
			if issue: return issue
	var pack := make_part("veh_battery_2",Vector3(0,.233,.017),FLAT)
	issue = fit(pack,body,Vector3(-.17875,.019,0))
	if issue: return issue
	var vc := make_part("veh_cluster",Vector3(0,.14,-.017),FACE)
	issue = fit(vc,body,Vector3(.108,.019,0))
	if issue: return issue
	var eye := make_part("oem_stub",Vector3(0,.36,-.009),FACE)
	issue = fit(eye,body,Vector3(.044,.022,-.044))
	if issue: return issue
	for side: float in [-1,1]:
		var arm := make_part("oem_arm_3_left" if side<0 else "oem_arm_3_right",Vector3(side*.25,.224,-.009),FACE)
		issue = fit(arm,body,Vector3(side*.0858,.03,-.0858))
		if issue: return issue
	var beam := make_part("flat_bar_1250mm",Vector3(0,1.277,-.155),FLAT)
	for side: float in [-1,1]:
		var x := side*.602
		var base := make_part("flat_bar_650mm",Vector3(x,.009,-.155),FOOT)
		var mast := make_part("flat_bar_1250mm",Vector3(x,.643,-.155),Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT))
		for edge: float in [-1,1]:
			var p := Vector3(x+.009*edge,.018,-.185)
			issue = fillet(base,mast,p,p+Vector3.BACK*.06,Vector3(edge,1,0))
			if issue: return issue
			p.y = 1.268
			issue = fillet(mast,beam,p,p+Vector3.BACK*.06,Vector3(edge,-1,0))
			if issue: return issue
		var lug := make_part("flat_bar_320mm",Vector3(side*.524,1.259,-.155),FOOT)
		issue = _bolt_lug(beam,lug,side)
		if issue: return issue
	return ""

func _bolt_lug(beam: InteractableObject,lug: InteractableObject,side: float) -> String:
	var point := datum*Vector3(side*.524,1.30,-.155)
	var hit := system.probe(point,Vector3.DOWN,.14)
	if hit.a != beam or hit.b != lug: return "Headstock bolt "+hit.issue
	var bolt := system.create_round(FasteningTool.GRADES[1])
	var issue := system.install(bolt,point,Vector3.DOWN,.14)
	if not issue: installed.append(bolt)
	return issue
