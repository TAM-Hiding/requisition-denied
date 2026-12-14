# RD MOTIVE • Frame and receiver fit sheet

![RF-II shoulder and rib heights, lateral bolt pattern and CS-1 tray dimensions](studies/frame-fit.webp)

Dimensions are in mm. The origin is the centre of the underside, +Y points out of the base and the arrow points along −Z. Marked lands indicate accessible fastening areas. Stock, welds, plates and conventional Uni-Bolts can carry additional attachments wherever the physical faces permit.

## Frame selection

| Frame | X × Y × Z | Mass | Base X × Z | Crown X × Z | Back X × Y × thickness |
|---|---|---:|---|---|---|
| RF-I Utility | 400 × 390 × 320 | 11 kg | 340 × 260 | 350 × 300 | 380 × 330 × 16 |
| RF-II Service | 500 × 620 × 340 | 32 kg | 400 × 280 | 360 × 300 | 490 × 412 × 16 |
| RF-III Gantry | 720 × 860 × 480 | 71 kg | 600 × 400 | 540 × 440 | 600 × 524 × 20 |

Base and crown plates are 16 mm thick. Both have corner marks inset 16 mm. The rear service plate faces +Z and sits at 55% of frame height. Its marks sit 22 mm in from the edges. For a compact power and control installation, centre a VC-1 receiver on the crown and a BP-I receiver on the rear plate. Allow room to withdraw both modules.

RF-I uses a low teal pressing and a short transverse grille. RF-II has paired cream fairings, a narrow central intake and split lower covers. RF-III has twin outboard columns, cross-bracing and a guarded vertical grille. These are passive structures. Equipment selection and physical connections determine the machine’s functions.

## Lateral interface

| Stage | Square × thickness | Face X | Shoulder Y | Rib Y | Square bolt pattern |
|---|---|---:|---:|---:|---|
| I | 100 × 12 | ±200 | 296.4 | 132.6 | 78 × 78 |
| II | 160 × 16 | ±250 | 471.2 | 210.8 | 124.8 × 124.8 |
| III | 220 × 20 | ±360 | 653.6 | 292.4 | 171.6 × 171.6 |

All four pads centre on Z = 0. Align the limb’s +Y axis outboard and +Z down for a conventional shoulder installation. For mixed sizes, AF-12 (1.8 kg) steps from I to II and AF-23 (4.6 kg) from II to III. Each adds 60 mm between the outer faces. Attach the small face first from the support side, then fasten through the wider apron.

## Receiver fit

| Receiver | Insert | X × Z | Empty mass | Corner marks X, Z |
|---|---|---|---:|---|
| CS-1 | VC-1 | 334 × 290 | 1.6 kg | ±151, ±129 |
| BS-I | BP-I | 374 × 320 | 2.0 kg | ±171, ±144 |
| BS-II | BP-II | 475.5 × 407.5 | 3.4 kg | ±221.75, ±187.75 |
| BS-III | BP-III | 577 × 495 | 5.4 kg | ±272.5, ±231.5 |

Fit the 16 mm base directly to the support. Keep the upper face clear beyond the 65 mm keeper envelope. A seated module’s 16 mm foot spans Y = 16–32, with its origin at Y = 24. The side rails and end stop provide 3 mm nominal clearance per side. Yellow keepers turn inward over the foot on retention and the CONTROL or POWER marking disappears. An empty receiver supplies neither power nor control.

[Editable geometry and collision proxies](../../scripts/robotics/oem_frames.gd) use the existing formed-metal mesh builder. Static castings share a cached mesh per recipe. Moving keepers share a separate mesh. Each body receives its own mounting faces and collision shapes.
