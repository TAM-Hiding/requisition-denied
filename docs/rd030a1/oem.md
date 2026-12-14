# Fixed robotic mounting surfaces

The [OEM fixture](../../tests/fixtures/rd030a1/oem.gd) instantiates the stock and hardware using the normal delivery factory, then holds the samples still above the Hall to isolate recognition from gravity. The entire setup has both pitch and yaw. Positive checks identify the ordered material owners, the requested point within 0.05 mm and the intended tangent. They also check retention in material space and checkpoint pair revalidation.

| Actual OEM articles | Plate edge on fixed surface | OEM edge on plate |
|---|---|---|
| RF-I, II, III | Base underside | Base lip |
| AF-12, AF-23 | Lower land | Lower lip |
| CS-1 and BS-I, II, III | Tray underside | Tray lip |
| MA-2, MA-3 arms, both hands | Rigid cartridge | Cartridge lip |
| LS-2 and LD-3 legs, both hands, plus LR-1 | Rigid cartridge | Cartridge lip |
| OC-1, OC-3 and OH-I, II, III | Mount underside | Flange lip |
| RC-8 | Central flat and outer flat | No straight external edge on the circular perimeter |

For each of the 24 articles a 280 mm plate ends at the centre of the mounting face. For the reverse test, the OEM base sits on a 750 mm plate. A third test takes a 500 mm plate edge across the RC-8 from X = −20 mm to X = +480 mm. Only 430 mm has backing. The inscribed square ends near +290 mm, where the flat continues onto the curved leaf. The square's chord must never become a seam in its own right.

## Shoulder brace reproduction

Place a 500 mm plate outward from the RF-II right shoulder, with its top 410 mm above the torso base. Stand a 240 × 300 × 20 mm right triangle on the plate with the 300 mm leg against the shoulder. Aim along the exposed toe next to the shoulder pad, then along the shelf. The pad covers only part of the vertical leg.

The Godot 4.8 baseline at `b7102cf` failed five assertions. Both brace seams were missing. The deck rejected the outer flat, truncated the continuous plate edge at the internal split and accepted that hidden chord during pair validation. The other 23 flange pairs already worked in both directions.
The corrected resolver passed 168 checks on Godot 4.8 stable. The six additional checks verify material identity, tangent and retained point on the three newly acquired seams.

## Exclusions

A stationary component does not make every surface eligible. Aim and pair tests reject the camera housing, actuator core, receiver rail, neutral foot support, latched VC-1 and latched BP-I. The moving foot is excluded from pair validation separately. Use exposed flange lips with clearance for the handpiece.

Run from the project root after import.

```sh
"${GODOT_BIN:-godot48}" --headless --fixed-fps 60 --path . --script tests/fixtures/rd030a1/oem.gd
```
