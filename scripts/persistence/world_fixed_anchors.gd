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
	"EngineeringTestHall/CraneRemoteCradle": [
		"0,35,0", "0,490,0", "0,985,0",
	],
	"EngineeringTestHall/EquipmentBench": [
		"-1060,430,0", "0,430,0", "0,910,0", "1060,430,0",
	],
	"EngineeringTestHall/Mezzanine": [
		"-1447,3900,19000", "-3292,1575,19480", "-3292,45,19480", "-8504,1575,19480", "-8504,45,19480",
		"0,0,0", "0,3240,21692", "3292,1575,19480", "3292,45,19480", "6250,2225,15800",
		"8050,2225,15800", "8597,3900,19000", "8687,1575,19480", "8687,45,19480",
	],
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
	],
	"EngineeringTestHall/StorageCells/StorageCellA": [
		"-2120,1400,2884", "0,-150,2884", "0,1400,5504", "0,2910,3004", "2120,1400,2884",
	],
	"EngineeringTestHall/StorageCells/StorageCellB": [
		"-2120,1400,2874", "0,-150,2874", "0,1400,5494", "0,2910,2994", "2120,1400,2874",
	],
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
		if body.has_meta(&"no_fasteners"):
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
