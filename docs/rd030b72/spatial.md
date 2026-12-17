# Spatial arms

In normal pilot mode, hold **G** on the visible workpiece or use **Shift+G** for precision. Move the mouse to carry loose stock in view space. Use the wheel for depth and tap **G** to release. **Tab** leaves the other jaw holding. An anchored support or a shared two-arm grip stays put while you look around.

For a manual test, press **M** and select the cartridge. The negative key is listed first.

| Bearing | Keys | Spatial command span |
| --- | --- | --- |
| Shoulder yaw | J / L | ±80° |
| Shoulder pitch | 7 / 8 | ±70° |
| Elbow flexion | I / K | 2° to 82° |
| Wrist yaw | U / O | ±125° |
| Wrist pitch | 9 / 0 | ±82° |
| Jaw roll | − / = | ±155° |

The original three hinges retain their narrower service travel until a spatial command arrives. Jog a new bearing to engage the full powered range. Return to normal controls with **M**.

## Coordinates and actuation

Starting at the cartridge flange, translate along cartridge Y by 105 mm for MA-2 or 146 mm for MA-3, then rotate +90° about cartridge X. In this shoulder frame the neutral spar direction is +Y and the old hinge plane is XY. Its normal +Z points along **negative cartridge Y**. The shoulder and wrist use mirrored Z yaw followed by local X pitch. The elbow flexes around the same handed Z axis as the original hinge. The jaw has an additional local Y roll. Cross-bearing caps and a split wrist collar mark the added axes.

The global goal is the GripCenter transform. Subtract the oriented fingertip offset to solve the wrist center. The two spar lengths determine elbow flexion on one continuous branch. Solve pitch from the out-of-plane displacement, yaw from the remaining projection and wrist angles from the residual orientation. Near a vanishing projection keep the current shoulder heading. The reach planner samples approach directions between the surface normal and radial extension, backs off until the jaw lines up, and limits command lead. Collision shapes and the physical contact rays decide whether a reach succeeds. A blocked or unreachable command can stop short. There is no route planner around obstructions.

The shoulder and wrist switch in place to Jolt six-degree-of-freedom constraints with all translation locked. The shoulder also locks Y swing. The original elbow hinge remains. Reflected drive inertia of 0.13 or 0.72 kg·m² per axis stabilizes the links, plus attached stock moments. The motors share the available 180 or 550 W in 48/36/16 percent portions. The shoulder limits the sum of absolute commanded angular rates to 1.05 rad/s to preserve lifting torque. A stalled arm still draws from the same machine bank. With no supply, the spatial bearings command zero velocity.

The three link identities, collision faces, spar lengths, flange datums and rigid-island ownership are unchanged. An optional three-number **oem.swing** stores the two pitch commands and roll in degrees alongside **oem.targets**. Older snapshots omit that field and reconstruct the three original hinges with their previous limits. Every saved link pose and attachment resolves by its original cartridge ID and pivot index. Engaging spatial control keeps those bodies in place.

## Headless measurements

Godot 4.8, Jolt, 60 physics frames/s. Run the following from the project directory.

```sh
godot --headless --fixed-fps 60 -s tests/fixtures/rd030b72/spatial.gd
godot --headless --fixed-fps 60 -s tests/fixtures/rd030b72/reach.gd
```

The spatial fixture clamps the mounting cartridge, omits the vehicle and camera controllers, and drives all three physical links. The MA-2 mount is tilted and the MA-3 mount nearly inverted. The parent preview at the two service extrema and neutral had 0 mm shoulder-local Z displacement across all four recipes. The table samples actual GripCenter Z in millimetres while crossing the original plane. The fixture prints full XYZ traces, angle readings and goal errors.

| Arm | Frame 0 | 20 | 40 | 60 | 80 | Largest settled error across three poses |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| MA-2 right | 163.3 | 4.0 | −153.8 | −165.1 | −165.4 | 0.008 mm |
| MA-2 left | 163.3 | 3.8 | −153.9 | −165.1 | −165.4 | 0.007 mm |
| MA-3 right | 249.8 | 8.0 | −234.7 | −252.1 | −252.6 | 0.010 mm |
| MA-3 left | 249.8 | 7.9 | −234.7 | −252.1 | −252.6 | 0.010 mm |

At fixed tip position the jaw rolled 57.3° with less than 5 mm transient displacement. The test then inserted a solid obstruction and requested the opposite pose at 65% supply. MA-2 stopped 262–267 mm short, with a peak motor command of 84.9 W against 117 W allocated. MA-3 stopped 460 mm short, peaking at 234.6 W against 357.5 W. These values bound commanded mechanical work rate. Electrical consumption is billed separately. All four rigs passed brake and recovery checks. Forty checks passed.

The separate normal-input fixture orders a real cart and a vertical steel tube, aims high, grips, carries and releases in both modes. The jaw was 123.0 and 123.6 mm above the original plane at release. All 25 checks passed. The existing B.7 grips and climbing fixtures exercise independent simultaneous holds, constrained supply, overload slip and structural support. These are automated physics checks. Native operator acceptance and visual inspection remain separate.
