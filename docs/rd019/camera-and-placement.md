# Workshop camera and material contacts

## Gameplay camera

Press C to switch between first person and the shoulder camera. In third person, Shift+C cycles right shoulder, center and left shoulder. Hold the middle mouse button to look around while moving in Otis’s facing direction. Release it to return smoothly. K enters or leaves the separate inspection camera. Precision rotation, active crane controls and mechanical operations retain their respective inputs.

A graphical Godot 4.7.2 playtest used the production facility, a 960 × 540 viewport and ordinary keyboard and mouse events. At the personnel bench the camera was 2.19 m above the floor and looked down 13°. The reticle selected the service belt and E equipped the same belt. After equipping it, a 53° middle-button orbit left Otis’s yaw unchanged. A short forward input moved him 0.33 m along his facing direction. After release, the remaining yaw offset was 0.12° at 50 physics ticks. Shift+C selected the center view, then K entered inspection.

![The service belt selected from the right shoulder at the equipment bench](shoulder-workbench.webp)

![The external camera during a middle-button orbit while Otis advances](shoulder-freelook.webp)

The interaction test places a wrench off the original eye-forward axis, then places a narrow obstacle between Otis and the wrench while leaving it visible from the camera. It checks acquisition, obstruction, reach, first person, mode transitions and release behavior. Run `godot --headless --script tests/validate_playtest_corrections.gd` from the project root.

## Physical placement

The diagnostic dispenses production scrap. It sweeps each stock profile 200 mm down onto the center of the long fabrication table, then requests a 230 mm sideways slide with another 80 mm of downward pressure. It repeats on the hall slab. Each release starts at the verified held preview, with zero velocity, active CCD and free rotation, matching the supported handoff for a liftable precision grab. It records the lowest transformed collision-mesh vertex on every physics tick for seven seconds. The table’s collision surface and authored top both measured 0.920 m. The floor measured 0.000 m.

| Stock | Held gap on both surfaces | Travel along table | Final penetration in table | Final penetration in floor |
| --- | ---: | ---: | ---: | ---: |
| Small flat plate, 18 mm thick | 2.25 mm | 230 mm | 0.0 mm | 0.0 mm |
| Industrial flat bar, 12.7 mm thick | 2.25 mm | 225.5 mm | 0.0 mm | 0.0 mm |
| Short square tube, 90 mm outside | 2.25 mm | 230 mm | 8.8 mm | 10.1 mm |
| Short round tube, 100 mm outside | 2.25 mm | 230 mm | 18.7 mm | 19.5 mm |

The deepest transient round-tube contact was 23.1 mm on each surface. Both hollow profiles use compound shapes that preserve their bores. The tested previews cleared the surface across all component shapes. The penetration appeared after resuming rigid-body simulation, including on the independent slab. A separate 55-check precision-placement run verified wall sliding, rotation beside a wall, rejection of an overlapping release and final free fall.

Per-shape margin changes and a tighter solver penetration tolerance in an isolated copy failed to resolve both tubes. Making the table’s collision mask symmetric also reproduced the result. The outstanding defect concerns released hollow-stock contact. Further work should measure compound resting contacts while preserving the bore, wall sliding and the existing solid-stock behavior. Global physics settings are unchanged.

Reproduce the measurements with `godot --headless --fixed-fps 60 --script tests/fixtures/placement_contact_probe.gd`. Negative printed gaps indicate penetration.
