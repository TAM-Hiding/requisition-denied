# RD-030B.4 grip trial

The fixture stages Otis just outside the real mezzanine, catches its top rail with G, checks both views, turns the chassis 180° and back, then applies Shift+D for 110 physics ticks. It tests the actual grip and rig. The starting airborne pose is staged, so this trial does not test the jump needed to get there.

| Godot 4.8 at 60 Hz, headless | #44 | Candidate |
|---|---:|---:|
| Left hand alone moving, ticks | 0 | 51 |
| Right hand alone moving, ticks | 0 | 52 |
| Both sliding, ticks | 110 | 0 |
| Body travel after settling | 543 mm | 607 mm |
| Shoulder order when turned | crossed | retained |

The normal catch on #44 reached the markers. A second, higher catch staged 2.07 m below and 0.30 m outside with the sightline 27 mm above the bar center produced a 66 mm marker error when looking back. **The reported 300 mm separation did not reproduce.** The former pose aimed fingers from each shoulder and moved shoulders with view yaw. This allowed crossed arms even with both markers on target. Reach also depended on camera clearance. Standing and crouching now use chassis shoulder heights. Hanging shoulder order and wrist orientation follow the acquired member, with a curl over nearby box edges. The tool socket sits 8 mm inside the rail to bring the actual pads closer to the surface.

Horizontal travel alternates 160 mm steps. The free hand clears the face by up to 46 mm. The planted hand transmits force to moving loads while the midpoint guides the body. Shoulder ray, step path, destination and body checks stop blocked advances. Steps stay on the same collision shape and finish on Shift release. Uprights retain continuous motion. Curved stock still supports fixed grips only. Arms use rigid-link IK and obstruction queries, without individually simulated finger collisions.

The RD-024 operator trials also exercise a blocked beam, an upright, loose stock and a bolted vehicle on two lifting eyes. RD-025 checks jump catches, hand release and a crane-suspended beam.

For native testing, catch the deck bar with empty hands using G. Look around, switch views with C or K, hold Shift+A or Shift+D, then let go beside a post. Try reaching the end of a fabricated rail and reversing. Use G or Escape to release.

![First person](grip-inside.webp)
![Orbit view](grip-outside.webp)
