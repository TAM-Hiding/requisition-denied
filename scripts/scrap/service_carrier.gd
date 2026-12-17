extends RefCounted
## Ordinary four-wheel carrier with an ER-6 rail on a flat-bar extension.
## The marked UD-1 heel faces the resting MA-2 jaw. No rig is repositioned
## after delivery. Two loose backed plates serve as a fastening target.
const SPINE := Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP)
const PLATE := Basis(Vector3.UP,Vector3.BACK,Vector3.RIGHT)

func order(source: ScrapSupply) -> Dictionary:
	var plan := OemPlatform.preview(14)
	var stock := {}
	for row in source.catalog + source.equipment_catalog:
		stock[row.recipe] = row
	# Leave room for the rotated shoulder flange. Its wrist now faces
	# forward at mid travel. The camera is behind the shoulder.
	plan[5].pose.origin = Vector3(-.228,VehicleReference.MODULE_Y,.040)
	plan[6].pose.origin = Vector3(.237,VehicleReference.MODULE_Y,.040)
	plan[7].pose.basis = Basis(Vector3.UP,deg_to_rad(158.))
	plan[7].pose.origin.z = -.110
	var y := VehicleReference.DECK_Y
	var spine := plan.size()
	plan.append({"entry":stock.flat_bar_1250mm,
		"pose":Transform3D(SPINE,Vector3(.048,y-.018,-.11)),
		"bolt":Vector3(-.05,0,-.017),"drill":Vector3.BACK})
	var rail := plan.size()
	plan.append({"entry":stock.equip_rail,"pose":Transform3D(Basis.IDENTITY,Vector3(.060,y,-.605)),
		"bolt":Vector3(.005,.018,.190),"backing":spine})
	var dock := plan.size()
	var socket := Transform3D(Basis.IDENTITY,Vector3(.095,y+.019,-.966))
	plan.append({"entry":stock.equip_dock,"pose":socket,
		"bolt":Vector3(.04,.020,.137),"backing":rail})
	plan.append({"entry":stock.equip_rack,"pose":Transform3D(Basis.IDENTITY,Vector3(-.068,y+.034,-.615)),
		"bolt":Vector3(.065,.034,.028),"backing":rail})
	plan.append({"entry":stock.equip_tool,"pose":socket*ScrapSupply.EquipmentStock.DOCK_POSE,"store":dock})
	# Two separately bolted steel feet keep the plate pair upright
	# through repeated installation and removal.
	for z in [-1.771,-1.789]:
		plan.append({"entry":stock.flat_plate_750mm,"pose":Transform3D(PLATE,Vector3(.095,.375,z))})
	for sign_z in [1.,-1.]:
		plan.append({"entry":stock.solid_block_220mm,
			"pose":Transform3D(Basis.IDENTITY,Vector3(.095,.0425,-1.78+.083*sign_z)),
			"bolt":Vector3(.038,0,.071*sign_z),"drill":Vector3.FORWARD*sign_z,
			"backing":14 if sign_z>0 else 15})
	plan.append({"entry":stock.flat_plate_750mm,"pose":Transform3D(Basis.IDENTITY,Vector3(0,y,.430)),
		"bolt":Vector3(.048,.018,0),"backing":spine})
	return OemPlatform.assemble_plan(source,plan,AABB(Vector3(-.5,0,-1.95),Vector3(1.,1.10,2.65)),[PI/2,-PI/2])
