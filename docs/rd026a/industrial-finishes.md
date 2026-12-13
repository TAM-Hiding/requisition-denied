# Industrial finishes

![Ten manufactured finishes on a flat test face and rounded cap](finish-samples.webp)

The reference plates are 200 mm wide. Godot renders each plate and cap under the same neutral sky and directional light using the production Compatibility materials. The cap shows how the highlight changes with surface curvature. The flat face shows the finish at its authored scale.

| Finish | Palette examples | Tile side | Surface detail |
| --- | --- | ---: | --- |
| Spray enamel | `teal`, `service_green`, `ivory`, `yellow` | 180 mm | Shallow orange peel and uneven coating thickness. The dielectric paint carries the highlight. |
| Brushed metal | `machined`, `stainless`, `aluminum` | 300 mm | Directional abrasive passes, with correlated polish in the roughness map. Orient mesh U along the grain. |
| Cast metal | `cast` | 220 mm | Sand-grain relief and recessed casting pores. |
| Galvanized sheet | `galvanized`, `roof_steel` | 420 mm | Zinc spangles have individual growth directions and facet boundaries. |
| Concrete and floor paint | `concrete`, `concrete_light`, `concrete_sealed`, `floor_yellow` | 1.20 m | Aggregate, shallow voids and trowel variation. Sealing and floor paint reduce the normal strength. |
| Molded rubber | `rubber` | 200 mm | Fine-grained surface and broad, diffuse reflection. |
| Molded polymer | `plastic` | 160 mm | Rounded stipple with tighter highlights than rubber. |
| Woven webbing | `fabric` | 80 mm | Alternating 2.5 mm warp and weft. |
| Glazed ceramic | `ceramic` | 240 mm | Small variations in glaze height and polish. |
| Wired clerestory | `clerestory` | 100 mm | Embedded 0.8 mm wire on 12.5 mm centers, pale transmitted color and slight surface ripple. |

**Authoring.** The generator writes original periodic 256 × 256 PNGs. Each family has a neutral sRGB albedo tint, a linear roughness multiplier and an OpenGL tangent-space normal map. Heights are in millimetres. Wrapped central differences convert them to slopes using the physical tile width. Mipmaps are enabled on all three maps. The 30 source PNGs occupy 1.05 MB. Shift and Overcast use all three maps. Economy samples the same albedo with ordinary mip filtering and uses scalar roughness and the mesh normal. Switching profiles updates existing instances as well as newly issued parts. The many enamel colors, masonry tones and plated metals reuse the same family textures.

**Mapping.** Use `FacilityPalette.get_surface(key)` on moving parts. Supply UVs and tangents and map each unit of UV space to `FacilityPalette.tile_metres(key)` metres. Use `get_metric_surface(key)` for fixed walls, ducts and pipes with stretched or missing UVs. It caches a world-triplanar material at the same physical scale. Put data plates, hand contact, paint loss, slab joints and fastener witness marks on the individual asset. Put generic milling, casting and coating texture in the tile.

**Reproduction.** From the project root, run the following commands. The generator requires NumPy, SciPy and Pillow. Runtime loads the checked-in textures directly. The last command renders the reference plates on a desktop display.

```sh
python3 tools/materials/build_finishes.py
godot --headless --editor --path . --import
godot --headless --fixed-fps 60 --path . --script tests/validate_facility_art.gd
godot --path . --rendering-method gl_compatibility --script tools/materials/render_samples.gd -- /tmp/finish-samples.webp
```
