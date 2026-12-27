# Flat packs and receivers

At the Hall terminal, open **OEM Parts → Other**, scroll past the older hardware and select **BP-02 · Compact**. Drag the turntable to inspect the marked face. Deliver the pack, select **BS-02 · Compact receiver** and deliver that too. Find the pair on the Hall pad. [Receiver service](receivers.md) covers installation. For an assembled example use **Hall Jigs → P**.

## Picking a pack

Dimensions below are width × depth × thickness in millimetres. The fixture measures the outermost mesh vertices, including guards. The [catalog](../../scripts/robotics/flat_power.gd) stores X, Y, Z, so Y is thickness. Each flat pack and tray has measured collision bounds equal to its visual envelope within 0.05 mm. The box proxies cover the flanges, housings, guides and stops. Individual fins, lettering, latch sweep and finger recesses are visual details. The pawls indicate the actual mechanical link.

| Model | Class | External mm | Litres | Pack kg | Wh | Steady W | 5 s peak W | Matching tray | Tray mm | Tray kg |
|---|---|---|---:|---:|---:|---:|---:|---|---|---:|
| BP-01 Micro | I | 140 × 80 × 30 | 0.336 | 1.4 | 250 | 500 | 750 | BS-01 | 204 × 140 × 54 | 0.72 |
| BP-02 Compact | I | 200 × 120 × 45 | 1.080 | 4 | 750 | 1,400 | 2,000 | BS-02 | 264 × 180 × 54 | 1.25 |
| BP-03 Service | II | 260 × 170 × 60 | 2.652 | 10 | 2,000 | 3,500 | 5,000 | BS-03 | 324 × 230 × 54 | 2 |
| BP-04 Industrial | II | 340 × 220 × 85 | 6.358 | 24 | 5,000 | 8,000 | 12,000 | BS-04 | 404 × 280 × 54 | 3.2 |
| BP-05 Heavy | III | 440 × 300 × 110 | 14.520 | 58 | 12,000 | 20,000 | 30,000 | BS-05 | 504 × 360 × 54 | 5.2 |

All five retain the proposed dimensions, energy and peak output. Mass is a game balance choice of roughly 200 Wh/kg with a larger fraction of packaging on the smallest cassettes. A fitted Heavy adds **63.2 kg** including the tray. Continuous ratings give Micro and Compact room to serve existing 400 W and 1,200 W builds. Service covers medium equipment. Industrial covers the 7 kW Sprint, including thermal derating. The [discharge bench](power.md) records time to empty at matched loads.

## Direct-mount controls

| Model | Recipe | External mm | Litres | Collision mm | kg | Wh | Continuous W |
|---|---|---|---:|---|---:|---:|---:|
| BP-I | veh_battery_1 | 290 × 250 × 196 | 14.210 | 290 × 250 × 180 | 8 | 180 | 400 |
| BP-II | veh_battery_2 | 391.5 × 337.5 × 262.5 | 34.684 | 391.5 × 337.5 × 246.5 | 24 | 720 | 1,200 |
| BP-II S | battery_sprint | 391.5 × 337.5 × 262.5 | 34.684 | 391.5 × 337.5 × 246.5 | 24 | 720 | 7,000 |
| BP-III | veh_battery_3 | 493 × 425 × 329 | 68.934 | 493 × 425 × 313 | 74 | 2,400 | 4,500 |

The old terminals stand 16 mm above the shell collider. The full mesh is 6 mm taller than the old catalog dimension. These measurements account for the discrepancy with the [earlier nominal table](../rd030b75/sprint-power.md). Original geometry and direct fastener poses remain intact.

**BP-05 occupies 78.94% less bounding volume than BP-III.** Thickness drops from 329 to 110 mm. Even with the BS-05 under it the assembly measures 504 × 360 × 126 mm, or 22.86 L. That mounting footprint is 11 mm wider than the original BP-III. Check the bolt locations before changing a build.

## Production geometry

The [pressings](../../scripts/visual/flat_cassette.gd) use the same Formed profiles and finishes as the RD-026A references. Each casting is cached by recipe. The five versions have distinct finishes, four through twelve cooling blades per bank, one through five yellow witness stripes, a single recessed pull on small cases or two on larger cases, stainless guards and protected contacts. The plate and five live charge lamps use mesh geometry, so the turntable shows the same hardware as the delivery. One cyan bar means up to 20% remaining. An empty pack goes dark.

All ten new recipes append to OEM Parts. The original Vehicle Parts order and the 34 existing component indices are unchanged. The Arabic suffix selects a physical rail width and contact position. Match the full code including the leading zero. The 16 mm receiver base has four marked bolt locations, 17 mm from each edge. Fit the pack with its arrow pointing toward local −Z. The two-pole comb uses unequal contact widths. Each guide allows 4 mm lateral clearance. The 10 mm lower pack flange leaves the pawls a clear land.

## Evidence and reproduction

The [model fixture](../../tests/fixtures/rd030b76/models.gd) selects the Hall OEM filter, emits row selections, sends pointer events to the ordinary delivery button, verifies the delivered identity, checks three charge levels and measures every mesh and collider. It then scripts stock placement on five separate four-wheel carriers, using ordinary drilled fasteners and the live insertion path. All five retained their intended supply and billed 4 W standby over 12 physics ticks. The available peak reading is a supply check. The [load tests](power.md) exercise the actual debit.

The offline views use sampled mesh triangles, normals, simple material parameters and live transforms. The character and loose articles share a studio plinth with 100 mm markings. The two largest packs use the same scale. Each mounted view shows a separate operating assembly. Lighting, shader appearance and camera position are studio choices. Shader-only paint is approximated and legacy Label3D text is omitted. Native readability, contacts during hand placement and control feel remain for operator review.

After a clean project import with Godot 4.8, use the following commands from the repository. The regular suite runs the model fixture without the optional mesh export. Blender 4.3.2 on CPU reproduced the review images. Use `--quick` after the output directory for low-sample framing checks.

```bash
(
  set -eu
  profile="$(mktemp -d)"
  trap 'rm -rf "$profile"' EXIT
  export XDG_DATA_HOME="$profile/data" XDG_CACHE_HOME="$profile/cache" XDG_CONFIG_HOME="$profile/config"
  export RD76_MODELS="$(mktemp -d)"
  echo "$RD76_MODELS"
  godot --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/models.gd
  blender --background --factory-startup -t 4 --python tests/fixtures/rd030b76/render_models.py -- "$RD76_MODELS"
)
```
