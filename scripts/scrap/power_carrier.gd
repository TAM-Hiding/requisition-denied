extends RefCounted
## Hall P. The second cell rests loose between the guides. The jig creates no
## runtime constraints or electrical paths of its own.
static func order(source: ScrapSupply) -> Dictionary:
	var stock := {}
	for row in source.oem_catalog + source.vehicle_catalog:
		stock[row.recipe] = row
	var plan := OemPlatform.preview(1)
	plan.resize(5) # 750 mm deck and its four MW-I wheel modules.
	var top := VehicleReference.DECK_Y + .009
	plan.append({"entry":stock.veh_cluster,
		"pose":Transform3D(Basis.IDENTITY,Vector3(-.205,top+.008,-.092)),
		"bolt":Vector3(-.108,.019,0)})
	for id in [2,3]:
		var offset := Vector3(-.205,top,.112) if id==2 else Vector3(.135,top,.016)
		var pose := Transform3D(Basis.IDENTITY,offset)
		var socket := plan.size()
		plan.append({"entry":stock["oem_bs_%02d"%id],"pose":pose,
			"bolt":Vector3(-.115,.027,.073) if id==2 else Vector3(.145,.027,.098)})
		var pack := {"entry":stock["oem_bp_%02d"%id],
			"pose":pose.translated_local(Vector3.UP*.016)}
		if id==2: pack.socket = socket
		plan.append(pack)
	return OemPlatform.assemble_plan(source,plan,AABB(Vector3(-.42,0,-.43),Vector3(.84,.62,.86)),[PI])
