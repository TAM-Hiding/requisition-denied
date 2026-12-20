# Hall N · Fit an angle

1. In **Hall Jigs**, deliver **N · Walking work bay** to a clear pad. At the walker’s VC, press **E** and choose **Pilot**. Leave the initial head view active. The loose red Uni-Bolt sits to the right of the angle.
2. **Tab** to arm 2. Walk with **W**. Release near 1 m from the panel, allow a step to settle, center the gun and press **E**. Use **1** to stow it before closing the distance. This avoids catching the barrel on the ledge.
3. **Tab** to arm 1 and **Y** to move with the body heading. Walk straight in and stop with the hips about 0.70 m from the panel. At 0.60 m the wrist can jam. Aim a little above and left of the left green patch’s center and hold **Shift+G** until the load appears. Release the keys.
4. Move the mouse up about 17° to unload the angle from the ledge. **Tab** to the empty hand, aim at the panel behind the middle of the angle and **Tab** back. This lets you look down without dragging the angle back. Press **J**, allow the hand to settle and check the gap. A gap over 25 mm can prevent fastening.
5. **Tab** to arm 2, **2** to draw from the socket, hold **RMB** and aim at the small center dot. Keep the other hand under load. Allow about two seconds for the wrist to line up. Fire **LMB** when ready. A single standard round should leave the magazine.
6. Release **RMB**. The grip normally opens when the assembly changes. If it remains loaded, **Tab**, **G**, **Tab**. Back away with **S** and check the angle. Use **RMB**, **R**, aim at the head and **LMB** to recover the bolt. The separated angle can still rest on the shelf. To reset, clear the pad and order N again.

## Construction

The 133.65 kg machine uses the existing service biped frame and mount pattern with stock LW-2 and Wayfarer pairs, battery, control and optic. The dock and magazine mount low behind the shoulders to leave elbow clearance. Two overlapping plates, two feet and two ledges form an ordinary bolted assembly. The 320 mm angle starts loose with a 40 mm gap. The yellow guides and green pads have no collision or control role. Everything can tip, fall or move.

## Simulation checks

Run `tests/fixtures/rd030b73/bay.gd` with Godot 4.8 headless at `--fixed-fps 60`, then repeat with `OPPOSITE=1`. Use isolated save directories. Both drive the live menu and pilot input. The harness stages Otis beside the controller, dispatches the headless context action, tracks marks by sending mouse movements and holds G across the real-time input threshold. The alternate assembles the same loose catalog articles one bolt at a time through the fastening system, mirrors the tool shelf and starts turned 8° left. It uses a right turn before walking and exchanges hand assignments.

| Observation | Right tool, delivered | Left tool, rebuilt |
|---|---:|---:|
| Final panel distance from frame | 694 mm | 697 mm |
| Measured face gap after J | 13.5 mm | 9.9 mm |
| Support load before shot | 9 N | 11 N |
| Backward travel with bolt retained | 273 mm | 226 mm |

Both runs found standard round #134 connecting the loose angle to the upper panel. A second trigger during wrist obstruction left 19 rounds and a single bolt. Removal restored the same round to the magazine and disconnected the pair. Both approaches are short, about 0.94 m from start to work position. Full hall traversal, hand assembly of the whole machine using only player controls and native operator acceptance remain open. The alternate uses fixture setup for stock placement and construction, then gameplay input for fabrication.
