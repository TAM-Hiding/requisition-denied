# Hollow stock and flange fabrication

At the equipment workbench, the horizontal 400 mm round tube used to sink 18.70 mm into the top after release. It now rests flush to the 0.01 mm resolution of the same measurement. The tube keeps its open bore. In the free-standing fabrication trial, Otis slid an angle across a grounded W12 flange, rotated it in plane, released and re-grabbed it, installed a Uni-Bolt, added a separate plate and lifted the three-member assembly.

![Two matched rendered workbench views with open round and square tube ends. The original contact setting embeds the lower walls in the tabletop. The revised setting leaves the bottom edges visible.](hollow-stock.webp)

The two captures use the same RD-021 scene, materials, camera, steel and light. Only the tubes’ contact-report capacity changes.

## How far the steel entered its support

The facility fixture checks a 230 mm slide along the support, releases the piece at the initial contact preview and samples seven seconds at 60 physics ticks/s. Values below give peak / final penetration in mm, rounded to two decimals.

| Article and orientation | Original table | Revised table | Original floor | Revised floor |
| --- | --- | --- | --- | --- |
| Square tube, flat | 8.97 / 8.76 | 0.00 / 0.00 | 10.25 / 10.07 | 0.00 / 0.00 |
| Round tube, flat | 23.10 / 18.70 | 0.00 / 0.00 | 23.10 / 19.50 | 0.00 / 0.00 |
| Round tube, 7° | — | 0.29 / 0.02 | — | 0.13 / 0.08 |
| Round tube, 15° | — | 0.03 / 0.00 | — | 0.03 / 0.03 |
| Round tube, 45° | — | 0.02 / 0.00 | — | 0.05 / 0.04 |

A separate 5 s regression measures the lowest projected collision vertex each tick, including motion of a free-standing W12 beneath the article. At 15° on the W12, peak / final penetration changed from 12.004 / 11.925 mm to 0.002 / 0.002 mm for square tube and from 17.435 / 17.255 mm to 0.094 / 0.090 mm for round tube. All stationary slab cases at 0°, 7°, 15° and 45° slept by 0.483 s. Vertical travel in the final second was below 0.001 mm for every revised trial.

With 0.45 m/s axial velocity both revised tubes slid 8.31 mm before coming to rest. A round tube given 0.35 m/s transverse velocity and 7 rad/s roll travelled 90.81 mm and rotated 2.02 rad, against 35.92 mm and 1.17 rad in the original. It slept at 1.00 s. These observations concern this steel, support surface and release height.

## Contact configuration

Godot 4.7.2 with Jolt combines contacts across compound subshapes when contact reporting is disabled. Setting a positive reporting capacity retains the individual shell contacts. Capacities of 1, 4 and 32 corrected the horizontal release. Capacity 1 applies only to generated angle, square tube and round tube. Their dimensions, compound geometry, inertia inputs, mass, material classification, friction and CCD configuration stay intact. The catalog’s bore sweep, fastening and rigging checks continue to exercise the physical opening and member identity.

Independent trials changed the round section from its production 12 wedges to 8 and 24. With reduced manifolds, 8 wedges still sank 14.17 mm into the table and 24 wedges peaked at 26.23 mm there. With individual contacts each rested flush to 0.01 mm. Changing tessellation alone left the defect and changed the shape available for rolling and bore contact. The original twelve wedges remain. A trial applying individual contacts to the W12 interfered with its off-center drop regression, so the beam retains its original contact setting.

For 96 deliberately awake tubes on a plain slab, two headless runs per setting measured median wall time per physics tick of 1.04 and 1.34 ms with reduced contacts, and 1.48 and 1.42 ms with individual contacts. Each median used seven 120-tick windows on a shared host. This measures a dense awake fixture. Ordinary released articles can sleep.

## Manipulation and recovery

The manual turn sweep bounds each box section along its own three axes. A flush turn about the flange normal stays in contact, while a tilt that would drive an end through the flange is blocked. Rotations and translations still sweep against adjacent geometry. A 20 µm world-contact allowance covers solver noise during re-grab and confirmation. A 0.1 mm intersection still fails release. Otis retains his own clearance.

A released, liftable piece of generated stock can be picked up at its existing pose when shallowly embedded. The player must pull in a direction that separates each initial contact. The check caps recovery at 25 mm, sweeps for unrelated obstructions and requires the endpoint to clear. A 10 mm embedded angle remained at its original pose until Otis pulled upward, then the same physical article could be released. A fixed assembly names its structural anchor. A moving support can still invalidate an existing preview, and confirmation rechecks the complete hull. An intentional second bolt through the W12 lower flange into the named fabrication bed prevents rigging until that anchor is removed.

The industrial fixture uses the production grab, trackball, release, drill, crane hook and drum controls. Hand displacement and camera orientation are scripted for repeatability. The angle slides over 130 mm on the free-standing beam and turns over 0.07 rad. The regression requires all three members to rise together by over 1 m. The captured run rose 1.772 m at 7.052 kN cable tension. The placement and fastening fixtures separately cover the anchored equivalent.

![Left, the angle and separate plate bolted through the grounded W12 flange. Right, the same three-member assembly under the crane with clearance over the slab.](fabricated-lift.webp)

## Reproduce

Run from the project root with Godot 4.7.2.

```sh
godot --headless --fixed-fps 60 --script tests/validate_hollow_stock.gd -- --reduced-manifolds
godot --headless --fixed-fps 60 --script tests/validate_hollow_stock.gd
godot --headless --fixed-fps 60 --script tests/fixtures/placement_contact_probe.gd
godot --headless --fixed-fps 60 --script tests/validate_fabrication_contacts.gd
godot --headless --fixed-fps 60 --script tests/validate_industrial_lifts.gd
godot --headless --fixed-fps 60 --script tests/validate_precision_placement.gd
godot --headless --fixed-fps 60 --script tests/validate_scrap_stock.gd
```
