class_name FacilityPalette
extends RefCounted
## Shared finishes are immutable. Duplicate a surface before animating a status light.
## Swatches are sRGB. The three scalar columns are roughness, metalness and emission.
const SWATCHES := {
	"graphite": ["394445", 0.64, 0.23, 0.0],
	"slate": ["627576", 0.63, 0.18, 0.0],
	"teal": ["507c77", 0.52, 0.19, 0.0],
	"olive": ["828568", 0.65, 0.16, 0.0],
	"ivory": ["d8d3b9", 0.37, 0.15, 0.0],
	"cream": ["bdb69b", 0.46, 0.17, 0.0],
	"yellow": ["c5a04e", 0.57, 0.16, 0.0],
	"red": ["ad483d", 0.49, 0.20, 0.0],
	"machined": ["b0b9b3", 0.33, 0.70, 0.0],
	"cast": ["64716c", 0.77, 0.45, 0.0],
	"plastic": ["4a5556", 0.49, 0.0, 0.0],
	"rubber": ["303837", 0.91, 0.0, 0.0],
	"concrete": ["858582", 0.96, 0.0, 0.0],
	"concrete_light": ["aaa99e", 0.92, 0.0, 0.0],
	"sky_lens": ["96d7ed", 0.25, 0.08, 0.62],
	"warm_lamp": ["ffe3aa", 0.41, 0.0, 1.15],
	"cool_lamp": ["c4e4e2", 0.40, 0.0, 1.03],
}
static var _cache := {}

static func get_surface(key: String) -> StandardMaterial3D:
	if _cache.has(key):
		return _cache[key]
	var values: Array = SWATCHES[key]
	var surface := StandardMaterial3D.new()
	surface.resource_name = key
	surface.albedo_color = Color(values[0])
	surface.roughness = values[1]
	surface.metallic = values[2]
	if values[3] > 0.0:
		surface.emission_enabled = true
		surface.emission = surface.albedo_color
		surface.emission_energy_multiplier = values[3]
	_cache[key] = surface
	return surface
