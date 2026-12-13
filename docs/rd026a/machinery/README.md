# Workshop machinery

[Compare the seven workshop stations](comparison.webp). Each pair uses the same approved layout, 62° field of view, operator-side camera and shift lighting preset. Left is RD-026 at `11dfbbd`. Right is the expanded RD-026A working tree. The Hall lighting and material changes are visible alongside the modeled parts.

| Station | Details visible on the installed asset |
| --- | --- |
| Knee mill | Three-axis readout on a jointed bracket, covered column ways, finned spindle motor and an articulated work lamp. |
| Pillar drill | Cast foot, toothed lift rack, crank, height collar, slotted table, depth stop, chuck, feed levers, separate ventilated belt cover and motor. |
| Engine lathe | Coolant splashback, rolled chip-tray edges, selector scale and a second spoked handwheel at the tailstock. |
| Horizontal bandsaw | Circular drive covers, captive fasteners, front cabinet louvers, blade guides and a vise handwheel. |
| Equipment issue bench | Rubber top, folded edges, louvered standards, foot plates and identification strips. The two approach faces and the original shelf remain accessible. |
| Lockers and storage cabinets | Inventory card sleeves on the exterior. The handle, interior retaining rod, guides and reinforcement travel on the original hinged door. |
| Bypass pump | Motor fan intake and end bell, terminal gland and lid, lift lug, coupling cover bands, split casing, fasteners and a pressure dial. Other wall enclosures include a recessed analog meter or trim around their live disconnect. |

The dimensioned source is in `scripts/visual/workshop_skin.gd` and `scripts/rendering/industrial_kit.gd`. Each finish on a machine uses an indexed mesh surface with local UVs and tangents. The removable cases and moving doors carry their finish with them. The approved furniture templates use their catalog dimensions to establish the material scale. The machine readouts and dials are scenery.

## Reproduce the views

From the project directory with a graphical display, run

```sh
mkdir -p /tmp/machinery-views
RD026_CAPTURE=/tmp/machinery-views godot --path . --resolution 840x540 \
  --audio-driver Dummy --rendering-method gl_compatibility \
  --script res://tests/fixtures/rd026a/machinery_review.gd
```

The capture fixture can also run against the baseline checkout using the absolute path to the same script. Both runs load the facility and its approved layout. They write individual WebP files with no overlays. The contact sheet scales those frames to fit.

The headless checks passed for industrial maintenance (55), approved layout (96), layout storage (35), workshop equipment (57), and facility art and lighting (133). They cover the working hinged doors and search path, the approved machine positions, equipment ownership and the physical machinery controls.
