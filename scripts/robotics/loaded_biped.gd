extends RefCounted
## RF-III, two graspers, aft offset BP-III and real plated LD-3 feet.
## The delivery jig exists only until the ten articles are joined.
static func assemble(supply: ScrapSupply) -> Dictionary:
	if supply.busy(): return supply.rejected("REQUEST ALREADY PROCESSING")
	if not supply.fits_world_limit(10): return supply.rejected("FACILITY ARTICLE LIMIT REACHED")
	var search := supply.search(true)
	if search == null or search.congested: return supply.rejected("DELIVERY AREA UNAVAILABLE")
	var site := search.find_site(AABB(Vector3(-.69,0,-.75),Vector3(1.38,2.88,1.38)),.009,[0.0])
	if site.is_empty(): return supply.rejected("CLEAR THE HALL DELIVERY PAD")
	var jig := VehicleReference.new()
	jig.supply = supply
	jig.system = supply.get_parent().fastening
	jig.datum = site.pose.translated_local(Vector3.UP*.018)
	for entry in supply.catalog + supply.vehicle_catalog + supply.oem_catalog:
		jig.recipes[entry.recipe] = entry
	var serial := supply.next_id
	supply.reference_building = true
	var issue := _build(jig)
	supply.reference_building = false
	if not issue.is_empty():
		for i in range(jig.installed.size()-1,-1,-1):
			jig.system.remove(jig.installed[i])
		for part in jig.parts:
			part.get_parent().remove_child(part)
			part.queue_free()
		jig.system.reconcile()
		supply.next_id = serial
		return supply.rejected(issue)
	supply.set_meta(&"last_dispense_frame",Engine.get_physics_frames())
	for part in jig.parts: supply.delivered.emit(part)
	return {"ok":true,"error":"","parts":jig.parts,"bolts":jig.installed}

static func _join(jig: VehicleReference, part: InteractableObject, backing: PhysicsBody3D, at: Vector3) -> String:
	var ray := -part.global_basis.y
	var pair := jig.system.probe(at,ray,.12)
	if not pair.issue.is_empty(): return part.definition.display_name+" · "+pair.issue
	if pair.a != part or pair.b != backing: return "OBSTRUCTED FIXTURE"
	var bolt := jig.system.create_round(FasteningTool.GRADES[1])
	var issue := jig.system.install(bolt,at,ray,.12)
	if issue.is_empty(): jig.installed.append(bolt)
	return issue

static func _build(jig: VehicleReference) -> String:
	var plan := OemPlatform.preview(11)
	var hip: Vector3 = plan[0].pose.origin
	for side: float in [-1,1]:
		var shoulder := Basis(Vector3.UP*side,Vector3.RIGHT*side,Vector3.FORWARD)
		var recipe := "oem_arm_2_left" if side < 0 else "oem_arm_2_right"
		plan.append({"entry":jig.recipes[recipe],"pose":Transform3D(shoulder,hip+Vector3(.36*side,.6536,0)),
			"bolt":Vector3(.0624,.026,-.0624)})
	for row in plan:
		var pose: Transform3D = row.pose
		if row.entry.recipe == "veh_battery_3": pose.origin.x += .04
		var part := jig.make_part(row.entry.recipe,pose.origin,pose.basis)
		if not row.has("bolt"): continue
		var issue := _join(jig,part,jig.parts[0],part.to_global(row.bolt))
		if not issue.is_empty(): return issue
	for leg in [jig.parts[1],jig.parts[2]]:
		var rig: Dictionary = leg.get_meta(&"oem_rig")
		var foot: InteractableObject = rig.joints.back()
		var sole: Vector3 = rig.datum.global_position
		var local := jig.datum.affine_inverse()*Transform3D(foot.global_basis,sole+foot.global_basis.y*.009)
		var plate := jig.make_part("flat_plate_280mm",local.origin,local.basis)
		var issue := _join(jig,plate,foot,plate.to_global(Vector3(0,.023,.07)))
		if not issue.is_empty(): return issue
	return ""
