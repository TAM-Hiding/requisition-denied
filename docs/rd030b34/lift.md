# OC-01 and unpowered walkers

Run `godot48 --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b34/lift.gd`.

On #44, the light shoe at the end of a chain of braked hinges retained real upward slab contacts even while its corners sank into the slab. A low off-center pickup of the service chassis with the hook close to the upper equipment produced 22 mm penetration. No permanently stuck or completely submerged foot was reproduced. The rig also charged just the picked rigid section to the sling, counting 82.94 kg of a 136.22 kg service build.

The idle unpowered solver now uses the deepest upward static contact on each shoe to relieve part of that load through the frame. The additional impulse follows the contact normal at the actual contact point, accounts for the frame's rotational inertia, and totals at most 95% of its weight over a tick. It needs measured penetration over 3 mm. It cannot hold the frame upright, pull it toward the ground or act in flight. Powered gait, collision masks, CCD, joint limits and motor ratings remain unchanged.

OC-01 now counts each suspended rigid section once, including stock attached through hinges. Sling selection shows both masses when they differ. The marker remains the selected rigid section's center. The physical impulse and local center remain on that section. Restored straps undergo the same endpoint and reach checks as before. The first crane tick checks the entire load against the line and eye ratings before applying strap impulses. A legacy overload releases with feedback. The fixture temporarily substitutes an over-capacity foot mass during restore to test this case without simulating a 50-ton foot.

## Hall measurements

The baseline run omitted the candidate-only legacy overload check. Two-point service lift and single-point heavy and plate-frame lifts, discharged packs, 2 m hoist command, lateral trolley travel, lowering into slack and detachment. The plate machine gets a 650 mm bar bolted to a shoe in flight. Penetration uses the lowest corner of either actual shoe box relative to slab level, counting airborne samples as zero. Peak and worst rolling half-second means are in millimeters.

| Frame | #44 peak / mean | Candidate peak / mean | Sole clearance | Rotation | Horizontal shift |
| --- | ---: | ---: | ---: | ---: | ---: |
| Service | 9.39 / 7.48 | 8.80 / 5.20 | 2.00 m | 14° | 1.11 m |
| Digitigrade | 15.56 / 12.53 | 13.92 / 9.79 | 1.98 m | 83° | 1.69 m |
| Fabricated | 7.81 / 4.15 | 6.12 / 4.78 | 2.13 m | 89° | 1.58 m |

The fabricated frame had slightly higher mean overlap during its changed landing. No shoe stayed trapped in these trials. Transient contact compression remains, especially at impact. The extra correction only covers static supports. Loose decks and moving platforms retain normal rigid contact.

For native testing, discharge a pack or remove the controller, sling from the shoulders, lift clear, traverse, then lower until slack and disconnect. Repeat with an off-center single pick. Watch the toes and check that the body can fall over, the joints stay connected and a second lift releases both shoes.
