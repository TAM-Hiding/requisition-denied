extends "res://scripts/scrap/unsolicited_supervisor.gd"
## Second personal shop collection. All deliveries use catalog bodies,
## physical weld seams, real fasteners and native machine controllers.
const NAMES := ["Mantis", "Department of Clearance", "Lunchbox", "Existential Crisis"]
const COUNTS := [18,11,9,8]
const BOUNDS := [
	AABB(Vector3(-.58,0,-1.29),Vector3(1.16,.99,1.96)),
	AABB(Vector3(-.765,0,-.375),Vector3(1.53,2.67,.75)),
	AABB(Vector3(-.53,0,-.215),Vector3(1.06,.69,.43)),
	AABB(Vector3(-.65,0,-.215),Vector3(1.30,1.83,.43))
]
const VERTICAL := Basis(Vector3.BACK,PI/2)

func order_design(source: ScrapSupply, design: int) -> Dictionary:
	if design < 0 or design >= NAMES.size(): return source.rejected("Unknown shop project.")
	if source.busy(): return source.rejected("Request already processing.")
	if not source.fits_world_limit(COUNTS[design]): return source.rejected("Facility article limit reached.")
	var search := source.search(true)
	if search == null or search.congested: return source.rejected("Hall unavailable.")
	var headings := [PI/2,-PI/2] if design==0 else [0.0,PI]
	var site := search.find_site(BOUNDS[design],.009,headings)
	if site.is_empty(): return source.rejected("Clear the Hall delivery pad.")
	supply = source
	system = source.get_parent().fastening
	datum = site.pose
	for entry: Dictionary in supply.catalog + supply.vehicle_catalog + supply.oem_catalog:
		recipes[entry.recipe] = entry
	var serial := supply.next_id
	var first_weld := system.next_weld
	supply.reference_building = true
	var issue := ""
	match design:
		0: issue = mantis()
		1: issue = clearance()
		2: issue = lunchbox()
		3: issue = crisis()
	supply.reference_building = false
	if issue.is_empty() and parts.size()!=COUNTS[design]: issue = "Unexpected article count."
	if not issue.is_empty():
		for i in range(installed.size()-1,-1,-1): system.remove(installed[i])
		for group in weld_groups: system.connections.erase(group)
		system.rebuild()
		for part in parts:
			part.get_parent().remove_child(part)
			part.queue_free()
		system.next_weld = first_weld
		supply.next_id = serial
		return supply.rejected(NAMES[design]+" fabrication denied: "+issue)
	supply.set_meta(&"last_dispense_frame",Engine.get_physics_frames())
	for part in parts: supply.delivered.emit(part)
	return {"ok":true,"parts":parts,"bolts":installed}

func fit(a: InteractableObject,b: InteractableObject,local: Vector3) -> String:
	var from := a.to_global(local)
	var direction := -a.global_basis.y
	var hit := system.probe(from,direction,.15)
	if not hit.issue.is_empty(): return hit.issue
	if hit.a != a or hit.b != b: return "Obstructed module mounting pad: "+a.definition.display_name
	var bolt := system.create_round(FasteningTool.GRADES[1])
	var issue := system.install(bolt,from,direction,.15)
	if issue.is_empty(): installed.append(bolt)
	return issue

func fillet(a: InteractableObject,b: InteractableObject,p: Vector3,q: Vector3,n: Vector3) -> String:
	var issue := bead(a,b,p,q,n.normalized())
	if not issue.is_empty():
		return "%s / %s at %s: %s" % [a.definition.display_name,b.definition.display_name,p,issue]
	return ""

