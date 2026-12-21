class_name VehicleCatalog
extends RefCounted
## Dimensions are manufacturing envelopes in metres. Keep these separate from
## the original stock catalog and its stable terminal indices.
const BATTERY_WH := [180.0, 720.0, 2400.0]
const BATTERY_W := [400.0, 1200.0, 4500.0]
const SPRINT := "battery_sprint"
const MOTOR_W := [300.0, 800.0, 2000.0]
const MOTOR_FORCE := [125.0, 350.0, 900.0]
const RADII := [0.17, 0.23, 0.29]
const STAGES := ["I", "II", "III"]

static func item(recipe: String, kind: String, title: String, mass: float, size: Vector3) -> Dictionary:
	return {"recipe":recipe,"kind":kind,"module_kind":kind,"title":title,"category":"Vehicle modules","icon":"◇",
		"mass":mass,"size":size,"stage":1,"handedness":0,"capacity_wh":0.0,"power_w":0.0,
		"motor_force_n":0.0,"wheel_radius":0.0,"industrial":true}

static func entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = [
		item("veh_cluster","cluster","VC-1 · Drive control cluster",5.5,Vector3(0.25,0.13,0.22)),
		item("veh_seat","seat","OS-1 · Operator seat",11.0,Vector3(0.42,0.72,0.53)),
		item("veh_eye","eye","LE-15 · Lifting eye",1.4,Vector3(0.16,0.14,0.12)),
		item("veh_caster","caster","CS-1 · Passive caster",3.5,Vector3(0.18,0.24,0.18)),
	]
	result[3].wheel_radius = 0.10
	var sprint: Dictionary
	for i in 3:
		var scale_factor: float = [1.0,1.35,1.7][i]
		var tag: String = STAGES[i]
		var battery := item("veh_battery_%d" % (i+1),"battery","BP-%s · Traction battery" % tag,
			[8.0,24.0,74.0][i],Vector3(0.29,0.19,0.25)*scale_factor)
		battery.merge({"stage":i+1,"capacity_wh":BATTERY_WH[i],"power_w":BATTERY_W[i]},true)
		result.append(battery)
		if i==1:
			# BP-II electrical variant, same tray and mass distribution.
			sprint = battery.duplicate()
			sprint.recipe = SPRINT
			sprint.title = "BP-II S · Sprint battery"
			sprint.power_w = 7000.0
			sprint.description = "High discharge · BS-II tray · 720 Wh · 7 kW continuous."
		for hand: int in [1,-1]:
			var side := "left" if hand == 1 else "right"
			var wheel := item("veh_wheel_%d_%s" % [i+1,side],"wheel","MW-%s · %s-hand Mecanum" % [tag,side.capitalize()],
				[6.4,14.0,33.0][i],Vector3(0.23*scale_factor,2.0*RADII[i]+0.04,2.0*RADII[i]))
			wheel.merge({"stage":i+1,"handedness":hand,"wheel_radius":RADII[i],
				"power_w":MOTOR_W[i],"motor_force_n":MOTOR_FORCE[i]},true)
			result.append(wheel)
	# Append after the original 13 entries to preserve every terminal index.
	result.append(sprint)
	for entry in result:
		match entry.kind:
			"battery":
				entry.center_of_mass = Vector3.UP * entry.size.y * 0.46
			"seat":
				entry.center_of_mass = Vector3(0,0.255,0.045)
			"eye":
				entry.center_of_mass = Vector3.UP * 0.048
			"cluster":
				entry.center_of_mass = Vector3.UP * 0.055
			"wheel", "caster":
				entry.center_of_mass = Vector3.UP * entry.wheel_radius * 0.15
	return result

static func by_recipe(recipe: String) -> Dictionary:
	for entry in entries():
		if entry.recipe == recipe:
			return entry
	return {}
