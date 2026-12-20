# Leg hardware and bench measurements

## Mounts and limits

The LW family uses two 410 mm links on the 160 mm square mount. Fit the handed parts with the outside guards facing away from the frame. The base owns the flange, each moving shell follows its own rigid link and the sole marker sits on the bottom of the pad collider. The Scout has narrower spars and a short shoe. The Shop variant adds guard plates and a longer shoe. Their pitch geometry matches LS-2 so the frame can use the same bolt pattern and ride height. The Otis meshes are fitted to these dimensions. The structural collision boxes approximate the yokes and end caps. Fine trim, rods and plate edges can overhang those boxes.

The hip rotates around local Y for yaw, Z for roll and X for pitch, in that order. The knee and extra LD-3 bend use X. At the ankle the Z roll precedes X pitch. Commands use the installed flange's coordinates. A rotated cartridge therefore changes the direction of lateral reach. Pure pitch can run on the original hinges. The first off-axis command replaces the hip and ankle constraints in place, keeping the same bodies, fastener datums and link identities.

| Family | Mass kg | Support kg | Supply W | Per-axis torque limit N·m | Rate cap rad/s | Pad width × length mm | ± hip roll / yaw / ankle roll ° |
|---|---:|---:|---:|---:|---:|---:|---:|
| LW-1 | 14 | 85 | 210 | 290 | 4.0 | 116 × 211 | 25 / 35 / 30 |
| LW-2 | 22 | 165 | 360 | 510 | 3.4 | 154 × 260 | 22 / 30 / 25 |
| LW-3 | 32 | 245 | 540 | 810 | 2.5 | 186 × 315 | 18 / 23 / 20 |
| LS-2 | 20 | 140 | 240 | 420 | 3.0 | 136 × 245 | 25 / 35 / 30 |
| LD-3 | 69 | 480 | 880 | 2300 | 3.0 | 278 × 410 | 25 / 35 / 30 |
| LR-1 | 2.8 | 24 | 32 | 86 | 3.0 | 64 × 64 | 25 / 35 / 30 |

Values apply to one leg. The bench sums flange and link masses and checks assigned support ratings. These load ratings are inputs to the controller. Maximum sustainable payload on a moving machine remains unverified. The torque ceiling applies to **each axis**. Simultaneous axes share a joint wattage budget. The controller slows a loaded joint to preserve torque. With supply disabled the motors request zero velocity and retain limited braking torque.

## Fixed-flange bench

Run `godot --headless --fixed-fps 60 -s tests/fixtures/rd030b73/legs.gd` after import. Godot 4.8 produced 143 passing checks on all eleven cartridges. On an inverted fixture yawed 0.48 rad, command −11° hip roll, −14° yaw and +11° ankle roll, then reverse all three. Each command lasts 132 physics ticks. The table shows right-hand or unhanded measurements. Settling is the longer time to stay within 2° of every commanded angle. Peak watts sum motor commands on that leg during the combined move. The hip rate comes from the first link's angular velocity.

| Family | Peak hip rad/s | Settling s | Peak command W | Lateral span mm |
|---|---:|---:|---:|---:|
| LW-1 | 2.55 | 0.483 | 130.4 | 677 |
| LW-2 | 2.18 | 0.483 | 223.6 | 600 |
| LW-3 | 2.39 | 0.467 | 337.1 | 495 |
| LS-2 | 1.49 | 0.567 | 148.7 | 677 |
| LD-3 | 1.82 | 0.650 | 475.7 | 1039 |
| LR-1 | 2.60 | 1.550 | 24.5 | 196 |

The test then asks for neutral with power cut and checks sole drift stays below 20 mm over 0.5 s. A separate powered sweep measures lateral span between opposite hip roll stops with zero yaw and opposing ankle roll. LR-1 needs longer to finish this sweep due to its 1.92 W ankle allocation. Endpoint checks cover tracking and reported contacts. They do not prove clearance of every possible combination of joint angles or attached equipment.

## Four-leg carrier

Run `godot --headless --fixed-fps 60 -s tests/fixtures/rd030b73/radial.gd`. This assembles platform 4 from supply stock and pilots a 41.93 kg chassis with four independent LR-1 cartridges. The 60 Hz trial after radial tuning passed 15 directional and stability checks and drew 136 W. Each input lasted 1.8 s, followed by 1.5 s to stop.

| Input | Mean speed along command m/s | Yaw change ° | Stop travel mm | Root vertical range mm | Contact slip m/s |
|---|---:|---:|---:|---:|---:|
| W | 0.265 | +0.5 | 59 | 45 | 0.261 |
| D | 0.286 | +0.8 | 40 | 25 | 0.284 |
| Right | — | −85.4 | 4 | 24 | 0.517 |
| S | 0.287 | −0.7 | 49 | 25 | 0.261 |

**LR-1 planted stepping remains incomplete.** The first sole stays down during the short W start, then clears 44 mm on the longer trial. The contact-assisted drive can skid across the floor, especially in a turn. Before tuning, W travel averaged 0.497 m/s with 0.494 m/s slip and 25 mm vertical span. See the [LR-1 follow-up](gait.md#lr-1-follow-up) for speed, clearance and power tradeoffs.
