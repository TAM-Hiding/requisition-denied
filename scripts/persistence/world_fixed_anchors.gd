class_name WorldFixedAnchors
extends RefCounted
## Format-v1 attachment datums for immutable collision surfaces, including
## the anonymous generator rails and socket segments. Coordinates are integer
## millimetres in the owning fixture. Actuated surfaces have semantic names.
const ID := &"world_fixed_anchor_id"
const INDEX := &"world_fixed_anchor_index"
const DATUMS := {
	".": [
		"-3550,2000,6100", "-6100,2000,0", "0,-150,0", "0,2000,-6100", "0,3225,6100",
		"0,4150,0", "3530,1975,-4350", "3550,2000,6100", "5770,1975,-4350", "6100,2000,0",
		"SteelBarrier",
	],
	"EngineeringTestHall/BenchVentilation": ["0,0,0"],
	"EngineeringTestHall/CraneRemoteCradle": [
		"0,35,0", "0,490,0", "0,985,0",
	],
	"EngineeringTestHall/EastHighLevelServices": ["0,0,0"],
	"EngineeringTestHall/EquipmentBench": [
		"-1060,430,0", "0,430,0", "0,910,0", "1060,430,0",
	],
	"EngineeringTestHall/Mezzanine": [
		"-1447,3900,19000", "-3292,1575,19480", "-3292,45,19480", "-8504,1575,19480", "-8504,45,19480",
		"0,0,0", "0,3240,21692", "3292,1575,19480", "3292,45,19480", "6250,2225,15800",
		"8050,2225,15800", "8597,3900,19000", "8687,1575,19480", "8687,45,19480",
		# Mezzanine framing and stair stringers with their flanges
		"0,2990,19220", "0,2840,19220", "0,3140,19220",
		"-7620,3060,21777", "-7620,2963,21777", "-7620,3157,21777",
		"-6096,3060,21777", "-6096,2963,21777", "-6096,3157,21777",
		"-4572,3060,21777", "-4572,2963,21777", "-4572,3157,21777",
		"-3048,3060,21777", "-3048,2963,21777", "-3048,3157,21777",
		"-1524,3060,21777", "-1524,2963,21777", "-1524,3157,21777",
		"0,3060,21777", "0,2963,21777", "0,3157,21777",
		"1524,3060,21777", "1524,2963,21777", "1524,3157,21777",
		"3048,3060,21777", "3048,2963,21777", "3048,3157,21777",
		"4572,3060,21777", "4572,2963,21777", "4572,3157,21777",
		"6096,3060,21777", "6096,2963,21777", "6096,3157,21777",
		"7620,3060,21777", "7620,2963,21777", "7620,3157,21777",
		"6250,1515,15800", "6250,1421,15849", "6250,1609,15751",
		"8050,1515,15800", "8050,1421,15849", "8050,1609,15751",
	],
	"EngineeringTestHall/OverheadCrane/CraneGeometry/Bridge": ["CraneStructure"],
	"EngineeringTestHall/OverheadCrane/CraneGeometry/Bridge/EastEndTruck": ["CraneStructure"],
	"EngineeringTestHall/OverheadCrane/CraneGeometry/Bridge/Trolley": ["CraneStructure"],
	"EngineeringTestHall/OverheadCrane/CraneGeometry/Bridge/WestEndTruck": ["CraneStructure"],
	"EngineeringTestHall/Shell": [
		"-1457,5675,24504", "-7792,5675,-120", "-8374,340,10500", "-9264,5675,1110", "-9264,5675,13832",
		"-9264,6765,2750", "0,-150,12192", "0,11500,12192", "0,7660,-100", "7000,6765,24504",
		"7792,5675,-120", "8457,5675,24504", "9264,5675,12192",
	],
	"EngineeringTestHall/Steelwork": [
		"-8924,5675,12192", "-8924,5675,18288", "-8924,5675,240", "-8924,5675,24144", "-8924,5675,6096",
		"-8924,65,12192", "-8924,65,18288", "-8924,65,240", "-8924,65,24144", "-8924,65,6096",
		"8924,5675,12192", "8924,5675,18288", "8924,5675,240", "8924,5675,24144", "8924,5675,6096",
		"8924,65,12192", "8924,65,18288", "8924,65,240", "8924,65,24144", "8924,65,6096",
		# Portal and runway girders with their flanges
		"0,10900,240", "0,10693,240", "0,11107,240",
		"0,10900,6096", "0,10693,6096", "0,11107,6096",
		"0,10900,12192", "0,10693,12192", "0,11107,12192",
		"0,10900,18288", "0,10693,18288", "0,11107,18288",
		"0,10900,24144", "0,10693,24144", "0,11107,24144",
		"-8694,8100,12192", "-8694,7906,12192", "-8694,8294,12192",
		"8694,8100,12192", "8694,7906,12192", "8694,8294,12192",
		# Roof supports
		"0,11256,2032", "0,11256,4064", "0,11256,8128", "0,11256,10160",
		"0,11256,14224", "0,11256,16256", "0,11256,20320", "0,11256,22352",
		# Purlins with their flanges
		"-7315,11190,12192", "-7315,11128,12192", "-7315,11252,12192",
		"-5486,11190,12192", "-5486,11128,12192", "-5486,11252,12192",
		"-3658,11190,12192", "-3658,11128,12192", "-3658,11252,12192",
		"-1829,11190,12192", "-1829,11128,12192", "-1829,11252,12192",
		"0,11190,12192", "0,11128,12192", "0,11252,12192",
		"1829,11190,12192", "1829,11128,12192", "1829,11252,12192",
		"3658,11190,12192", "3658,11128,12192", "3658,11252,12192",
		"5486,11190,12192", "5486,11128,12192", "5486,11252,12192",
		"7315,11190,12192", "7315,11128,12192", "7315,11252,12192",
	],
	"EngineeringTestHall/StorageCells/StorageCellA": [
		"-2120,1400,2884", "0,-150,2884", "0,1400,5504", "0,2910,3004", "2120,1400,2884",
	],
	"EngineeringTestHall/StorageCells/StorageCellB": [
		"-2120,1400,2874", "0,-150,2874", "0,1400,5494", "0,2910,2994", "2120,1400,2874",
	],
	"EngineeringTestHall/WestServiceWall": ["0,0,0"],
	"EngineeringTestHall/WestServiceWall/PumpMotor": ["0,0,0"],
	"RD-FIX-BASE": [
		"-26,182,369", "-26,58,369", "-47,167,369", "-47,73,369", "-62,146,369",
		"-62,94,369", "-67,120,369", "0,53,369", "26,182,369", "26,58,369",
		"47,167,369", "47,73,369", "62,146,369", "62,94,369", "67,120,369",
	],
	"RD-GEN-001": [
		"100,40,810", "510,-360,810", "510,440,810", "920,40,810",
	],
	"StructuralTestRam": [
		"-101,0,0", "-380,0,0", "4350,-300,400", "RamFace",
	],
}

