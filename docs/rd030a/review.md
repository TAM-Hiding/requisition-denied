# RD-030A · Component inspection

These are Godot 4.8 stable captures from the Engineering Test Hall. The left column isolates visible geometry with the RD-026A studio lights. The right column shows the same articles under shift lighting with the same framing. Loose samples are held stationary for comparison. Triangle counts sum the visible meshes in each row, excluding text. GPU timings remain unmeasured.

| Component group | Studio | Hall | Triangles |
|---|---|---|---:|
| Utility, service and gantry frames | ![Frame studies](studies/frames-studio.webp) | ![Frames in the Hall](studies/frames-hall.webp) | 69,836 |
| Stub, stalk and three head sizes | ![Optical studies](studies/optics-studio.webp) | ![Optics in the Hall](studies/optics-hall.webp) | 52,664 |
| Controller tray and three battery trays | ![Socket studies](studies/sockets-studio.webp) | ![Receivers in the Hall](studies/sockets-hall.webp) | 28,304 |
| Left service and right industrial arm | ![Arm studies](studies/arms-studio.webp) | ![Arms in the Hall](studies/arms-hall.webp) | 47,152 |
| Radial, standard and digitigrade leg | ![Leg studies](studies/legs-studio.webp) | ![Legs in the Hall](studies/legs-hall.webp) | 80,108 |

## Assembled hardware

The requisition jig creates actual articles, fasteners and latch connections. The second view of the three-arm plate follows a powered pose request to the centre arm and 64 physics ticks at the same camera transform. The side arms stay at rest.

| Fabricated plate | Centre arm folded |
|---|---|
| ![Three shoulder mounts on one plate](studies/jig-0.webp) | ![One powered articulation](studies/pose.webp) |

| Four supports | Six supports | Eight supports |
|---|---|---|
| ![Four-foot deck](studies/jig-4.webp) | ![Six-foot deck](studies/jig-6.webp) | ![Eight-foot deck](studies/jig-8.webp) |

| Standing inspection at about 1.59 m | Probe-scale inspection at about 0.13 m |
|---|---|
| ![Heavy support frame](studies/jig-2.webp) | ![Outrigger rods, contact pad and flange](studies/feet.webp) |

| Wheeled camera carrier | Stalk projection and centreline |
|---|---|
| ![Wheels with opposing optical assemblies](studies/jig-1.webp) | ![Stalk projection](studies/projection.webp) |

The following image is the six-support deck’s actual installed stalk view. All other views use inspection cameras, including the two height comparisons. No character input or remote piloting is implied.

![Camera looking along the Hall floor from the deck](studies/onboard.webp)

## Independent review

- The frame families separate clearly by silhouette. The short horizontal grille, cream split fairing and tall braced radiator distinguish the three sizes even without text. The shared shoulder lands and crown plates make mounting surfaces recognizable.
- At standing distance, the paired cylinders and changes in link direction explain the heavy leg’s folded stance. Near the floor the radial foot has a distinct contact pad, rod and bearing. The top-down deck views obscure some far-side contacts. Inspect from below to check attachment clearance.
- Empty controller and battery receivers are the least distinct group. Their rectangular profiles and dark beds look similar at a distance. Following review the empty bed now identifies CONTROL in cyan or POWER in amber. Check the marked hardware and dimensions before fitting a pack. High studio highlights can wash out the light head covers.
- Inspection of the assembly path confirmed separate physical members for the deck, optics, receivers and removable modules. The camera follows its optical datum. A latch and a structural bolt are different connection types. The bench articulation uses driven links. The neutral sole support stays fixed during articulation. The poses do not establish gripping, balance, gait or adhesion.

## Reproduction

Run on a graphical desktop after project import. Start a clean Hall for the wheeled and tall fixtures so earlier deliveries cannot obstruct their cameras.

```sh
for groups in 'terminal' 'frames optics sockets arms legs jig-0 jig-4 jig-6 jig-8' 'jig-1 jig-2'
do
  "${GODOT_BIN:-godot48}" --path . --rendering-method gl_compatibility --fixed-fps 60 \
    --resolution 960x540 --script tests/fixtures/rd030a/studies.gd -- $groups
done
```

The review used Mesa llvmpipe under a virtual Wayland display. The display lacked pointer constraints and emitted a startup pointer warning. Images exercise software Compatibility rendering. Native GPU performance and interactive pointing remain untested here. The fixture inherits the RD-026 benchmark summary label.
