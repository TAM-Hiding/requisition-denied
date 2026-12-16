# Unsolicited shop projects: Second collection

Four new independent creations fabricated out of RD's actual stocked parts.
All five projects (including the original Supervisor) can be delivered together.
The designs have no custom save records, no bespoke mesh assets, no special
physics behavior and no new machine capabilities. All functional hardware uses
the ordinary machinery and fabrication systems.

Order from the Engineering Test Hall's **Hall Jigs** tab (robotics station or
scrap rack). Orders find a clear delivery position; they do not clear your stock.
If the pad is occupied, move existing builds aside and order again.

| Row | Project | Catalog pieces | Welded connections | Weld length | Removable bolts |
| --- | --- | ---: | ---: | ---: | ---: |
| E | Unsolicited Supervisor | 8 | 6 | 0.720 m | 3 |
| F | Mantis | 18 | 12 | 2.760 m | 10 |
| G | Department of Clearance | 11 | 7 | 1.560 m | 3 |
| H | Lunchbox | 9 | 10 | 4.960 m | 2 |
| I | Existential Crisis | 8 | 7 | 0.576 m | 0 |

## F · Mantis

A 308.11 kg welded ladder-frame rover with four MW-II mecanum wheels, two independent
MA-2 service arms, forward stalk camera, aft survey head, BP-II and VC-1. The
front arms face the same end; the optics look in opposite directions. The
chassis is welded, all 10 service mounts use ordinary bolts.

Select **Pilot Machine · Development** on the VC or one of the cameras.
Use WASD to translate, Q/R to steer, Ctrl+1/2 to change views, Tab to change
working arms, J/L I/K U/O to articulate the selected arm and G to pick up/release
within genuine grip reach. Escape returns to Otis. Try picking up a steel block,
driving it somewhere and releasing it. No autonomous drive or sweeping collision
avoidance has been added.

## G · Department of Clearance

A roughly 2.6 m high freestanding inspection portal: two steel feet,
lap-spliced double uprights, a crossbar and a crown plate. Battery and control
cluster sit on opposite feet. The native OH-I head on top can survey the Hall
from above. A 560 mm diameter capsule 1.8 m tall fit through the opening in the
automated check. Use the cluster to pilot the primary view and look down; on
the optic, Cycle pose changes its pan. Nothing actuates the frame itself.

## H · Lunchbox

A 234.29 kg open cargo basket, full-height end walls, welded floor, corner
fillets and two bolted LE-15 lifting eyes on welded end caps. Fill it with
loose small steel stock. Use OC-01 to position the hook above both eyes, rig
both points and raise the basket. The test lifted it 0.907 m while a loose
steel block rose 0.903 m inside. Cargo retains its own rigid body and is not
welded, parented or magically locked inside. Move slowly and avoid swinging.

## I · Existential Crisis

A 101.05 kg, approximately 1.82 m tall angular question mark made from six
flat bars, a base plate and a little solid block as the dot. It is a free
physical sculpture with seven welded joints. It does absolutely nothing
productive. Crane, drag or knock it over at your discretion.

## Verification

`godot --headless --fixed-fps 60 --script tests/fixtures/shop_build/collection.gd`

The fixture exercises denied partial fabrication rollback, real UI orders,
weld lengths, same-frame order protection, gravity settling, independent arm
gripping and articulation, camera switching, driving while holding stock,
arch clearance and downward optics, two-point crane lifting with loose cargo,
and save validation. It also orders all five builds in one Hall, saves and
reconstructs the exhibition as five distinct assemblies totaling 54 articles.

These are simulated mechanical builds rather than real-world structural
ratings. The deterministic fabrication calls the same weld and bolt APIs as
the previous Supervisor, not handheld LF-01 input replay. The headless tests
do not establish graphical appearance, camera readability or manual control
feel.
