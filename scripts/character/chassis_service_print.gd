extends RefCounted
## Four original maintenance stencils share one transparent, mipmapped sheet.
enum Mark { FRAME_ID, AXLE, AURORA, ACCESS }
const SHEET := preload("res://data/materials/chassis/service_print.svg")
static var inks: Dictionary[int, StandardMaterial3D] = {}

static func ink(mark: Mark) -> StandardMaterial3D:
	if not inks.has(mark):
		var material := StandardMaterial3D.new()
		material.albedo_texture = SHEET
		material.roughness = .60
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		material.alpha_scissor_threshold = .36
		material.uv1_scale = Vector3(.5,.5,1)
		material.uv1_offset = Vector3((mark % 2)*.5, floorf(float(mark)/2)*.5,0)
		inks[mark] = material
	return inks[mark]

static func applied(parent: Node3D, mark: Mark, at: Vector3, normal: Vector3, width: float) -> void:
	var transfer := MeshInstance3D.new()
	var face := QuadMesh.new()
	face.size = Vector2(width,width*.5)
	transfer.mesh = face
	transfer.material_override = ink(mark)
	transfer.transform = Transform3D(Basis.looking_at(-normal.normalized(),Vector3.UP),at)
	transfer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(transfer)
