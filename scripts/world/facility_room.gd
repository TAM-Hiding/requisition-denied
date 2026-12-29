class_name FacilityRoom
extends Node3D
@export var facility := "THE FACILITY"
@export var sector := ""
@export var title := ""
@export var room_id := ""
@export var bounds := AABB()
# Connected volumes in this room's local frame share its identity.
var footprint := PackedVector2Array()
var extensions: Array[AABB] = []

func contains_point(point: Vector3) -> bool:
	var local := to_local(point)
	if bounds.has_point(local):
		return footprint.is_empty() or Geometry2D.is_point_in_polygon(Vector2(local.x,local.z),footprint)
	for region in extensions:
		if region.has_point(local):
			return true
	return false

func readout() -> String:
	var prefix := facility if sector.is_empty() else "%s / %s" % [facility, sector]
	return "ICF-01 WAYFARER\n%s\n%s  ·  ROOM %s" % [title, prefix, room_id]
