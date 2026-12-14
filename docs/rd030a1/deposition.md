# LF-01 diagonal deposition trial

[Automated trial](../../tests/fixtures/rd030a1/deposition.gd) · Godot 4.8 stable, 60 Hz, two Linux processes

The fixture bolts a 240 × 300 × 20 mm triangular gusset to a 750 × 430 × 18 mm flat plate. A VC-1 and a BP-I are independently bolted to the plate. The pieces are stationary for the stroke. The test supplies the headless input permission, positions the camera and places the handpiece in hand. It uses the LF-01 action route, Otis’s targeting ray, nozzle clearance, guide and physical deposition code. No weld records are manufactured by the fixture.

On `b7102cf` all three bolts installed. Aiming directly at the exposed diagonal 72 mm from the vertex produced the 4 mm maximum gap rejection at first tack. A rectangular control on the same plate accepted a 75 mm stroke. The triangular part and plate have zero nominal gap.

## Measured result

| Stage | Observed after correction |
|---|---|
| Trigger press | One 6 mm tack |
| After 200 ms of rapid aiming | 13.000 mm credited, within the 50 mm/s travel budget |
| Cursor held 18 mm past the vertex | 75.001 mm total, including 3 mm behind the initial pick. The tool reported seam complete. |
| Adjacent edge and release | Holding the trigger did not switch edges. A new trigger on the existing tack issued no extra metal. |
| Physical motion | With the clamp bolt still fitted, a central impulse shifted the released assembly 46.1 mm horizontally. It dropped 142 mm before settling. |
| Inspection and persistence | The same mixed group reported the weld and bolt before and after movement and after cold Continue. A deliberately corrupted endpoint prevented checkpoint replacement. Re-saving preserved the previous generation as backup and all bead records unchanged. |
| Weld-only load | After the clamp bolt was removed, a centred direct load of 80% of the expected rating held. At 120% the weld fractured and the loose gusset lost machine membership. The rating for 75 mm is approximately 295.3 game strength units. |

For every segment the test checks continuity along the intended hypotenuse, the outward fillet normal and the visible mesh location relative to the material. This is a mesh and transform check. It measures neither pixel appearance nor manual aiming comfort.

## Reproduction

From the checkout root, use the same disposable data directory for both processes after project import.

```bash
export GODOT_BIN="${GODOT_BIN:-$HOME/.local/bin/godot48}"
export XDG_DATA_HOME="$(mktemp -d)"
trial=tests/fixtures/rd030a1/deposition.gd
"$GODOT_BIN" --headless --fixed-fps 60 --path . --script "$trial"
"$GODOT_BIN" --headless --fixed-fps 60 --path . --script "$trial" -- --restore
```

The first run reports 255 checks and the second 129. The invalid-endpoint diagnostic during the first process is the expected denial test.

## Inspection camera

![Hot metal at the toe of the triangular gusset](images/toe.webp)

The [wider frame](images/assembly.webp) and close-up show the deposited geometry from a separate inspection camera after trigger release. To reproduce on a graphical desktop use `"$GODOT_BIN" --fixed-fps 60 --resolution 960x540 --path . --script "$trial" -- --capture`. This optional run stops after the images, before the motion and checkpoint phases.

The capture used GL Compatibility on Mesa llvmpipe in a virtual Wayland session. Startup logged signal 11 diagnostics before OpenGL initialization and a missing pointer constraint. The graphical process continued, wrote both images and reported 133 checks with zero failures. This does not verify native GPU performance or mouse feel.
