class_name DeliverySearch
extends RefCounted
## Searches one marked rectangle. All site geometry is expressed in pad-local
## coordinates until a candidate enters the physics-space query.
const MASK := 1 | 2 | 16
const MARGIN := 0.002
const FLOOR_CLEARANCE := 0.003
const SCAN_PAGES := 4
const PAGE_SIZE := 64
var datum: Transform3D
var pad: Vector2
var space: PhysicsDirectSpaceState3D
var probes := 0
var congested := false
var solid_boxes: Array[AABB] = []
var reserved: Array[Rect2] = []
var enclosures: Array[AABB] = []
var _shape := BoxShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()

func _init(world: World3D, at: Transform3D, extent: Vector2) -> void:
	space = world.direct_space_state
	datum = at
	pad = extent
	_query.collision_mask = MASK
	_query.margin = MARGIN

	scan_enclosures()

func scan_enclosures() -> void:
	# A hollow cabinet or loosely shaped vehicle can surround a candidate
	# without a direct intersection. Reserve their occupied volumes, and the
	# slab below crane-borne loads. Scan once per request, across the entire bay.
	_shape.size = Vector3(pad.x+2.0,12.0,pad.y+2.0)
	_query.shape = _shape
	_query.transform = datum.translated_local(Vector3.UP*5.995)
	var excluded: Array[RID] = []
	for page in SCAN_PAGES:
		_query.exclude = excluded
		probes += 1
		var hits := space.intersect_shape(_query,PAGE_SIZE)
		for hit in hits:
			if excluded.has(hit.rid):
				continue
			excluded.append(hit.rid)
			var body: CollisionObject3D = hit.collider
			var only_shape := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
			if only_shape == null and body.get_child_count()==1:
				only_shape = body.get_child(0) as CollisionShape3D
			if only_shape != null and only_shape.shape is BoxShape3D and not only_shape.disabled:
				var relative := datum.affine_inverse()*only_shape.global_transform
				var aligned := absf(relative.basis.y.y)>0.99999 and (absf(relative.basis.x.x)>0.99999 or absf(relative.basis.x.z)>0.99999)
				if aligned:
					var size: Vector3 = only_shape.shape.size
					solid_boxes.append(relative*AABB(-size/2.0,size))
			var furniture := body.get_parent() as LayoutPlaceholder
			if furniture != null and not furniture.doors.is_empty():
				var size := furniture._base_size
				var box := AABB(Vector3(-size.x/2.0,0,-size.z/2.0),size)
				enclosures.append(datum.affine_inverse()*furniture.global_transform*box)
				continue
			var suspended := body.has_meta(CraneRigging.ATTACHED_META)
			var compound: bool = body is InteractableObject and body.fastened and not body.freeze
			if not (suspended or compound or body is PhysicalContainer):
				continue
			var bounds: AABB
			for child in body.get_children():
				if child is CollisionShape3D and not child.disabled and child.shape != null:
					var box: AABB = datum.affine_inverse()*child.global_transform*child.shape.get_debug_mesh().get_aabb()
					bounds = bounds.merge(box) if bounds.has_volume() else box
			if bounds.has_volume():
				if suspended and bounds.position.y > 0:
					bounds = bounds.expand(Vector3(bounds.position.x,0,bounds.position.z))
				enclosures.append(bounds.grow(0.006))
		if hits.size() < PAGE_SIZE:
			break
		if page == SCAN_PAGES-1:
			congested = true
	_query.exclude = []

## The broad query spans floor through release height. This prevents dropping
## material onto low stock or through the webs and members of a built assembly.
## A blocked compound profile can still fit beside a neighboring solid when
## its individual contact shapes and their vertical approach actually clear.
func find_site(bounds: AABB, y: float, headings: Array, components: Array = []) -> Dictionary:
	if congested:
		return {}
	for heading: float in headings:
		var rotation := Basis(Vector3.UP,heading)
		var rotated := Transform3D(rotation,Vector3.ZERO)*bounds
		var size := Vector2(rotated.size.x,rotated.size.z)
		var span := (pad-size)*0.5 - Vector2.ONE*0.005
		if span.x < 0.0 or span.y < 0.0:
			continue
		var x_sites := axis_sites(span.x,size.x,12)
		var z_sites := axis_sites(span.y,size.y,4)
		for x in x_sites:
			for z in z_sites:
				var site := Vector2(x,z)
				var footprint := Rect2(site-size*0.5,size)
				if overlaps_reserved(footprint):
					continue
				var center := rotated.get_center()
				var pose := Transform3D(rotation,Vector3(x-center.x,y,z-center.z))
				if fits(pose,bounds,components):
					reserved.append(footprint.grow(0.012))
					return {"pose":datum*pose}
	return {}

func axis_sites(span: float, width: float, limit: int) -> PackedFloat32Array:
	var sites := PackedFloat32Array([0.0])
	if span < 0.001:
		return sites
	var step := maxf(span/limit,minf(width+0.035,0.40))
	for i in range(1,ceili(span/step)+1):
		var offset := minf(span,i*step)
		sites.append(offset)
		sites.append(-offset)
	return sites

func overlaps_reserved(rect: Rect2) -> bool:
	for existing in reserved:
		if existing.intersects(rect,true):
			return true
	return false

func fits(pose: Transform3D, bounds: AABB, components: Array) -> bool:
	var occupied := pose*bounds
	var ceiling := occupied.end.y
	occupied.position.y = 0.0
	occupied.size.y = ceiling
	for solid in solid_boxes:
		if solid.position.y <= FLOOR_CLEARANCE and solid.end.y >= ceiling and solid.position.x<=occupied.position.x and solid.end.x>=occupied.end.x and solid.position.z<=occupied.position.z and solid.end.z>=occupied.end.z:
			return false
	for enclosure in enclosures:
		if enclosure.intersects(occupied):
			return false
	var top := pose.origin.y + bounds.end.y
	var floor_to_release := maxf(0.008,top-FLOOR_CLEARANCE)
	_shape.size = Vector3(bounds.size.x,floor_to_release,bounds.size.z)
	var relative := pose.translated_local(bounds.get_center())
	relative.origin.y = FLOOR_CLEARANCE + floor_to_release*0.5
	_query.shape = _shape
	_query.transform = datum*relative
	probes += 1
	if space.intersect_shape(_query,1).is_empty():
		return true
	if components.is_empty():
		return false
	# Probe each actual collider throughout its vertical drop. For world
	# stock, floor contact shortly after release must be safe too.
	var drop := maxf(0.0,pose.origin.y+bounds.position.y-FLOOR_CLEARANCE)
	for component: Array in components:
		_query.shape = component[0]
		_query.transform = datum*pose*component[2]
		_query.motion = Vector3.ZERO
		probes += 1
		if not space.intersect_shape(_query,1).is_empty():
			return false
		if drop > 0:
			_query.motion = -datum.basis.y*drop
			probes += 1
			var fraction := space.cast_motion(_query)[0]
			_query.motion = Vector3.ZERO
			if fraction < 1.0:
				return false
	return true
