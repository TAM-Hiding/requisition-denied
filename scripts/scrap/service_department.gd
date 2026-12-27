extends RefCounted
const Lane := preload("res://scripts/scrap/grapple_bay.gd")
const Rack := preload("res://scripts/robotics/service_rack.gd")
const Bay := preload("res://scripts/scrap/walking_bay.gd")
const BOUNDS := AABB(Vector3(-4.74,0,-.68),Vector3(9.48,2.12,1.36))
const ROWS := [
	[-1.44,"ga1","lw1"],[1.44,"ta1","ld2"],[-2.74,"ma1","lw3"],
	[2.74,"ra1","lw2h"],[-4.04,"pa1",""]
]

static func plan(source: ScrapSupply) -> Array[Dictionary]:
	var stock := {}
	for entry in source.oem_catalog+source.catalog+source.equipment_catalog: stock[entry.recipe] = entry
	var kit := Bay.layout(source)
	kit.resize(8)
	var rear: Transform3D = kit[5].pose.translated_local(Vector3.DOWN*.008)
	kit[5] = {"entry":stock.oem_bs_04,"pose":rear,"bolt":Vector3(.185,.027,.123)}
	kit.append({"entry":stock.oem_bp_04,"pose":rear.translated_local(Vector3.UP*.016),"socket":5})
	for spec: Array in ROWS:
		var base := Transform3D(Basis.IDENTITY,Vector3.RIGHT*spec[0])
		var rack := kit.size()
		kit.append({"entry":stock.oem_rs1,"pose":base})
		for index: int in [1,2,3,4]:
			var arm := index%2==0
			if not arm and not spec[2]: continue
			var id: String = ("oem_arm_"+spec[1] if arm else "oem_leg_"+spec[2])+("_left" if index<=2 else "_right")
			var offset: Transform3D = kit[0].pose.affine_inverse()*kit[index].pose
			kit.append({"entry":stock[id],"pose":base.translated_local(Vector3.UP*Rack.HIP)*offset,
				"bolt":kit[index].bolt,"backing":rack})
		if spec[1]=="ta1":
			for i in 2:
				var seat := base*Rack.tray(i)
				kit.append({"entry":stock.oem_bs_04,"pose":seat,"bolt":Vector3(.185,.027,.123),"backing":rack})
				if i==0: kit.append({"entry":stock.oem_bp_04,"pose":seat.translated_local(Vector3.UP*.016),"socket":kit.size()-1})
	# Free practice stock in front of the outboard leg station.
	kit.append({"entry":stock.flat_plate_750mm,"pose":Transform3D(Basis.IDENTITY,Vector3(4.04,.009,0))})
	kit.append({"entry":stock.steel_rod_350mm,"pose":Transform3D(Basis.IDENTITY,Vector3(4.04,.036,-.13))})
	kit.append({"entry":stock.equip_tool,"pose":Transform3D(Basis.IDENTITY,Vector3(4.04,.23,.083))})
	return kit

static func order(source: ScrapSupply) -> Dictionary:
	var world := source.get_parent()
	var kit := plan(source)
	if not source.fits_world_limit(kit.size()+1): return source.rejected("FACILITY ARTICLE LIMIT REACHED")
	if not Lane._clear(world): return source.rejected("CLEAR THE GRAPPLE LANE AND CASE MARK")
	var result := OemPlatform.assemble_plan(source,kit,BOUNDS,[PI])
	if result.ok: Lane.deliver(world)
	return result
