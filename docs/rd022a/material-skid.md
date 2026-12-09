# Material delivery on the FS-15 skid

At the material terminal, select **Square tubing** or **Flat plate**, choose the pallet delivery mode and request 1–12 pieces. The delivery places one reusable FS-15 fabrication skid and the requested number of separate stock articles on a clear part of the Engineering Test Hall pad. The terminal uses the selected stock length or plate size.

| Delivery | Arrangement at 12 pieces |
| --- | --- |
| Square tube, 400, 750 or 1,250 mm | Two tiers of six parallel tubes. Each top tube bears on a lower tube. Lower quantities fill the bottom tier first. |
| Small 280 × 430 mm plates | Up to four pieces along the skid and two across. A second tier holds the remainder. |
| Medium 500 × 430 mm plates | Two pieces along and two across, up to three tiers. |
| Large 750 × 430 mm plates | Three stacks of four. The long plate dimension runs across the skid. |

![Twelve square tubes in two tiers on the slotted steel deck.](skid/tubing.webp)

## Moving and unloading

The skid’s outside dimensions are **1,500 × 990 × 220 mm**. Two 135 mm-deep runners support nine transverse deck slats. The runners leave a 590 mm central opening between them, accessible from either end. Raised side rails stand 40 mm above the deck. The modeled capped steel sections have 3 mm walls and a calculated tare mass of **110.85 kg**.

To lift a loaded skid, position the hook above the center. In **H** strap mode, click the yellow **LIFT** mark on each side rail. Aim at the hook and press **E**. Start with a slow vertical lift. The loose pieces can shift under acceleration, and the crane display identifies the frame as the rigged body. Each piece adds physical load through its contact with the deck.

![The overhead crane lifting the skid and twelve loose long tubes by the two marked rails.](skid/loaded-lift.webp)

To unload, aim at an exposed piece and hold **G** to grab it. Lift it clear of its neighbors, move it to a clear surface and tap **G** to release. The underside of each article and the deck retain their normal collision geometry. Once emptied, the same skid can be repositioned and loaded again. A plate or tube can be bolted independently using its original stock recipe.

| Before removal | After removal |
| --- | --- |
| ![Twelve large plates distributed among three stacks on the delivered skid.](skid/plates.webp) | ![The same skid with ten plates remaining and two plates placed on the slab.](skid/partial.webp) |

## Measurements

The real terminal delivery path produced a 440.88 kg payload of twelve 1,250 mm square tubes. After 210 physics ticks the maximum horizontal movement from the planned positions was 0.09 mm. The largest downward settlement, including delivery clearance, was 2.45 mm. Raising the skid **1.238 m** produced **3.269 kN per leg**. All twelve pieces traveled with the frame, with relative displacement below 0.5 mm in this centered vertical lift.

Twelve large plates had a combined mass of **546.84 kg**. Maximum horizontal movement while settling was 0.17 mm and maximum downward settlement was 6.66 mm, including the initial gaps between tiers. The player’s normal grab and release removed two exposed plates. The fresh Facility restored the original skid serial, the ten remaining and two removed plates, their individual transforms and their free physical state. The skid is a generated stock record and consumes its own serial. Its appearance and oxidation use that persistent identity.

One headless timing run took seven 120-tick wall-clock samples per state. Median time per tick was 4.17 ms in the empty Facility, 5.15 ms with the full plate skid at rest, and 4.88 ms when all thirteen delivered bodies were forced awake. The sample ranges overlapped on the shared runner. All thirteen bodies slept after ordinary delivery. One clear-pad pallet order required two collision probes.

Run the fixture from the project root. The second invocation also writes the four rendered views.

```sh
godot --headless --fixed-fps 60 --script tests/validate_delivery_skid.gd
mkdir -p /tmp/rd022a-skid
RD_SKID_EVIDENCE=/tmp/rd022a-skid godot --fixed-fps 60 --rendering-method gl_compatibility --resolution 960x540 --script tests/validate_delivery_skid.gd
```
