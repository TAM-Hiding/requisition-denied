# Fabrication contact review

A 320 mm angle across the upper flange of a free W12×50 reproduces the operator’s report. The flange was 205.2 mm wide. The 120 mm lateral input also pressed 20 mm toward the flange. Each pose was tested against every collision shape of the angle. The beam had no fasteners.

| Initial angle-to-flange gap | RD-020 lateral travel | RD-020A lateral travel | RD-020A release |
| --- | ---: | ---: | --- |
| Flush | 0 mm | 120 mm | Accepted |
| 0.5 mm | 0 mm | 120 mm | Accepted |
| 1.0 mm | 0 mm | 120 mm | Accepted |
| 0.1 mm intersection | 0 mm | 0 mm | Blocked |

The former release and movement checks used a 1 mm buffer intended for manipulation sweeps. The new checks use the metal’s actual shape for contact with the world, keep the clearance allowance around Otis, and validate the same pose during release and fastening. A moving support can still enter a held preview. Pulling away allows up to 25 mm of verified recovery along the requested direction. The recovery must separate every overlapping shape, clear a continuous sweep against other obstacles and end in a valid pose. A blocked release identifies the intersecting object and keeps the grab.

![A short angle fastened across a beam flange beside an independently positioned plate](flange-contact.webp)

This desktop Godot capture shows the actual head installed after the angle slid 120 mm across the free beam. The plate on the right remains separate.

## Coverage

The fabrication regression uses production stock shapes, the live G-grab and release controller, the Uni-Bolt connection graph and the crane’s rigging eligibility check. It also covers flat stock sliding 180 mm, release in contact, re-grabbing without a position jump, recovery from 3 mm overlap, refusal to push farther inward or withdraw through a second thin stop, and fastening during a flush grab. A second bolt at the occupied hole is rejected. After fastening the lower flange to a stationary bed, the crane identifies the support through the angle and beam. The adjacent loose plate can still rest on that assembly.

The precision-placement regression separately exercises wall sliding, wall rotation, blocked confirmation, separation and natural release. The table/slab diagnostic sweeps four articles into each surface, slides them tangentially, releases them and samples the lowest transformed collision vertex each tick for seven seconds.

## Released hollow stock

| Initial roll | Round tube, final table penetration | Round tube, final floor penetration | Square tube, final table penetration | Square tube, final floor penetration |
| --- | ---: | ---: | ---: | ---: |
| 0° | 18.7 mm | 19.5 mm | 8.8 mm | 10.1 mm |
| 15° | 19.6 mm | 20.0 mm | 13.5 mm | 12.0 mm |
| 45° | 18.5 mm | 19.9 mm | 11.9 mm | 12.0 mm |

The zero-roll round tube again reached 23.1 mm transient penetration. A separate candidate added 6 mm-radius longitudinal contact cylinders around the open shell, leaving the bore and article mass intact. It increased the zero-roll round tube’s settled table penetration from 18.7 to 22.0 mm. The extra colliders were discarded. Hollow-stock settling remains deferred to fabrication reliability. The clearance fix changes held placement and leaves the ordinary rigid-body solver, crane suspension and intentional anchoring intact.

Run the focused checks from the project directory.

```sh
godot --headless --fixed-fps 60 --script tests/validate_fabrication_contacts.gd
godot --headless --fixed-fps 60 --script tests/validate_precision_placement.gd
godot --headless --fixed-fps 60 --script tests/fixtures/placement_contact_probe.gd -- --roll-deg=15
```
