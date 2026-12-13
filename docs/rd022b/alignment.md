# Squaring and mating faces

Begin a normal precision grab. Every new grab starts with free rotation. **B** turns squaring on for the current piece. Aim at a nearby component to use its local frame, or aim into open space to use the Facility frame. The default capture angle is 4°. A captured orientation holds until the deviation exceeds 6° on the same reference. Drag with middle mouse to turn freely and release it to settle into a nearby orientation.

**SQUARE** aligns the held axes to the reference, including perpendicular crossmembers. **PARALLEL** keeps the chosen angle around a planar surface normal. **LEVEL** uses the Facility axes. Hold **Ctrl** to bypass assistance temporarily. Press **B** again to return to free placement.

For face mating, move the component to the intended side of its support, within 0.55 m of the point you want to join. Aim at that point and press **J**. Then move the crosshair across the same visible face to slide the component. Horizontal middle-mouse drag adjusts its twist around the normal. **J** releases the face. The range wheel also releases it and resumes ordinary range control. **G** places the component. Install a Uni-Bolt separately when ready.

The wheel and caster use the top of their mounting plate. The battery, seat, control cluster and lifting eye use the underside of their base. Flat plate and flat-bar stock use the broad face oriented toward the support. Select a target that is visible from Otis’s eye. If another solid blocks the component’s path, pull clear and approach from a different angle. Seeing the opposite side of a sheet does not let the held component cross it.

In **Settings → Mechanics**, disable assistance, adjust the capture band from 1° to 8°, or adjust the correction response. Previously saved settings use the 4° default. The existing installable machinery sockets retain their keyed installation workflow.

![Battery, underside wheel, vertical lifting eye and flat stock after mating](alignment/mating-faces.webp)

[Gameplay controls and measured separation](alignment/controls.webp)

## Fabricating a square frame

The two 1.25 m rails in this bench fixture are rotated 31° from the Facility axes. Two Uni-Bolts hold the first 650 mm crossmember. Otis grabs the second member at a 3.7° error and selects **B** while sighting the far rail. The measured error falls below 0.0001°. He then releases the member and installs a separate bolt at each end, closing a four-bolt frame.

![Held crossmember square to the rotated rails, with the SQUARE readout](alignment/frame-square.webp)

[Completed frame with all four installed Uni-Bolts](alignment/frame-bolted.webp)

## Verification

The focused test grabs each real article, aims at a support, selects its face through the placement input handler, slides it 100 mm and twists it with middle mouse. Before twisting, measured separations were 0.536–0.543 mm against a 0.5 mm approach target. Normal errors were below 0.00001°. While twisting, the solver can seek 2.5 mm of temporary clearance and then approach the face again. The battery stopped at an intervening crossbar even while the selected deck remained visible.

A separate check uses a real Uni-Bolt connecting flat stock on a reference rotated 31° from the Facility axes. It captures a 3.7° error, holds through 5.5° on that reference and preserves a deliberate 22° crossmember angle while leveling the contacting faces. The tests also exercise Ctrl bypass, disabling assistance, and rejection of a target on the opposite side of a sheet.

In a headless 400-update sample after 20 warm-ups, complete precision-preview calls measured 18 µs median and 23 µs at p95 for unassisted flat stock, 35/65 µs for squaring and 90/172 µs for the battery mating face. These samples use stationary fixtures. They include the existing placement solver and are not whole-frame timings. Free placement performs no assistance ray or shape query. Active squaring uses the current sight ray and local axes. Mating uses the existing compound sweep and rotation checks, with up to five progressively smaller rotation attempts near contact.

Run `godot --headless --fixed-fps 60 --script tests/validate_placement_alignment.gd` from the project root. Set `RD022B_ALIGNMENT_TIMING=1` for timing samples. To reproduce the images, set `RD022B_ALIGNMENT_FRAMES` to an output directory and run the same test in a graphical Godot session.
