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
	"sky_lens": ["96d7ed", 0.25, 0.08, 0.62],
	"warm_lamp": ["ffe3aa", 0.41, 0.0, 1.15],
	"cool_lamp": ["c4e4e2", 0.40, 0.0, 1.03],
}
static var _cache := {}
static var _galvanized_texture: ImageTexture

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
	if key == "galvanized":
		surface.albedo_texture = galvanized_texture()
		surface.uv1_triplanar = true
		surface.uv1_world_triplanar = true
		surface.uv1_scale = Vector3.ONE * 3.0
	_cache[key] = surface
	return surface

## A seamless finish tile. The albedo variation stays subdued;
## panel seams and service wear are modeled separately at their real size.
static func galvanized_texture() -> ImageTexture:
	if _galvanized_texture == null:
		var noise := FastNoiseLite.new()
		noise.seed = 2604
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		noise.frequency = 0.115
		var tile := noise.get_seamless_image(128, 128)
		tile.convert(Image.FORMAT_RGB8)
		for y in tile.get_height():
			for x in tile.get_width():
				var shade := remap(tile.get_pixel(x, y).r, 0.0, 1.0, 0.87, 1.0)
				tile.set_pixel(x, y, Color(shade, shade, shade))
		tile.generate_mipmaps()
		_galvanized_texture = ImageTexture.create_from_image(tile)
	return _galvanized_texture
