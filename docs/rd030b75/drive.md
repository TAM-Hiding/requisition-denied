# B.7.5 movement comparison

**The matched pair passes the yaw targets and misses the translation targets.** At a 45-tick mouse sweep the camera arrives on tick 45, the chassis on tick 47. Measured forward speed doubled relative to #53. The frame still travels at only 16% of stock forward speed. Contact slip increased. Do not sign off the movement gate on yaw results alone.

## Matched procedure

Godot 4.8, Jolt at 60 Hz. Run [drive.gd](../../tests/fixtures/rd030b75/drive.gd) in an imported candidate or by absolute path from the imported #53 parent `08e93c342f98c149b1d4bff04134f3f930108908`. Each condition starts in a fresh scene. Use the Godot 4.8 binary path explicitly.

```bash
fixture="$PWD/tests/fixtures/rd030b75/drive.gd"
XDG_DATA_HOME="$(mktemp -d)" DRIVE_TRACE=1 "$GODOT_BIN" --headless --fixed-fps 60 --script "$fixture"
XDG_DATA_HOME="$(mktemp -d)" PARITY_STRICT=1 "$GODOT_BIN" --headless --fixed-fps 60 --script "$fixture" -- stock paired
```

The second command deliberately exits unsuccessfully on the four measured misses. The normal run records every comparison and checks assembly, piloting, movement, upright arrival and the matched Locked turn. DRIVE_TRACE includes movement requests, camera heading, gait phase, frame and sole locations, contact counts, stance torque, joint commands, measured positions and the sampled leg's commanded power. Stock Otis has no physical foot manifolds.

* **Otis** uses the nominal unloaded 80 kg character in the locomotion test scene, standard 4 m/s and 18 m/s² limits. A headless input adapter permits pointer input. The existing movement path and collision handling remain active.
* **Construct** uses the first eight ordinary parts in the Hall N bill, scripted through the fabrication graph on free Hall floor. RF-II trunk, two LW-2 cartridges on inverted hip lands at X ±115 mm and Z +25 mm, two opposed Wayfarer arms, BP-2 on the back, VC and survey head. No dock, rack, carried work or hand-positioned parts. Mass 129 kg. Each leg provides 165 kg rated support, 360 W, 510 N·m and 3.4 rad/s. Supply is 1,200 W, 720 Wh. The operator monitors the installed eye. This is a functional analog, 49 kg heavier than stock.
* **Input** uses the same named action for 72 ticks, releases for 96 ticks, applies 2° right per tick for 45 ticks using the default sensitivity, waits another 135 ticks, then repeats the timed translation with D. Camera and body yaw use the first tick reaching 89°. Pivot radius is maximum horizontal frame displacement from the starting point. The two free-floor scenes have different origins. No joint jog, direct chassis movement or mode switch is used. This test isolates movement from the separate pedestal and work-bay trials.

## Measurements

Speeds are average signed distances along the intended axis over the last 24 ticks of each hold. Initial acceleration uses the tick-15 speed divided by 0.25 s. Stop distance records maximum additional forward travel after release, so rollback cannot hide overshoot. Stride is travel per measured two-step cycle. Slip is horizontal motion of the first sole center per second of reported contact, including rocking.

| Run | Speed m/s | Initial m/s² | Stop mm | Stride m | Slip m/s |
|---|---:|---:|---:|---:|---:|
| Otis W, both | 4.000 | 16.00 | 412 | 1.836 | — |
| Parent W | 0.327 | 1.69 | 91 | 0.407 | 0.188 |
| Candidate W | 0.655 | 2.17 | 75 | 0.569 | 0.460 |
| Otis D, both | 4.000 | 16.00 | 412 | 1.377 | — |
| Parent D | 0.292 | 0.83 | 61 | 0.464 | 0.217 |
| Candidate D | 0.549 | 0.83 | 97 | 0.561 | 0.368 |

| 90° turn | Intent tick | Eye tick | Frame tick | Final yaw | Pivot radius |
|---|---:|---:|---:|---:|---:|
| Otis | 1 | 45 | 45 | 90.00° | 0 mm |
| Parent Follow | 16 | 45 | — | 83.74° | 104 mm |
| Candidate Locked | 1 | 45 | 47 | 90.49° | 61 mm |

An additional 181-tick W hold traveled 1.918 m with minimum up component 0.997. Peak stop was 68 mm and contact slip 0.551 m/s. In the separate 140.22 kg RF-II fixture with different manipulators, all 17 LW-2 checks passed, including W, strafe, manual turning, reverse and crouch clearance after leaving and re-entering control.

| Negative control | Mass kg | Available W | W m/s | D m/s | 89° frame tick |
|---|---:|---:|---:|---:|---:|
| Right LS-2 alongside left LW-2 | 127 | 1,200 | 0.346 | 0.362 | 169 |
| Test-only BP-2 output limit | 129 | 400 | 0.398 | 0.202 | Below threshold at 88.94° |
| LD-3 industrial fixture | 289.73 | 4,500 | 0.525 | 0.359 | 164 |

A more severe 170 W exploratory limit led to a fall in the parent. The 400 W test represents the output of a first-tier pack with mass held constant.

## Decisions and limits

MotionIntent now shares the speed, per-axis acceleration and distance-to-cycle curves. Otis retains his chassis, load and traversal constraints. His capsule uses move_and_slide and changes orientation directly. The construct uses pilot inputs and measured heading, commands physical motor targets and applies only limited ground forces at active soles. Walking speed is capped by live reach and the slowest gearbox. Each paired LW-2 leg must be capable of supporting the frame, aligned to the travel axis and receiving at least 85% of requested drive power. Existing slow travel remains available with Shift+Y in any mode. A constrained task, manual turn or dissimilar leg pair retains the original assist. The historic floor study uses precision walk to sample the same physical terrain at the same approach speed.

The 129 kg frame would require 1,032 J to reach 4 m/s. Accelerating in 4/18 seconds would take an average 4.64 kW before losses, well over the total continuous supply. An experimental distributed burst reached nearly 4 m/s but measured roughly 3.5 m/s sole slip and collapsed during a longer hold. Another higher-gain contact trial failed the loaded lateral release. Both were discarded. The shipped controller retains gravity, collision response, actuator limits, material restoration and real falls. A closer match needs a powered fast-swing transmission and stance control that can unload and replant before increasing the travel rate further. Native gait, shoulder-view alignment and visible slip still need playtesting.