## Four-wheel, two-arm teleoperator. Weld the ladder frame and deck rather
## than substituting the existing fully bolted reference vehicle.
func mantis() -> String:
	var beams: Array[InteractableObject] = []
	var rails: Array[InteractableObject] = []
	var decks: Array[InteractableObject] = []
	var issue := ""
	for z: float in [-.43,0,.43]:
		beams.append(make_part("flat_bar_650mm",Vector3(0,.509,z),Basis(Vector3.RIGHT,PI/2)))
	for x: float in [-.235,.235]:
		var rail := make_part("flat_bar_1250mm",Vector3(x,.527,0),Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP))
		rails.append(rail)
		for i in 3:
			var z: float = (i-1)*.43
			for side: float in [-1,1]:
				var p := Vector3(x-.03,.518,z+side*.0375)
				issue = fillet(beams[i],rail,p,p+Vector3.RIGHT*.06,Vector3(0,-1,side))
				if issue: return issue
	for i in 3:
		var z: float = (i-1)*.43
		var deck := make_part("flat_plate_750mm",Vector3(0,.545,z))
		decks.append(deck)
		for j in 2:
			var x := -.235 if j==0 else .235
			for side: float in [-1,1]:
				var p := Vector3(x+side*.0375,.536,z-.085)
				issue = fillet(rails[j],deck,p,p+Vector3.BACK*.17,Vector3(side,-1,0))
				if issue: return issue
	for i in [0,2]:
		var z: float = (i-1)*.43
		for x: float in [-.285,.285]:
			var recipe := "veh_wheel_2_left" if signf(x)==signf(z) else "veh_wheel_2_right"
			var wheel := make_part(recipe,Vector3(x,.23,z))
			# Wheel flange faces upward into the crossbar: probe from the
			# exposed beam face, not through the deck above.
			var hit := system.probe(datum*Vector3(x,.525,z),datum.basis*Vector3.DOWN,.15)
			if not hit.issue.is_empty(): return hit.issue
			if hit.a != beams[i] or hit.b != wheel: return "Wheel land obstructed."
			var bolt := system.create_round(FasteningTool.GRADES[1])
			issue = system.install(bolt,datum*Vector3(x,.525,z),datum.basis*Vector3.DOWN,.15)
			if issue: return issue
			installed.append(bolt)
	for x: float in [-.23,.23]:
		var recipe := "oem_arm_2_left" if x<0 else "oem_arm_2_right"
		var arm := make_part(recipe,Vector3(x,.554,-.43),Basis(Vector3.UP,PI))
		issue = fit(arm,decks[0],Vector3(.0624,.026,-.0624))
		if issue: return issue
	var pack := make_part("veh_battery_2",Vector3(-.153,.562,.43))
	issue = fit(pack,decks[2],Vector3(-.17875,.019,0))
	if issue: return issue
	var vc := make_part("veh_cluster",Vector3(.232,.562,.43))
	issue = fit(vc,decks[2],Vector3(.108,.019,0))
	if issue: return issue
	var left := make_part("oem_stalk",Vector3(-.18,.554,0))
	issue = fit(left,decks[1],Vector3(.044,.022,-.044))
	if issue: return issue
	var right := make_part("oem_head_1",Vector3(.18,.554,0),Basis(Vector3.UP,PI))
	issue = fit(right,decks[1],Vector3(.061,.022,.061))
	if issue: return issue
	supply.get_parent().robotics.assign(left,"Mantis - forward",1,true)
	supply.get_parent().robotics.assign(right,"Mantis - aft",2,false)
	return ""

## Walk-through frame with staggered lap-spliced uprights. The battery and
## controller live on opposite feet: the optical circuit crosses the arch.
func clearance() -> String:
	var feet: Array[InteractableObject] = []
	var tops: Array[InteractableObject] = []
	var issue := ""
	for x: float in [-.55,.55]:
		var foot := make_part("flat_plate_750mm",Vector3(x,.009,0),Basis(Vector3.UP,PI/2))
		feet.append(foot)
		var low := make_part("flat_bar_1250mm",Vector3(x,.643,-.10),VERTICAL)
		for side: float in [-1,1]:
			var p := Vector3(x-.03,.018,-.10+side*.009)
			issue = fillet(low,foot,p,p+Vector3.RIGHT*.06,Vector3(0,1,side))
			if issue: return issue
		var high := make_part("flat_bar_1250mm",Vector3(x,1.693,-.082),VERTICAL)
		tops.append(high)
		for side: float in [-1,1]:
			# Long lap, with the exposed edge of the lower/upper flat bar
			# seated against its partner's broad face.
			var p := Vector3(x+side*.0375,1.088,-.091)
			issue = fillet(high,low,p,p+Vector3.UP*.16,Vector3(side,0,1))
			if issue: return issue
	var beam := make_part("flat_bar_1250mm",Vector3(0,2.3555,-.082))
	for i in 2:
		var x := -.55 if i==0 else .55
		for side: float in [-1,1]:
			var p := Vector3(x-.03,2.318,-.082+side*.009)
			issue = fillet(tops[i],beam,p,p+Vector3.RIGHT*.06,Vector3(0,-1,side))
			if issue: return issue
	var crown := make_part("flat_plate_280mm",Vector3(0,2.402,-.02))
	for side: float in [-1,1]:
		var p := Vector3(-.11,2.393,-.082+side*.009)
		issue = fillet(beam,crown,p,p+Vector3.RIGHT*.22,Vector3(0,-1,side))
		if issue: return issue
	var pack := make_part("veh_battery_1",Vector3(-.55,.026,.17),Basis(Vector3.UP,PI/2))
	issue = fit(pack,feet[0],Vector3(-.129,.019,0))
	if issue: return issue
	var vc := make_part("veh_cluster",Vector3(.55,.026,.17),Basis(Vector3.UP,-PI/2))
	issue = fit(vc,feet[1],Vector3(.108,.019,0))
	if issue: return issue
	var head := make_part("oem_head_1",Vector3(0,2.411,.07),Basis(Vector3.UP,PI))
	issue = fit(head,crown,Vector3(.061,.022,.061))
	if issue: return issue
	supply.get_parent().robotics.assign(head,"Clearance office",1,true)
	return ""

