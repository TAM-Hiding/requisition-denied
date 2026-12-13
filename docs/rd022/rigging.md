# Lifting the modular vehicle

The 202.9 kg reference cart rose 1.479 m on its two installed LE-15 eyes. Both legs remained in tension, at 1.103 and 1.086 kN. Commanding its wheels in the air produced zero grounded contacts and zero traction. The full Facility checkpoint reopened with the same two eyes, sling lengths, vehicle pose and linear velocity. Both legs were still supporting the cart a simulated second later.

![The reference cart suspended clear of the floor on two orange slings under the Engineering Test Hall crane.](rigging/vehicle-bridle.webp)

## Set up a lift

1. In the Engineering Test Hall, position the hook above the intended lifting points. Press **H** and click the first surface. A cyan marker shows the actual point. Clicking any part of a pad-eye selects its aperture center. Ordinary structural steel uses the surface point you clicked.
2. Click a second point on the same fastened assembly. The second marker is amber. The readout gives the assembly name, point count and proposed leg lengths. Scroll to add or remove up to 1 m of extra paid length on the second leg, in 50 mm steps. Each completed leg has a 5 m maximum. The points must be at least 100 mm apart.
3. Aim at a selected point and right-click to remove it. Aim away to undo the most recent selection. Aim at the physical hook within reach and press **E** to connect the remaining one or two points.
4. Use the pendant to lift. The readout gives each leg’s length and tension or remaining slack. In strap mode, right-click the load or hook to release the whole arrangement. The load retains its physical motion. If a bolt split separates the points, the crane releases the bridle. A structure anchored to the Facility must be unbolted before attachment.

![A sling terminates in the physical bore of the installed yellow pad-eye. Its mounting plate and the second lifting eye are visible.](rigging/lifting-eye.webp)

## What the two legs carry

Both slings run from the same physical hook throat to separate points on one rigid assembly. The solver uses the hook and load velocities at those points, the assembly’s center of mass, its inverse inertia and the directions of the slings. Each leg can pull, go slack or reach its individual force limit. One coupled two-row solve accounts for each leg’s reaction on the other. The crane receives their vector sum and carries the load mass once. The established single surface strap keeps its existing solver.

The force measurements below use the 60 Hz reference hoist with a real 1.8 m beam collider. The figures are taken after hoist motion stops. The 50 t trial exercises the crane rating on ordinary steel attachment points. Each LE-15 eye has its own lower 1,500 kg nominal rating.

| Load and arrangement | A / B tension | Resultant hook reaction¹ | Beam tilt |
| --- | ---: | ---: | ---: |
| 85 kg, balanced | 601 / 601 N | 834 N | 0.00° |
| 5,000 kg, balanced | 35.35 / 35.35 kN | 49.08 kN | 0.00° |
| 50,000 kg, balanced | 353.54 / 353.54 kN | 490.82 kN | 0.00° |
| 85 kg, B paid out another 180 mm | 508 / 571 N | 834 N | −8.67° |
| 85 kg, both points shifted 160 mm | 669 / 491 N | 834 N | −0.53° |

¹The tabulated reaction is the magnitude of the resultant transmitted to the hook. Its vertical component independently remained within 10% of one load weight in every regression. With the 5 t reference load and leg forces capped at 8 and 6 kN, both reached their individual ceilings and the beam stayed on the floor.

A headless timing fixture ran 20 simultaneous 85 kg hoists with active physics, seven 120-tick samples per run. On the shared runner, the two single-leg runs had median tick times of 1.30 and 1.61 ms. The two bridle runs measured 1.59 and 2.10 ms. These include the complete test scene and normal scheduling noise. The production Facility has one crane.

Ordinary two-point support allows rotation around the line through both pickup points. Installation height, point spacing, mass placement and unequal lengths all affect the suspended pose. The LE-15 is a fixed pad-eye with a physical aperture. The two webbing strips per leg draw its paid length and sag. Webbing has no separate collision with nearby hardware. Four-leg, swivel and personnel-basket configurations are outside this implementation.

## Checkpoints and reproduction

The original primary strap fields retain their format. A two-point connection adds one member ID, member-local and root-local pickup coordinates, common hook-local coordinates and paid length. Validation checks ownership, common connected root, point spacing, hook throat, aperture position, maximum length and reach. The load bodies and fastened graph are reconstructed before the sling is reactivated. Passive wheel traction and temporary sling tension are recomputed from physical state.

The headless and rendered reference-cart runs both passed 15 checks. The coupled solver passes 59 checks, the strap interaction passes 22, and world connections pass 45, including restored-connection release after a bolt split. The original single-strap suite passes 57 checks.

```sh
godot --headless --fixed-fps 60 --script tests/validate_crane_rigging.gd
godot --headless --fixed-fps 60 --script tests/validate_bridle.gd
godot --headless --fixed-fps 60 --script tests/validate_strap_mode.gd
godot --headless --fixed-fps 60 --script tests/validate_world_connections.gd
godot --headless --fixed-fps 60 --script tests/validate_vehicle_bridle.gd
mkdir -p /tmp/rd022-sling-images
RD_BRIDLE_EVIDENCE=/tmp/rd022-sling-images godot --fixed-fps 60 --rendering-method gl_compatibility --resolution 960x540 --script tests/validate_vehicle_bridle.gd
```
