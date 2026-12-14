# RD-030A.1 · Structural stock weld matrix

Godot 4.8 stable · Jolt · 31 recipes · 225 joint trials · 257 checks

The [catalog fixture](../../tests/fixtures/rd030a1/catalog.gd) enumerates [ScrapCatalog.entries()](../../scripts/scrap/scrap_catalog.gd) and creates each article through the stock supply. Each trial uses a separate 500 × 430 × 18 mm plate as its partner, including the test of that plate recipe itself. Frozen poses isolate seam finding from settling. These counts measure recognition and retention, with deposition and cold recovery verified separately.

At `b7102cf`, **74 of 188 expected contacts failed**. The resolver filtered out all six polygonal prisms and all six round articles at shape selection. The two triangular gussets missed every straight perimeter segment, including both diagonals. The three ordinary plate sizes passed against ordinary plate in the poses below. Plate against gusset failed consistently. All 37 deliberate exclusions held.

The corrected resolver passed all **188 positive contacts and 37 exclusions**. For the round articles the new support covers a longitudinal contact line on a flat backing. The grazing setup verifies geometry under clear sight. Steep viewing angles can hide the contact behind the stock.

## Reading the results

- **Flat** counts lap, flush butt, outside corner, perpendicular T and 32° lean. The lean includes three-axis rotation of the pair.
- **Outline** counts individual edges around the lower extrusion perimeter, including the four chamfers on the 5 t casting. Each edge is independently brought into view and tested on rotated stock.
- **Axial** tests a round article along the straight line where its outside wall touches the plate. The eye grazes the plate to avoid a sightline through steel.
- **Partial** slides the plate by 250 mm in a rotated assembly. This shortens the contact to the supported interval.
- **Denied** counts the 8 mm gap for every recipe and an end-on rim for each round recipe. Circular rims, bore arcs and curved wraps remain unsupported. Tube partition lines and render facets do not define weld runs.
- Fractions show trials passed over trials exercised. A dash means the geometry does not use that test. **Misses** gives the number of failed trials before the correction.

Each positive requires both correct article identities, the intended point and axis, the expected clipped length within 0.1 mm, material revalidation at the target and both endpoints, and rejection 2 mm beyond the endpoint. Each negative requires both acquisition and pair validation to refuse the joint.

| Recipe | Collision | Flat | Outline | Axial | Partial | Denied | Misses at baseline |
|---|---|---:|---:|---:|---:|---:|---:|
| `flat_bar_320mm` | Box | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `flat_bar_650mm` | Box | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `flat_bar_1250mm` | Box | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `angle_iron_320mm` | Box × 2 | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `angle_iron_650mm` | Box × 2 | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `angle_iron_1250mm` | Box × 2 | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `square_tube_400mm` | Box × 4 | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `square_tube_750mm` | Box × 4 | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `square_tube_1250mm` | Box × 4 | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `round_tube_400mm` | Convex × 12 | — | — | 1/1 | 1/1 | 2/2 | 2 |
| `round_tube_800mm` | Convex × 12 | — | — | 1/1 | 1/1 | 2/2 | 2 |
| `steel_rod_350mm` | Cylinder | — | — | 1/1 | 1/1 | 2/2 | 2 |
| `steel_rod_750mm` | Cylinder | — | — | 1/1 | 1/1 | 2/2 | 2 |
| `steel_rod_1400mm` | Cylinder | — | — | 1/1 | 1/1 | 2/2 | 2 |
| `flat_plate_280mm` | Box | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `flat_plate_500mm` | Box | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `flat_plate_750mm` | Box | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `triangular_gusset_240mm` | Convex | 5/5 | 3/3 | — | 1/1 | 1/1 | 9 |
| `triangular_gusset_440mm` | Convex | 5/5 | 3/3 | — | 1/1 | 1/1 | 9 |
| `rectangular_gusset_320mm` | Box | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `channel_380mm` | Box × 3 | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `channel_800mm` | Box × 3 | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `solid_block_130mm` | Box | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `solid_block_220mm` | Box | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `irregular_250mm` | Convex | 5/5 | 4/4 | — | 1/1 | 1/1 | 10 |
| `irregular_380mm` | Convex | 5/5 | 4/4 | — | 1/1 | 1/1 | 10 |
| `irregular_490mm` | Convex | 5/5 | 4/4 | — | 1/1 | 1/1 | 10 |
| `industrial_flat_20ft` | Box | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `industrial_round_20ft` | Cylinder | — | — | 1/1 | 1/1 | 2/2 | 2 |
| `industrial_w12x50_30ft` | Box × 3 | 5/5 | — | — | 1/1 | 1/1 | 0 |
| `industrial_casting_5t` | Convex | 5/5 | 8/8 | — | 1/1 | 1/1 | 14 |

## Reproduction

Run from the imported project root. For a baseline comparison, copy just this fixture into a separate checkout at `b7102cf` and run the same command. Each STOCK line identifies the recipe, live shape counts and individual outcomes.

```bash
"${GODOT_BIN:-godot48}" --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a1/catalog.gd
```