## A welded open-top cargo basket, with two ordinary removable LE-15 eyes
## on real welded end caps. No containment or crane shortcuts.
func lunchbox() -> String:
	var base := make_part("flat_plate_750mm",Vector3(0,.009,0))
	var issue := ""
	for side: float in [-1,1]:
		var wall := make_part("flat_plate_750mm",Vector3(0,.233,side*.206),Basis(Vector3.RIGHT,PI/2))
		var p := Vector3(-.32,.018,side*.197)
		issue = fillet(wall,base,p,p+Vector3.RIGHT*.64,Vector3(0,1,-side))
		if issue: return issue
	for side: float in [-1,1]:
		var end := make_part("flat_plate_500mm",Vector3(side*.384,.25,0),VERTICAL)
		var p := Vector3(side*.375,.018,-.19)
		issue = fillet(base,end,p,p+Vector3.BACK*.38,Vector3(-side,1,0))
		if issue: return issue
		# Join the corners as well so the load path is a closed box shell.
		for z: float in [-1,1]:
			var wall := parts[1 if z<0 else 2]
			p = Vector3(side*.375,.05,z*.197)
			issue = fillet(wall,end,p,p+Vector3.UP*.35,Vector3(-side,0,-z))
			if issue: return issue
		var cap := make_part("flat_plate_280mm",Vector3(side*.384,.509,0))
		for sign_x: float in [-1,1]:
			p = Vector3(side*.384+sign_x*.009,.50,-.19)
			issue = fillet(end,cap,p,p+Vector3.BACK*.38,Vector3(sign_x,-1,0))
			if issue: return issue
		var eye := make_part("veh_eye",Vector3(side*.384,.526,0))
		issue = fit(eye,cap,Vector3(.055,.026,-.033))
		if issue: return issue
	return ""

## An angular question mark. Its lap joints all follow actual exposed
## steel edges, with a narrow edge-on stand and a separate welded dot.
func crisis() -> String:
	var base := make_part("flat_plate_750mm",Vector3(0,.009,0))
	var stand := make_part("flat_bar_650mm",Vector3(0,.343,0),Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT))
	var issue := fillet(stand,base,Vector3(.009,.018,-.03),Vector3(.009,.018,.03),Vector3(1,1,0))
	if issue: return issue
	issue = fillet(stand,base,Vector3(-.009,.018,-.03),Vector3(-.009,.018,.03),Vector3(-1,1,0))
	if issue: return issue
	var dot := make_part("solid_block_130mm",Vector3(0,.0605,.12))
	issue = fillet(dot,base,Vector3(-.05,.018,.185),Vector3(.05,.018,.185),Vector3(0,1,1))
	if issue: return issue
	var stem := make_part("flat_bar_650mm",Vector3(0,.918,.0465),VERTICAL)
	for x: float in [-.009,.009]:
		issue = fillet(stand,stem,Vector3(x,.602,.0375),Vector3(x,.66,.0375),Vector3(signf(x),0,-1))
		if issue: return issue
	var lower := make_part("flat_bar_650mm",Vector3(.2875,1.2055,.0285))
	issue = fillet(lower,stem,Vector3(-.03,1.168,.0375),Vector3(.03,1.168,.0375),Vector3(0,-1,1))
	if issue: return issue
	var outer := make_part("flat_bar_650mm",Vector3(.575,1.493,.0465),VERTICAL)
	issue = fillet(lower,outer,Vector3(.545,1.243,.0375),Vector3(.605,1.243,.0375),Vector3(0,1,1))
	if issue: return issue
	var top := make_part("flat_bar_1250mm",Vector3(-.0125,1.7805,.0285))
	issue = fillet(top,outer,Vector3(.545,1.743,.0375),Vector3(.605,1.743,.0375),Vector3(0,-1,1))
	if issue: return issue
	var tail := make_part("flat_bar_320mm",Vector3(-.60,1.658,.0465),VERTICAL)
	return fillet(top,tail,Vector3(-.63,1.743,.0375),Vector3(-.57,1.743,.0375),Vector3(0,-1,1))
