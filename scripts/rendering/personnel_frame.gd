class_name PersonnelFrame
extends RefCounted

## Steel lining wraps the concrete opening. Its soffit and inner cheeks have a
## positive reveal, so the operator sees steel on every side of the threshold.
const REVEAL := 0.008

static func build(parent: Node3D, center: Vector3, width: float, height: float, band: float,
		depth: float, finish: Material, prefix := "Door") -> void:
	var jamb_height := height - REVEAL
	var inner_width := width - 2.0 * REVEAL
	for side: float in [-1.0, 1.0]:
		member(parent, prefix+"Jamb", Vector3(band, jamb_height, depth),
			center + Vector3(side*(inner_width+band)*0.5, jamb_height*0.5, 0), finish)
	member(parent, prefix+"Head", Vector3(inner_width+2.0*band, band, depth),
		center + Vector3.UP*(jamb_height+band*0.5), finish)

static func member(parent: Node3D, title: String, size: Vector3, at: Vector3, finish: Material) -> void:
	var panel := MeshInstance3D.new()
	panel.name = title
	var cube := BoxMesh.new()
	cube.size = size
	panel.mesh = cube
	panel.material_override = finish
	panel.position = at
	parent.add_child(panel, true)
