# Fabrication stock and personnel doorways

## Stock on the delivery pad

The old rack assigned every generated article the Facility's machined-hardware finish (roughness 0.33, metallic 0.70). The revised raw steel uses a moderately dark silver-grey base, roughness 0.73 and metallic 0.31. Rolled surfaces carry sparse, low-frequency oxidation; a directional cut end has a brighter finish and roughness of about 0.64. The 5 t casting uses a darker, rougher finish. The existing painted structural members and installed fastener retain their distinct materials.

[Matched Shift, Overcast and Economy stock comparisons](visuals/stock.webp) show the same five catalog recipes, serials 201–205, in identical poses inside the delivery pad. The camera looks along the W12×50 beam with its cut end in view. An angle sits in front of the lower flange, a square tube rests diagonally on a plate, and a round bar sits behind the beam. The flange edges, web, cut ends, open angle and contact line remain distinguishable in the three presets. The [restored bolt and cabinet views](visuals/cabinet-and-joint.webp) show the original fastener with serial 41 on a plate-and-rod assembly under those lights.

The seed is the first 48 bits of SHA-256 of the complete persistent ID, divided into three bounded spatial offsets. The shader combines each rendered section's local transform with its vertex positions, so rotation, translation and assembly membership do not move its pattern across the surface. The industrial-stock suite passed **75 checks**. It dispensed articles with their normal UI, loaded a bolted pair from the RD-019 fixture, saved the live world, rebuilt it from disk and compared the seeds on both sides. It also removed the fastener, moved and rotated the rod, and checked its material coordinates.

## Why the personnel header striped

In RD-020A the steel header and structural lintel both ran along **y = 2.450 m** at the shared Hall/Chamber doorway. Their overlapping undersides covered the same pixels. The jamb cheeks also overlapped the wall at **x = ±0.900 m**. A moving camera exposed bands of concrete through the steel. Switching all shadow lights off retained the stripes. Increasing the camera near plane changed the pattern. Temporarily hiding the lintel render mesh on the original build eliminated it. [Matched source diagnosis](visuals/door-reproduction.webp)

The chamber and both storage-cell doors now use one lining builder. Each inner steel surface stands 8 mm inboard of its concrete opening. The primary steel soffit is at y = 2.442 m. The three structural opening colliders retain their dimensions. The storage doors retain their existing 8 mm reveal.

The following counts are neighboring horizontal or vertical pixel pairs differing by more than 16 grayscale levels inside the exposed soffit. The four test points span x = ±0.80 m and z = 6.02–6.18 m; both endpoints of a measured pair must lie inside their projected polygon. The region contained about 30,650 pixels at 1024 × 576.

| Identical oblique view | RD-020A transitions | RD-021 transitions |
| --- | ---: | ---: |
| Shift lighting, 50 mm near plane | 386 | 0 |
| All light shadows off, 50 mm near plane | 386 | 0 |
| All light shadows off, 150 mm near plane | 1,903 | 0 |
| Shadows off, lintel render mesh hidden | 0 | 0 |

The [ten-position camera sweep](visuals/door-sweep.mp4) compares the same trajectory on each build. The [gameplay and storage doorway views](visuals/doorways.webp) cover ordinary first-person and third-person distance and close oblique views of both cell entrances. The restored locker's shelf nose, divider, door edges and toolbox were also reviewed in all three light presets. A separate [open and closed case inspection](visuals/container-review.webp) exercised both the restored toolbox and crate through the shared physical search view. The rim joints, lid liner and tag edges stayed clean at the sampled angles. The engineering hall suite passed **57 checks**, including the lining positions, head-to-jamb joints, physical aperture, and crossing the original threshold.

## Reproduce

The [capture driver](../../tests/fixtures/rd021_visual_review.gd) runs on either revision using the same retained world. The reference is commit `2bce1dc6b9234d38a46976aff4fec3a39d318cf8`. Images were captured with Godot 4.7.2 and the OpenGL compatibility renderer on Mesa llvmpipe. Run from a graphical session with a 1024 × 576 viewport. Use the new driver's absolute path when running against the reference checkout.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 1024x576 \
  --fixed-fps 60 --script tests/fixtures/rd021_visual_review.gd -- \
  "$PWD/tests/fixtures/rd019-world-v1.json" /tmp/rd021-visual-review
godot --headless --fixed-fps 60 --script tests/validate_industrial_stock.gd
godot --headless --fixed-fps 60 --script tests/validate_engineering_hall.gd
```
