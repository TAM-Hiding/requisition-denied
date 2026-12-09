class_name FacilityRoom
extends Node3D
@export var facility := "THE FACILITY"
@export var sector := ""
@export var title := ""
@export var room_id := ""
@export var bounds := AABB()

func contains_point(point: Vector3) -> bool:
	return bounds.has_point(to_local(point))

func readout() -> String:
	var prefix := facility if sector.is_empty() else "%s / %s" % [facility, sector]
	return "ICF-01 WAYFARER\n%s\n%s  ·  ROOM %s" % [title, prefix, room_id]
