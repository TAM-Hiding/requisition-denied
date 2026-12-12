extends "res://tests/fixtures/rd026/benchmark.gd"
## Fixed inspection cameras in Hall metres. The lower row of each plate is
## close enough to judge the surface at observation-probe scale.
const SHOTS := {
	"wall": [Vector3(4.1,1.65,4.45), Vector3(9.08,3.08,3.25), 63.0],
	"wall-close": [Vector3(8.59,2.47,3.48), Vector3(9.11,2.21,3.07), 72.0],
	"floor": [Vector3(-.5,1.65,5.35), Vector3(1.28,0,8.35), 65.0],
	"floor-close": [Vector3(1.97,.22,6.5), Vector3(2.28,0,6.12), 69.0],
	"ceiling": [Vector3(1.7,1.65,8.7), Vector3(1.4,11.25,12.0), 68.0],
	"ceiling-close": [Vector3(.65,10.81,8.16), Vector3(.93,11.30,8.55), 76.0],
	"aisle": [Vector3(.6,1.65,3.6), Vector3(-1.3,2.65,21.5), 70.0],
}
func render() -> void:
	var output := OS.get_environment("RD026_CAPTURE")
	check(not output.is_empty(), "Provide RD026_CAPTURE")
	if output.is_empty():
		return
	paused = true
	var camera := Camera3D.new()
	hall.add_child(camera)
	camera.near = .016
	camera.make_current()
	for key: String in SHOTS:
		var view: Array = SHOTS[key]
		camera.fov = view[2]
		camera.look_at_from_position(hall.to_global(view[0]),hall.to_global(view[1]))
		await capture(key,output)

func audit() -> void:
	var bay: MeshInstance3D = hall.get_node("HallEnvelope/FrameBay1")
	var expected := ["concrete","concrete_light","concrete_sealed","service_green",
		"roof_steel","graphite","cast","floor_yellow"]
	for mode in ["shift","economy","shift"]:
		FacilityLighting.apply(facility, mode)
		var found := []
		for i in bay.mesh.get_surface_count():
			var key := bay.mesh.surface_get_material(i).resource_name
			if not key in expected:
				continue
			found.append(key)
			var finish := bay.get_active_material(i) as StandardMaterial3D
			check(finish != FacilityPalette.get_metric_surface(key) and finish != FacilityPalette.get_surface(key),
				"Architecture has a dedicated material for "+key)
			check(not finish.albedo_texture and not finish.roughness_texture and not finish.normal_enabled
				and not finish.normal_texture, "Broad surface remains smooth in "+mode+" for "+key)
		for key in expected:
			check(key in found, "Expected Hall surface "+key)
		var equipment := FacilityPalette.get_formed_surface("teal")
		check(equipment.normal_enabled == (mode != "economy") and is_equal_approx(equipment.normal_scale,.18),
			"Machinery retains its authored detail in "+mode)
