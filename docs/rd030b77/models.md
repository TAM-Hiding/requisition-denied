# OEM arms and walking trials

## Shoulder cartridges

Each side uses a 160 mm square plate with a 16 mm fastening land. Local +Y points outboard and +Z points forward. All six model families use the Class I service interface. The mechanical stage remains II for the existing bearing geometry and fastener checks. Installed supply, aperture, load and contact still limit the available actions.

Append `_left` or `_right` to each recipe stem. WA-1 is the **existing AW-2** article under its launch family name. Its model title, stock ID, serialized links and powered hand remain in place.

| Family | Recipe stem | Mass | Demand | Fitted mechanism and limit |
| --- | --- | ---: | ---: | --- |
| WA-1 Wayfarer | `oem_arm_wayfarer` | 10 kg | 165 W | Fingered hand, 18 kg, tools and support grips |
| PA-1 Precision | `oem_arm_pa1` | 6 kg | 105 W | Fine jaws, 3 kg, reduced joint response and fine placement |
| GA-1 Grappler | `oem_arm_ga1` | 10 kg | 2,000 W | Shoulder drum with separate lifting and retrieval outlets, 8 m, 2.2 kN line limit |
| TA-1 Technician | `oem_arm_ta1` | 8 kg | 210 W | Powered collet, 6 kg tool limit |
| RA-1 Reach | `oem_arm_ra1` | 12 kg | 245 W | Parallel jaws, 12 kg retracted and 4 kg at full reach |
| MA-1 Magnetic | `oem_arm_ma1` | 11 kg | 310 W | Switched magnetic pot, 20 kg ferrous stock, drops on power loss |

The [bench fixture](../../tests/fixtures/rd030b77/models.gd) freezes the flange. Each arm still has its own moving upper link, forearm and wrist under gravity. The same shoulder command moved PA-1 through 10.91° in 0.30 s and WA-1 through 16.97°. PA-1 scales the powered drive input by 0.45. Loaded response also depends on gearbox, power and pose.

**Reach** uses the wrist's linear Y axis. The guide allows 600 mm travel at up to 0.34 m/s and 245 N. Motor force times speed comes out of the arm's power before the angular drives share the remainder. Three nested sleeves, the guide collider, reach solver and payload limit follow the measured wrist travel. The rating falls linearly through the stroke. On release or power interruption the bearing locks at its measured position, retaining angular freedom. Continue restores the extension with no pending motor command.

Measured shoulder-to-jaw distance increased from 0.660 m to 1.256 m on both hands, **1.90×** in the service pose. After power interruption the guide held a 32 N axial load through a joint rebuild within 2 mm. A broad plate stopped both wrists at about 166 mm travel with contact reported. Clearing the plate after switching off did not restart the motor. This test covers the actuator and its collision response. The separate arm exercises cover gameplay.

## Hips and gait

Mount a left and right leg with +Y down and +Z forward. The four service variants and Sprint use the same 160 mm square land. `oem_leg_lw1`, `oem_leg_lw2`, `oem_leg_lw3`, `oem_leg_ld2` and `oem_leg_lw2h` use the same side suffixes as the arms. The legacy three-link LD-3 and radial LR-1 remain industrial stock. LR-1 needs an outboard radial mounting arrangement.

| Model | Mass per leg | Support per leg | Demand per leg | Stall torque | Speed limit | Sole |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| LW-1 Scout | 14 kg | 85 kg | 210 W | 290 N·m | 4 rad/s | 116 × 211 mm |
| LW-2 Wayfarer | 22 kg | 165 kg | 360 W | 510 N·m | 3.4 rad/s | 154 × 260 mm |
| LW-3 Shop | 32 kg | 245 kg | 540 W | 810 N·m | 2.5 rad/s | 186 × 315 mm |
| LD-2 Springheel | 21 kg | 130 kg | 720 W | 610 N·m | 6 rad/s | 142 × 256 mm |
| LW-2H Sprint | 24 kg | 180 kg | 3,000 W | 720 N·m | 24 rad/s | 154 × 260 mm |

Springheel's two loaded knees wind for 0.46 s. The spring bank receives 60% of the allocated leg power during winding, at most 398 J for the pair. The gather requires balance and overhead clearance. Both feet must support the frame at takeoff. A return damper, rated support in excess of chassis mass and a 3.2 m/s ceiling limit launch. The reaction is shared with movable supports. Mixed legs use the ordinary gait. The exposed coil and follower move with measured knee flexion.

