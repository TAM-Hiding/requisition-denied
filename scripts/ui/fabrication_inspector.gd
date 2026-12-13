class_name FabricationInspector
extends MeshInstance3D
## Read-only geometry for the selected fastening island. Store endpoints in
## solver-root coordinates so they follow it without rebuilding the mesh.
var selected: PhysicsBody3D
var solver: PhysicsBody3D
var revision := -1
var summary := ""
var bolt_count := 0
var anchor_count := 0
var _lines := ImmediateMesh.new()
var _ink := StandardMaterial3D.new()

func _ready() -> void:
	mesh = _lines
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ink.vertex_color_use_as_albedo = true
	_ink.no_depth_test = true
	hide()

func clear_selection() -> void:
	hide()
	selected = null
	solver = null
	revision = -1
	summary = ""
	bolt_count = 0
	anchor_count = 0
	if _lines.get_surface_count() > 0:
		_lines.clear_surfaces()

func inspect(part: PhysicsBody3D, system: FasteningSystem) -> void:
	if not system.usable_body(part):
		clear_selection()
		return
	var body := system.physics_root(part)
	if not system.usable_body(body):
		clear_selection()
		summary = "INVALID · NO LIVE SOLVER ROOT"
		return
	if selected != part or solver != body or revision != system.connection_revision:
		selected = part
		solver = body
		revision = system.connection_revision
		_rebuild(system)
	global_transform = body.global_transform
	visible = bolt_count > 0

func identity(body: Node) -> String:
	var id := WorldEntities.id_for(body)
	return id if not id.is_empty() else str(body.name)

func _rebuild(system: FasteningSystem) -> void:
	_lines.clear_surfaces()
	bolt_count = 0
	anchor_count = 0
	var seams := PackedStringArray()
	var members := system.connected_members(selected)
	var mass_kg := 0.0
	for member in members:
		if member is RigidBody3D:
			mass_kg += system.uncombined_mass(member)
		if system.anchored(member):
			anchor_count += 1
	for group in system.connections:
		if not system.usable_body(group.a) or not system.usable_body(group.b):
			continue
		if system.physics_root(group.a) != solver:
			continue
		if not group.welds.is_empty() and selected in [group.a, group.b]:
			seams.append(group.weld_summary())
		var fixed := system.anchored(group.a) or system.anchored(group.b)
		for bolt in group.bolts:
			if bolt_count == 0:
				_lines.surface_begin(Mesh.PRIMITIVE_LINES, _ink)
			bolt_count += 1
			var a := solver.to_local(bolt.head())
			var b := solver.to_local(bolt.b.to_global(bolt.local_b))
			_lines.surface_set_color(Color("ffb536") if fixed else Color("41fff2"))
			_lines.surface_add_vertex(a)
			_lines.surface_add_vertex(b)
			for p: Vector3 in [a,b]:
				for axis: Vector3 in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
					_lines.surface_add_vertex(p-axis*0.014)
					_lines.surface_add_vertex(p+axis*0.014)
	if bolt_count:
		_lines.surface_end()
	summary = "PART  %s\nROOT  %s\n%.1f kg   ·   %d components   ·   %d bolts   ·   %d fixed anchors" % [
		identity(selected),identity(solver),mass_kg,members.size(),bolt_count,anchor_count]
	for bead in system.failed_welds:
		if selected in [bead.a,bead.b]:
			seams.append("WELD #%d · %.1f mm · failed · %s" % [bead.id, bead.start.distance_to(bead.end)*1000, bead.failure_source])
			break
	if not seams.is_empty():
		summary += "\n" + "\n".join(seams.slice(0,3))
