class_name OemCatalog
extends RefCounted

const Rack := preload("res://scripts/robotics/service_rack.gd")
const Fork := preload("res://scripts/robotics/fork.gd")
const FlatPower := preload("res://scripts/robotics/flat_power.gd")
const OPTICAL := [&"camera",&"head"]
const SOCKETS := [&"cluster_socket",&"battery_socket"]
const ARTICULATED := [&"arm",&"leg",&"head"]

static func entries() -> Array[Dictionary]:
	var articles: Array[Dictionary] = []
	articles.append_array(OemFrames.entries())
	articles.append_array(OemLimbs.entries())
	articles.append_array(OemOptics.entries())
	articles.append_array(OemPlatform.entries())
	articles.append_array(OemLimbs.wayfarer_arms())
	articles.append_array(OemLimbs.wayfarer_legs())
	articles.append_array(FlatPower.entries())
	articles.append_array(OemLimbs.starter_arms())
	articles.append_array(OemLimbs.spring_legs())
	articles.append_array(Fork.entries())
	articles.append(Rack.article())
	return articles

static func build(body: VehicleModule, entry: Dictionary) -> void:
	if FlatPower.is_pack(entry.recipe) or FlatPower.is_socket(entry.recipe):
		FlatPower.build(body,entry)
		return
	match body.module_kind:
		&"service_stand": Rack.build(body)
		&"fork": Fork.build(body,entry)
		&"leg", &"arm": OemLimbs.build(body,entry)
		&"head", &"camera": OemOptics.build(body,entry)
		&"deck": OemPlatform.build(body,entry)
		_: OemFrames.build(body,entry)

static func pose(body: VehicleModule, value: float) -> void:
	body.oem_pose = clampf(value,-1,1)
	match body.module_kind:
		&"arm", &"leg": OemLimbs.pose(body,body.oem_pose)
		&"head": OemOptics.pose(body,body.oem_pose)