### Matched free-floor trials

The [walking fixture](../../tests/fixtures/rd030b77/legs.gd) drills the same RF-II, two Wayfarer arms, VC-1, survey head and BP-II S for each test. The limited run substitutes a 1,200 W BP-II of equal mass. W is held for 108 physics ticks at 60 Hz. Speed projects the last second of rigid trunk displacement onto the commanded heading. Watts come from pack depletion over the entire hold, including electronics. Foot travel is the vertical range of a sole marker. Jump rise is the peak trunk height above the standing start. Air counts unsupported ticks after Space.

| Pair | Frame | Total draw | Forward | Of Otis at 4 m/s | Foot travel | Jump rise | Air |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| LW-1 | 113 kg | 430 W | 0.228 m/s | 5.7% | 47.6 mm | 16.8 mm | 0 |
| LW-2 | 129 kg | 730 W | 0.670 m/s | 16.8% | 46.7 mm | 82.8 mm | 13 |
| LW-3 | 149 kg | 1,090 W | 0.216 m/s | 5.4% | 124.9 mm | 108.7 mm | 16 |
| LD-2 | 127 kg | 1,450 W | 0.505 m/s | 12.6% | 126.5 mm | 207.6 mm | 24 |
| LD-2 limited | 127 kg | 1,200 W | 0.506 m/s | 12.7% | 125.6 mm | 170.3 mm | 22 |

Scout rocked upward without leaving the floor. Springheel landed upright, rejected a jump under a low beam and stood again after the beam was removed. Foot travel includes chassis movement. These measurements do not certify stair height, absence of slip or native control feel.

The separate [Sprint comparison](../rd030b75/sprint-drive.md) still passed its 21 strict checks. The 72-tick W hold reached 3.644 m/s against Otis at 4.000 m/s, with 2.626 m/s measured sole slip. The 181-tick clear-aisle hold also remained upright. **A separate 108-tick Sprint hold exposed a fall on release.** Both B.7.6 at `e1f05d0` and B.7.7 reached 3.613 m/s, advanced 5.309 m, then lost support within about one second. Use the optional `legs.gd -- LW-2H` probe to reproduce that failing stop. The default walking trial covers the four introductory models and the limited supply.

### Hall Q exchange and recovery

The [service fixture](../../tests/fixtures/rd030b77/legs_service.gd) orders Q once. It uses the production RS-1 exchange function, drives the fitted RF-II via Pilot key events, reverses toward the starting line and exits Pilot before each change. The BP-04 and receiver add 3.2 kg relative to the free-floor bill. The same original LW-2 serials are recovered after the last walk. Fastener count stays constant.

| Fitted pair | Frame | Forward distance | Final distance from start | Energy used |
| --- | ---: | ---: | ---: | ---: |
| Scout | 116.2 kg | 217 mm | 19 mm | 0.508 Wh |
| Reinforced | 152.2 kg | 275 mm | 126 mm | 1.191 Wh |
| Springheel | 130.2 kg | 489 mm | 107 mm | 2.141 Wh |

Springheel also jumped 189 mm and landed before setting out. The legs use different hold durations in this confined aisle. Use the free-floor table for speed comparisons. These are scripted inputs and physical exchanges. The [service UI fixture](../../tests/fixtures/rd030b77/service.gd) separately covers the terminal, E menu and stock restoration.

## Reproduction

Run from an imported Godot 4.8 project. The optional export writes visible Godot triangle meshes and materials for offline studio inspection. The lighting and camera are outside the game. The station capture isolates the delivered workstations and equipment from the Hall shell.

```bash
godot --headless --fixed-fps 60 --script tests/fixtures/rd030b77/models.gd
godot --headless --fixed-fps 60 --script tests/fixtures/rd030b77/legs.gd
godot --headless --fixed-fps 60 --script tests/fixtures/rd030b77/legs_service.gd
PARITY_STRICT=1 godot --headless --fixed-fps 60 --script tests/fixtures/rd030b75/sprint.gd -- stock paired sustained
```

To render, set `RD77_MODELS` to an existing absolute output directory when running the models and service fixtures. Then run the following with Blender 4.3.

```bash
blender --background --factory-startup -t 4 --python tests/fixtures/rd030b77/render_models.py -- "$RD77_MODELS"
blender --background --factory-startup -t 4 --python tests/fixtures/rd030b77/render_models.py -- "$RD77_MODELS" --service
```
