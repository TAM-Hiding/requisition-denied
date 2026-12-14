# OEM limb service sheet

Each article has a rigid mounting cartridge, individually pivoting kinematic links and one metrology marker. The power system sees one consumer per service cartridge. A bolted machine can run the pose sweep with one working controller and enough pack output. Reach, static support and load figures are design ratings for future tooling and locomotion. This prototype provides no powered grasp, gait, jump or adhesion forces.

## Mounting

All dimensions are in millimetres. Look along −Y at the fastener side. Seat the flat underside on the parent surface at Y = 0. Aim along −Y through a corner witness ring at X = ±C and Z = ±C. The four lands share one square pattern. Check the actual stack thickness and leave room for the driver. A flat adapter plate can bridge stages.

| Stage | Square width | Thickness | C | Bolt pitch | First pivot Y |
|---|---:|---:|---:|---:|---:|
| I | 100 | 12 | 39 | 78 | 49 |
| II | 160 | 16 | 62.4 | 124.8 | 105 |
| III | 220 | 20 | 85.8 | 171.6 | 146 |

Mount arms with +Y outward and +Z down for shoulder use. Rotate the same plate for a bench or vehicle. Legs normally use +Y down and +Z forward. For a radial deck, turn +Z away from the deck axis. Leave the light inspection cover, six cap screws and external piston clear throughout the sweep. A or L identifies the link family, followed by stage and link sequence from the cartridge. Heavy drives have paired cylinders. Left and right arms mirror the sweep, and paired legs place service covers on opposite sides. Handedness imposes no attachment slot.

## Ratings and geometry

| Model | Mass kg | Rated kg per limb | Peak W | Pivot spacings | Terminal |
|---|---:|---:|---:|---|---|
| MA-2 service | 17 | 25 payload | 180 | 300, 264 | 132.6 to grip centre |
| MA-3 gantry | 43 | 110 payload | 550 | 451, 410 | 214.2 to grip centre |
| LS-2 stride | 20 | 140 support | 240 | 410, 410 | 136 × 245 tread |
| LD-3 digitigrade | 69 | 480 support | 880 | 555, 590, 363 | 278 × 410 tread |
| LR-1 radial | 2.8 | 24 support | 32 | 182.48, 258.12 | Ø80 pad |

Support assumes a static vertical reaction with the load inside the support polygon. Two LD-3 legs have an ideal 960 kg combined rating under equal load. Uneven load, joint torque, mount strength and balance can reduce that substantially. A future LR-1 adhesion option has a nominal 160 N ceiling per engaged pad. No holding force is available in this prototype.

## Kinematics

The pose command v runs from −1 to +1 at 0.8 per second. Each local angle equals home + v × travel, in degrees. Read rows from proximal to distal. The last pivot carries the terminal. The command couples the pivots, so the two endpoints define joint stops and the intervening poses trace a curve.

| Family | Home | Signed travel |
|---|---|---|
| MA shoulder, elbow, wrist | −8, 42, −12 | 14, 40, −22 |
| LS hip, knee, ankle | 16, −32, 16 | 14, −28, 14 |
| LD hip, knee, hock, ankle | 33, −74, 67, −26 | 19, −33, 26, −12 |
| LR root, knee, pad | 80.538, −36.323, −44.215 | 12, −17, 5 |

Arm pivots rotate about cartridge +Y on the right and −Y on the left. For each successive link including the grip offset, sum the joint angles to date and add its length times (hand × sin θ, 0, cos θ), with hand +1 right and −1 left. The straight-chain reach bounds are 696.6 and 1075.2 mm respectively. The actual accessible region follows the coupled sweep in the shoulder plane.

The wrist carries a parallel jaw with a `GripCenter` marker at the pad midline. Local +Y is tool approach and X is jaw closure. RD-030B can use this marker for the E interaction ray, G grasp attachment and tool transform after checking ownership, power, line of sight and reach. The current fixture demonstrates powered posing on a flat plate with three independently mounted arms.

Leg pivots rotate about +X. The `SoleCenter` marker stays parallel to the mount. The LR first pivot starts 10 mm forward. Local sole coordinates below give (Y, Z) with X = 0.

| Leg | Extended −1 | Home 0 | Crouch +1 |
|---|---|---|---|
| LS | 1011, 35 | 979, 35 | 901, 35 |
| LD | 1685, 4 | 1506, 124 | 1235, 228 |
| LR | 340, 375 | 320, 370 | 297, 355 |

## Contact and test limitations

The cartridge carries the mass and nominal centre of mass. Link bodies follow the pose without dynamic force feedback. Only the fixed mounting block and parked leg support enter a rigid island. A loose arm also rests on a wrist handling sphere, disabled before fastening and restored at release. Fasten through the flange.

A leg retains its home support proxy during posing. The striped service shoe indicates that fixed contact when the visual foot moves away. Use an elevated fixture with clearance under the feet for full travel. The visual linkage can pass through obstacles or flooring, and the controller does not enforce torque or stability limits.

Run `"$GODOT_BIN" --headless --path . --script tests/fixtures/rd030a/limbs.gd` with an isolated development profile. This checks all nine variants and powers two MA-2 arms on one BP-I, checks denial of a third concurrent request, cuts power and detaches a limb.