static func known(id: String) -> bool:
	if not id.begins_with("fixed:"):
		return false
	var datum := id.trim_prefix("fixed:")
	var separator := datum.rfind("/")
	return separator > 0 and DATUMS.has(datum.left(separator)) and datum.substr(separator + 1) in DATUMS[datum.left(separator)]

static func register(facility: Node) -> void:
	if facility.has_meta(INDEX):
		return
	var index := {}
	for body: StaticBody3D in facility.find_children("*", "StaticBody3D", true, false):
		if body.has_meta(&"no_fasteners") or body.get_parent() is LayoutPlaceholder:
			continue
		var owner := body.get_parent()
		var group := String(owner.definition.object_id) if owner is InteractableObject else String(facility.get_path_to(owner))
		var p := body.position * 1000.0
		var datum := String(body.name) if body is AnimatableBody3D else "%d,%d,%d" % [roundi(p.x), roundi(p.y), roundi(p.z)]
		var id := "fixed:%s/%s" % [group, datum]
		if index.has(id):
			# Ambiguous geometry must never attach to a different physical body on load.
			index[id] = null
		else:
			index[id] = weakref(body)
		body.set_meta(ID, id)
	facility.set_meta(INDEX, index)

static func resolve(facility: Node, id: String) -> StaticBody3D:
	var ref: WeakRef = facility.get_meta(INDEX, {}).get(id)
	return ref.get_ref() as StaticBody3D if ref != null else null
