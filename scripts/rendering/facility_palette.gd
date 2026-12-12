class_name FacilityPalette
extends RefCounted
## Shared finishes are immutable. Duplicate a surface before animating a status light.
## Swatches are sRGB. The three scalar columns are roughness, metalness and emission.
const SWATCHES := {
	"graphite": ["394445", 0.64, 0.03, 0.0],
	"slate": ["627576", 0.63, 0.025, 0.0],
	"teal": ["507c77", 0.52, 0.025, 0.0],
	"olive": ["828568", 0.65, 0.025, 0.0],
	"ivory": ["d8d3b9", 0.37, 0.025, 0.0],
	"cream": ["bdb69b", 0.46, 0.025, 0.0],
	"yellow": ["c5a04e", 0.57, 0.025, 0.0],
	"red": ["ad483d", 0.49, 0.025, 0.0],
	"machined": ["b0b9b3", 0.33, 0.70, 0.0],
	"stainless": ["9aa7a5", 0.31, 0.72, 0.0],
	"aluminum": ["b4b9ad", 0.36, 0.65, 0.0],
	"galvanized": ["8c9893", 0.52, 0.57, 0.0],
	"cast": ["64716c", 0.77, 0.45, 0.0],
	"plastic": ["4a5556", 0.49, 0.0, 0.0],
	"rubber": ["303837", 0.91, 0.0, 0.0],
	"concrete": ["858582", 0.96, 0.0, 0.0],
	"concrete_light": ["aaa99e", 0.92, 0.0, 0.0],
	"concrete_sealed": ["727670", 0.74, 0.0, 0.0],
	"floor_yellow": ["a38b52", 0.78, 0.0, 0.0],
	"service_green": ["3e5b50", 0.58, 0.025, 0.0],
	"roof_steel": ["7f8b88", 0.63, 0.66, 0.0],
	"ceramic": ["e0dac5", 0.33, 0.0, 0.0],
	"fabric": ["58605a", 0.91, 0.0, 0.0],
	"clerestory": ["a7c4be", 0.39, 0.15, 0.32],
	"glass": ["849d9a", 0.14, 0.0, 0.0],
	"sky_lens": ["96d7ed", 0.25, 0.08, 0.62],
	"warm_lamp": ["ffe3aa", 0.41, 0.0, 1.15],
	"cool_lamp": ["c4e4e2", 0.40, 0.0, 1.03],
}
## The albedo maps are neutral sRGB tint multipliers. Roughness is linear,
## and the OpenGL normals are derived from height at the specified tile side.
const TILE_METRES := {
	"enamel": 0.18, "brushed": 0.30, "cast": 0.22, "zinc": 0.42, "concrete": 1.20,
	"rubber": 0.20, "polymer": 0.16, "weave": 0.08, "ceramic": 0.24, "wired": 0.10,
}
const MAP_DIRECTORY := "res://data/materials/finishes/"
const FAMILY := {
	"graphite": "enamel", "slate": "enamel", "teal": "enamel", "olive": "enamel",
	"ivory": "enamel", "cream": "enamel", "yellow": "enamel", "red": "enamel",
	"service_green": "enamel", "floor_yellow": "concrete",
	"machined": "brushed", "stainless": "brushed", "aluminum": "brushed",
	"galvanized": "zinc", "roof_steel": "zinc", "cast": "cast", "plastic": "polymer",
	"rubber": "rubber", "fabric": "weave", "ceramic": "ceramic", "clerestory": "wired",
	"concrete": "concrete", "concrete_light": "concrete", "concrete_sealed": "concrete",
}
static var _cache := {}
static var _metric := {}
static var _formed := {}
static var _architecture := {}
static var _detail_maps := {}
static var _economy := false

## Settings change existing shared materials in place, including surfaces created
## before the facility read preferences. New materials inherit the current profile.
static func set_economy(enabled: bool) -> void:
	if _economy == enabled:
		return
	_economy = enabled
	for key: String in _cache:
		if FAMILY.has(key):
			_apply_detail(_cache[key], key)
			if _formed.has(key):
				_apply_detail(_formed[key], key)
			if _metric.has(key):
				_apply_detail(_metric[key], key)

static func _apply_detail(surface: StandardMaterial3D, key: String) -> void:
	var family: String = FAMILY[key]
	surface.normal_enabled = not _economy
	if _economy:
		surface.normal_texture = null
		surface.roughness_texture = null
		surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	else:
		if not _detail_maps.has(family):
			var prefix := MAP_DIRECTORY + family
			_detail_maps[family] = [load(prefix + "_roughness.png"), load(prefix + "_normal.png")]
		surface.roughness_texture = _detail_maps[family][0]
		surface.normal_texture = _detail_maps[family][1]
		surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

static func tile_metres(key: String) -> float:
	return TILE_METRES.get(FAMILY.get(key, ""), 1.0)

## Use mesh UVs on articulated/moving objects. A material and its maps are shared
## across instances. The host mesh supplies a tangent basis for normal mapping.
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
	if FAMILY.has(key):
		var prefix := MAP_DIRECTORY + String(FAMILY[key])
		surface.albedo_texture = load(prefix + "_albedo.png")
		surface.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		surface.normal_scale = 0.45 if key in ["concrete_sealed", "floor_yellow"] else 1.0
		_apply_detail(surface, key)
	if key in ["glass", "clerestory"]:
		surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		surface.albedo_color.a = 0.70 if key == "clerestory" else 0.30
	_cache[key] = surface
	return surface

## World projection keeps grain size constant on permanent, scaled wall kits.
## Never apply this version to a moving component.
static func get_metric_surface(key: String) -> StandardMaterial3D:
	if not FAMILY.has(key):
		return get_surface(key)
	if not _metric.has(key):
		var material := get_surface(key).duplicate(false) as StandardMaterial3D
		material.resource_name = key + "_metric"
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3.ONE / tile_metres(key)
		_metric[key] = material
	return _metric[key]


## Fresh powder coat and turned stock. Keep the machining grain in the
## highlights without printing the repeating albedo of the Hall onto each part.
static func get_formed_surface(key: String) -> StandardMaterial3D:
	if not FAMILY.has(key):
		return get_surface(key)
	if not _formed.has(key):
		var finish := get_surface(key).duplicate(false) as StandardMaterial3D
		finish.resource_name = key + "_formed"
		finish.albedo_texture = null
		finish.vertex_color_use_as_albedo = true
		finish.normal_scale = 0.18 if FAMILY[key] == "enamel" else 0.32
		if FAMILY[key] == "enamel":
			finish.roughness = clampf(finish.roughness, 0.34, 0.47)
		_formed[key] = finish
	return _formed[key]

## Broad fixed surfaces use constant roughness and no tiled colour or relief.
## Keep this cache independent of the detail toggles on machines and props.
## The darker backing remains visible in the gaps between precast faces.
static func architecture(key: String, backing := false) -> StandardMaterial3D:
	var slot := key + ("_backing" if backing else "_architecture")
	if not _architecture.has(slot):
		var finish := StandardMaterial3D.new()
		var values: Array = SWATCHES[key]
		var tint := Color(values[0])
		var gain := 0.96
		if FAMILY.get(key) == "concrete":
			gain = 0.80 if backing else 0.94
		elif FAMILY.get(key) in ["zinc","cast"]:
			gain = 0.91
		finish.resource_name = slot
		finish.albedo_color = Color(tint.r*gain,tint.g*gain,tint.b*gain)
		finish.vertex_color_use_as_albedo = true
		finish.roughness = values[1]
		finish.metallic = values[2]
		_architecture[slot] = finish
	return _architecture[slot]
