class_name WeldSegment
extends RefCounted
## A finite bead between two members. Both material frames survive a fracture.
const INCH := 0.0254
const MAX_LENGTH := 0.012
var id: int
var group_id: int
var a: PhysicsBody3D
var b: PhysicsBody3D
var start: Vector3
var end: Vector3
var normal: Vector3
var back_start: Vector3
var back_end: Vector3
var broken := false
var failed_a_id := ""
var failed_b_id := ""
var failure_source := ""
var load_estimate := 0.0
var visual: Node3D

func strength() -> float:
	return FasteningTool.GRADES[0].strength * start.distance_to(end) / INCH

func head() -> Vector3:
	return a.to_global((start + end) * 0.5)

func show_bead(hot: bool) -> void:
	if is_instance_valid(visual):
		visual.queue_free()
	if is_instance_valid(a) and not a.is_queued_for_deletion():
		visual = FusionEffects.bead(start, end, normal, broken, hot)
		a.add_child(visual)

## Clip a stroke against existing material, including reversed traversals.
## Return uncovered distances on the proposed segment in metres.
static func uncovered(group: FastenerConnection, p: Vector3, q: Vector3) -> Array:
	var spans := [Vector2(0, p.distance_to(q))]
	var axis := p.direction_to(q)
	if group == null:
		return spans
	for bead in group.welds:
		var u := bead.a.to_global(bead.start) - p
		var v := bead.a.to_global(bead.end) - p
		if u.cross(axis).length() > 0.005 or v.cross(axis).length() > 0.005:
			continue
		var lo := minf(u.dot(axis), v.dot(axis))
		var hi := maxf(u.dot(axis), v.dot(axis))
		var rest := []
		for span: Vector2 in spans:
			if hi <= span.x or span.y <= lo:
				rest.append(span)
			else:
				if lo - span.x >= 0.0005:
					rest.append(Vector2(span.x, lo))
				if span.y - hi >= 0.0005:
					rest.append(Vector2(hi, span.y))
		spans = rest
		if spans.is_empty():
			break
	return spans
