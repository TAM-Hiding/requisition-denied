# Aurora optics and fabrication contacts

## Optical assembly

The instrument now has a single 121 mm convex sky-blue window inside a machined retaining ring and cast housing. The warm shell panels, antenna sockets and concealed graphite vessel use the shared Facility finishes. The existing gimbal, fins, antenna geometry, flight hull and occasional post-contact headshake retain their original motion and scale.

![Godot renders of the prior instrument, the sky-blue replacement and the green-blue trial](aurora-optics.webp)

These desktop Godot captures use the same camera and probe pose. The first image uses the RD-019 world and lighting. The other two use the same RD-020 lighting, optic geometry and emission strength. The sky-blue face stays distinct against both warm shell paint and teal facility equipment. The green-blue trial reads mint under the same lighting. In both trials the window has a continuous center and a visible curved highlight.

In a separate rendered contact test, a selected Otis contact triggered the existing delayed, silent reaction. Sampled gimbal yaw moved from +5.0° to −8.5° and back to +4.1° during the headshake. Aurora retained her assigned wait station throughout.

## Fabrication surfaces

The remodeled long table keeps its 92 mm contact slab. Its center surface and the collision ray both measure 0.920 m above the floor. Frame and foot detail stays below the work surface. The hall slab ray returns 0.000 m. Box sizes and poses drive both solid geometry and collision on the table. The production round tube has a 48-segment exterior and 12 collision wedges; their maximum radial difference on 100 mm stock is 1.7 mm.

The existing diagnostic sweeps stock downward and tangentially, releases it from its verified preview and checks the lowest transformed collision vertex on every physics tick for seven seconds. The four held previews stopped 2.25 mm above the table and slab. Tangential travel was 230 mm for both tubes and the small plate, and 225.5 mm for the long flat bar on the table. The 18 mm plate and 12.7 mm flat bar settled flush. The 55-check precision-placement suite also covers angled wall slides, rotation, overlap rejection and unsupported release.

| Production hollow stock | Deepest transient, table | Settled, table | Settled, floor |
| --- | ---: | ---: | ---: |
| 90 mm square | 9.0 mm | 8.8 mm | 10.1 mm |
| 100 mm round | 23.1 mm | 18.7 mm | 19.5 mm |

Separate experiments retained the open bore and body mass. Splitting each round wedge into three axial pieces reduced settled intrusion to 13.2 mm on the table and 13.4 mm on the floor. Square stock barely changed. Varying the circumferential wedge count to 8, 16 and 24 produced table intrusions of 14.2, 20.8 and 23.0 mm respectively. The eight-wedge shell also coarsens the exterior contact reference. These alternatives still admit appreciable overlap. Production keeps its original compound geometry. Released hollow-stock resting contacts remain a fabrication reliability issue.

Run the measurement from the project root with `godot --headless --fixed-fps 60 --script tests/fixtures/placement_contact_probe.gd`.

## Structural connections

The Uni-Bolt readout identifies a fixed support before installation and confirms the structural anchor after installation. The strap display, attachment attempt, and an existing load becoming anchored explain that the support fasteners must be removed before a lift. Precision-grab feedback identifies the same obstruction. Diagnostics follow the connected assembly to its solver root, including indirect connections. A regression test bolts a crate skid to the authored floor and verifies the crane diagnoses that connection while the physical joint remains intact.
