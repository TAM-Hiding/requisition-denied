extends RefCounted
## Flat packs and keyed receivers. Local Y=0 is the underside of each
## attachment plate. Contact fit is by exact model, never by service class.
const SEAT := Vector3(0,.016,0)
const PACKS := ["oem_bp_01","oem_bp_02","oem_bp_03","oem_bp_04","oem_bp_05"]
const SOCKETS := ["oem_bs_01","oem_bs_02","oem_bs_03","oem_bs_04","oem_bs_05"]
# Label, footprint X/thickness Y/depth Z, service class, kg, Wh, W, five-second W, tray kg.
const MODELS := [
	["Micro",Vector3(.140,.030,.080),1,1.4,250.,500.,750.,.72],
	["Compact",Vector3(.200,.045,.120),1,4.,750.,1400.,2000.,1.25],
	["Service",Vector3(.260,.060,.170),2,10.,2000.,3500.,5000.,2.],
	["Industrial",Vector3(.340,.085,.220),2,24.,5000.,8000.,12000.,3.2],
	["Heavy",Vector3(.440,.110,.300),3,58.,12000.,20000.,30000.,5.2]
]

static func is_pack(recipe: String) -> bool:
	return recipe in PACKS

static func is_socket(recipe: String) -> bool:
	return recipe in SOCKETS

static func fits(socket_recipe: String,pack_recipe: String) -> bool:
	var slot := SOCKETS.find(socket_recipe)
	return slot >= 0 and PACKS[slot] == pack_recipe

static func entries() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for i in MODELS.size():
		var model: Array = MODELS[i]
		var code := "%02d" % (i+1)
		var size: Vector3 = model[1]
		var pack := VehicleCatalog.item(PACKS[i],"battery","BP-%s · %s" % [code,model[0]],model[3],size)
		var tray := VehicleCatalog.item(SOCKETS[i],"battery_socket","BS-%s · %s receiver" % [code,model[0]],
			model[7],Vector3(size.x+.064,.054,size.z+.060))
		for row in [pack,tray]:
			row.stage = model[2]
			row.service_class = model[2]
			row.interface = "Class %s · %s-%s" % [VehicleCatalog.STAGES[model[2]-1],"BS" if row==pack else "BP",code]
		pack.capacity_wh = model[4]
		pack.power_w = model[5]
		pack.peak_w = model[6]
		pack.peak_s = 5.
		pack.center_of_mass = Vector3.UP*size.y*.46
		pack.rating = "%.0f Wh · %.0f W steady" % [pack.capacity_wh,pack.power_w]
		pack.description = "%.0f W peak for %.0f s. Match the arrows and seat from above in BS-%s." % [pack.peak_w,pack.peak_s,code]
		tray.center_of_mass = Vector3.UP*.014
		tray.rating = "16 mm plate · twin pawls"
		tray.description = "Bolt through a corner. Align BP-%s arrows and latch. Yellow pawls release the pack." % code
		rows.append(pack)
		rows.append(tray)
	return rows

static func build(body: VehicleModule, entry: Dictionary) -> void:
	body.configure_power(entry)
	var size: Vector3 = entry.size
	var pad := Vector3(size.x,.016 if entry.kind=="battery_socket" else .010,size.z)
	body.collider(Vector3.UP*pad.y*.5,pad)
	body.get_child(-1).set_meta(&"oem_pad",true)
	if entry.kind=="battery_socket":
		var pack: Vector3 = MODELS[SOCKETS.find(entry.recipe)][1]
		for side: int in [-1,1]:
			body.collider(Vector3(side*(pack.x*.5+.012),.031,0),Vector3(.016,.030,pack.z*.90))
			body.collider(Vector3(side*(pack.x*.5+.012),.050,0),Vector3(.014,.008,.014))
			body.collider(Vector3(0,.024,side*(pack.z*.5+.010)),Vector3(pack.x*.54,.016,.012))
	else:
		body.collider(Vector3.UP*(size.y+.010)*.5,Vector3(size.x-.026,size.y-.010,size.z-.010))
	preload("res://scripts/visual/flat_cassette.gd").build(body,entry)
