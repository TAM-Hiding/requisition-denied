extends VehicleReference
## An optional personal shop project. Catalog stock, deposited structural
## weld segments and ordinary removable service modules; no custom physics.
const COUNT := 8
const MAST_Z := -.10
const MAST_X := .095
const SHELF_Y := .650
const TOP_Y := 1.277
var weld_groups: Array[FastenerConnection] = []

func order(source: ScrapSupply) -> Dictionary:
	if source.busy(): return source.rejected("Request already processing.")
	if not source.fits_world_limit(COUNT): return source.rejected("Facility article limit reached.")
	var search := source.search(true)
	if search == null or search.congested: return source.rejected("Hall unavailable.")
	var bounds := AABB(Vector3(-.375,0,-.315),Vector3(.75,1.51,.654))
	var site := search.find_site(bounds,.009,[0.0])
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
	supply.reference_building = false
	if not issue.is_empty():
		# Production never entered the world: discard only this jig's joints,
		# not unrelated connections or the player's failed-weld history.
		for i in range(installed.size()-1,-1,-1): system.remove(installed[i])
		for group in weld_groups: system.connections.erase(group)
		system.rebuild()
		for part in parts:
			part.get_parent().remove_child(part)
			part.queue_free()
		system.next_weld = first_weld
		supply.next_id = serial
		return supply.rejected("Supervisor fabrication denied: "+issue)
	supply.set_meta(&"last_dispense_frame",Engine.get_physics_frames())
	for part in parts: supply.delivered.emit(part)
	return {"ok":true,"parts":parts,"bolts":installed}

func fabricate() -> String:
	var base := make_part("flat_plate_750mm",Vector3(0,.009,0))
	var masts: Array[InteractableObject] = []
	var vertical := Basis(Vector3.BACK,PI/2)
	for x: float in [-MAST_X,MAST_X]:
		var mast := make_part("flat_bar_1250mm",Vector3(x,.643,MAST_Z),vertical)
		masts.append(mast)
		for side: float in [-1,1]:
			var p := Vector3(x-.03,.018,MAST_Z+side*.009)
			var issue := bead(mast,base,p,p+Vector3.RIGHT*.06,Vector3(0,1,side).normalized())
			if issue: return issue
	var crown := make_part("flat_plate_500mm",Vector3(0,TOP_Y,MAST_Z))
	for i in 2:
		var x := -MAST_X if i==0 else MAST_X
		for side: float in [-1,1]:
			var p := Vector3(x-.03,TOP_Y-.009,MAST_Z+side*.009)
			var issue := bead(masts[i],crown,p,p+Vector3.RIGHT*.06,Vector3(0,-1,side).normalized())
			if issue: return issue
	# Shelf's rear edge sits against both uprights. Two exposed fillets per
	# upright make the cantilever a genuine part of the same weld network.
	var shelf := make_part("flat_plate_500mm",Vector3(0,SHELF_Y,.124))
	for i in 2:
		var x := -MAST_X if i==0 else MAST_X
		for side: float in [-1,1]:
			var p := Vector3(x-.03,SHELF_Y+side*.009,MAST_Z+.009)
			var issue := bead(shelf,masts[i],p,p+Vector3.RIGHT*.06,Vector3(0,side,1).normalized())
			if issue: return issue
	var pack := make_part("veh_battery_1",Vector3(-.212,.026,.065))
	var controller := make_part("veh_cluster",Vector3(.227,.026,.065))
	var head := make_part("oem_head_1",Vector3(0,TOP_Y+.009,.035),Basis(Vector3.UP,PI))
	for row in [[pack,base,Vector3(-.129,.019,0)],
			[controller,base,Vector3(.108,.019,0)],
			[head,crown,Vector3(.061,.022,.061)]]:
		var part: InteractableObject = row[0]
		var from := part.to_global(row[2])
		var direction := -part.global_basis.y
		var hit := system.probe(from,direction,.12)
		if not hit.issue.is_empty(): return hit.issue
		if hit.a != part or hit.b != row[1]: return "Obstructed module mounting pad."
		var bolt := system.create_round(FasteningTool.GRADES[1])
		var issue := system.install(bolt,from,direction,.12)
		if issue: return issue
		installed.append(bolt)
	supply.get_parent().robotics.assign(head,"Unsolicited Supervisor",1,true)
	return ""

## Deposit ordinary short beads, never an unvalidated rigid attachment.
func bead(a: InteractableObject,b: InteractableObject,p: Vector3,q: Vector3,n: Vector3) -> String:
	var steps := ceili(p.distance_to(q)/.010)
	for i in steps:
		var start := datum*p.lerp(q,float(i)/steps)
		var end := datum*p.lerp(q,float(i+1)/steps)
		var issue := system.weld(a,b,start,end,datum.basis*n)
		if not issue.is_empty(): return issue
		var group := system.between(a,b)
		if group not in weld_groups: weld_groups.append(group)
	return ""
