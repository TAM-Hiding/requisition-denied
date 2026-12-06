class_name ServicePanel
extends Node3D

const CENTERS := [Vector3(-0.32, 0.32, 0.046), Vector3(0.32, -0.32, 0.046)]
const CONFIGURATIONS := ["Ordinary service", "Seized fastener", "Bent corner", "Combined", "Workshop wear"]
var configuration := 3
var bend := 0
var random := RandomNumberGenerator.new()
var bolts: Array[ServiceFastener] = []
var heads: Array[MeshInstance3D] = []
var studs: Array[MeshInstance3D] = []
var flange: Node3D

func build(facility: Node3D) -> void:
	for center: Vector3 in CENTERS:
		var head := MeshInstance3D.new()
		var hex := CylinderMesh.new()
		hex.radial_segments = 6
		hex.top_radius = 0.045
		hex.bottom_radius = 0.045
		hex.height = 0.027
		head.mesh = hex
		head.material_override = facility.material(Color("#b6a57c"))
		head.position = center
		head.rotation.x = PI / 2
		add_child(head)
		heads.append(head)
		var stud := MeshInstance3D.new()
		stud.mesh = hex
		stud.material_override = facility.material(Color("#544a40"))
		var panel := get_parent() as MechanicalComponent
		panel.installed_mount.add_child(stud)
		stud.global_transform = head.global_transform
		stud.scale = Vector3(0.52, 0.45, 0.52)
		studs.append(stud)
		var washer := MeshInstance3D.new()
		var plate := CylinderMesh.new()
		plate.top_radius = 0.055
		plate.bottom_radius = 0.055
		plate.height = 0.002
		washer.mesh = plate
		washer.material_override = facility.material(Color("#373e3e"))
		washer.position = center - Vector3(0, 0, 0.005)
		washer.rotation.x = PI / 2
		add_child(washer)
	flange = facility.box(self, "Rolled corner", Vector3(0.16, 0.11, 0.024), CENTERS[0], facility.material(Color("#b57849")))
	configure(3)

func configure(index: int) -> void:
	configuration = index
	bolts.clear()
	for i in heads.size():
		var bolt := ServiceFastener.new()
		if index == 4:
			bolt.roll_condition(random, 0.35)
		elif i == 1 and index in [1, 3]:
			bolt.condition = ServiceFastener.Condition.SEIZED
		bolts.append(bolt)
	bend = 3 if index in [2, 3] else 0
	update_geometry()

func update_geometry() -> void:
	for i in heads.size():
		heads[i].visible = bolts[i].retains()
		studs[i].visible = bolts[i].condition == ServiceFastener.Condition.BROKEN
		heads[i].basis = Basis(Vector3.BACK, bolts[i].effort * 0.6) * Basis(Vector3.RIGHT, PI / 2)
	flange.visible = configuration in [2, 3]
	flange.position = CENTERS[0] + Vector3(-0.018, 0.105 - bend * 0.034, 0.025)
	flange.rotation.x = 0.12 + bend * 0.18

func hardware_at(point: Vector3) -> int:
	var local := to_local(point)
	if local.z < 0.031:
		return -1
	for i in bolts.size():
		if Vector2(local.x - CENTERS[i].x, local.y - CENTERS[i].y).length() <= 0.095:
			return i
	return -1

func retention_issue() -> String:
	for bolt in bolts:
		if bolt.retains():
			return "Remove the retaining bolts from the panel corners."
	return ""

func hint(i: int) -> String:
	if i < 0:
		return ""
	if i == 0 and bend > 0:
		return "Bent flange covers bolt · Strike corner with hammer"
	match bolts[i].condition:
		ServiceFastener.Condition.SEIZED: return "Seized bolt · Hold left mouse with wrench · Correct with arrow keys"
		ServiceFastener.Condition.BROKEN: return "Sheared bolt · Exposed stud"
		ServiceFastener.Condition.REMOVED: return "Empty bolt hole"
	return "Retaining bolt · Left-click to remove"

func take_bolt(i: int) -> String:
	if i == 0 and bend > 0 or bolts[i].condition not in [ServiceFastener.Condition.LOOSE, ServiceFastener.Condition.INTACT]:
		return hint(i)
	bolts[i].condition = ServiceFastener.Condition.REMOVED
	update_geometry()
	return "Bolt removed"
