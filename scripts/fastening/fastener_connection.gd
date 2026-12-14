class_name FastenerConnection
extends MechanicalConnection

var a: PhysicsBody3D
var b: PhysicsBody3D
var id: int
var created_revision: int
var latched := false
var bolts: Array[InstalledFastener] = []
var welds: Array[WeldSegment] = []

func other(body: PhysicsBody3D) -> PhysicsBody3D:
	return b if body == a else a

func empty() -> bool:
	return not latched and bolts.is_empty() and welds.is_empty()

func weld_summary() -> String:
	var length := 0.0
	var rating := 0.0
	for bead in welds:
		length += bead.start.distance_to(bead.end)
		rating += bead.strength()
	return "WELD · %s ↔ %s · %.1f mm · rating %.1f · intact" % [WorldEntities.id_for(a), WorldEntities.id_for(b), length*1000, rating]

## Direct load and moment use equivalent contact weights. A 25.4 mm
## bead has the same direct share as a single bolt regardless of sampling.
func estimate(point: Vector3, force: Vector3) -> void:
	if empty() or latched:
		return
	var contacts: Array = []
	contacts.append_array(bolts)
	contacts.append_array(welds)
	var weights: Array[float] = []
	var total := 0.0
	var center := Vector3.ZERO
	for contact in contacts:
		var weight := 1.0
		if contact is WeldSegment:
			weight = contact.start.distance_to(contact.end) / WeldSegment.INCH
		weights.append(weight)
		center += contact.head() * weight
		total += weight
	center /= total
	var moment := (point - center).cross(force)
	var axis := moment.normalized()
	var spread := 0.0
	var radii: Array[float] = []
	for i in contacts.size():
		var radius: float = (contacts[i].head() - center).cross(axis).length()
		radii.append(radius)
		spread += radius * radius * weights[i]
	var direct := force.length() / total
	var denominator := maxf(spread, total * 0.035 * 0.035)
	for index in contacts.size():
		contacts[index].load_estimate = weights[index] * (direct + moment.length() * maxf(radii[index], 0.035) / denominator)
