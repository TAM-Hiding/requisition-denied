# Reference cart build sheet

The development scrap rack can deliver each part separately or assemble the thirteen parts on its Engineering Test Hall jig. **Vehicle Parts → Build Reference Cart** uses twelve Grade 8 rounds from the jig supply. The same Uni-Bolt surface probe and installation routine serves the handheld tool. The jig places the parts, then checks the material pair at every bore. A failed bore cancels the transaction. Clear the striped hall pad before requesting another delivery.

![Reference cart on the Engineering Test Hall delivery pad](reference-cart.png)

![Development scrap terminal with an individual wheel selected and the reference build action](supply-terminal.png)

## Fabrication dimensions

Use the center of the middle plate as the origin. Dimensions below are in millimetres. Left/right is measured across the plate. Front is the direction of the arrow on the control cluster. All wheel axles run across the plate. The three stock plates are approximately 45.6 kg each. Move one at a time with the existing placement or lifting equipment.

| Part | Quantity | Where to place it |
| --- | ---: | --- |
| Large flat plate, 750 × 18 × 430 | 3 | Lay flat across the chassis. Align the plate centers at 431 forward, 0 and 431 rearward. |
| Long flat bar, 1,250 × 75 × 18 | 1 | Place lengthwise beneath the three plates with the 75 mm face touching them. Bolt through each plate into the bar. |
| MW-I left-hand wheel | 2 | Under the front-left and rear-right corners, 280 from the lateral centerline and 431 from the middle plate center. Bolt down through the deck into the wheel mounting flange. |
| MW-I right-hand wheel | 2 | Install the opposite diagonal in the same orientation, with all axles parallel. |
| OS-1 seat | 1 | Center the base on the middle plate, backrest toward the rear. Fasten an exposed base corner into the plate. |
| BP-I battery | 1 | On the front plate, 169 left of center. Its service bolt fits the exposed outer flange. |
| VC-1 cluster | 1 | On the front plate, 149 right of center. The forward arrow points over the front edge. Bolt the exposed outer flange into the plate. |
| LE-15 lifting eye | 2 | Mount beside the seat, 284 left and right of center and 30 forward of center. Aim at the open yellow ring to select the lifting point. |

The rear plate remains clear for a loose or bolted load. At delivery, the axle centers sit 219 mm below the top plates’ mid-plane. The jig releases a 202.86 kg assembly. Each battery, wheel, eye, control cluster and seat has one service bolt. Removing it separates the original component with its own identity.

![Stage I wheel hub, opposed roller faces, fixed reduction housing and model plate](wheel-detail.png)

## Verification

The module regression uses the rack UI to dispense all thirteen recipes. It checks the two stock lists, each generated identity and mass, the physical eye datum, battery capacities, wheel hands, visible rotor motion, occupied delivery rejection, reference topology and settling. Run it with `godot --headless --fixed-fps 60 --path . --script tests/validate_vehicle_modules.gd`. The figures here are compatibility-renderer captures of the physical assembly in the Facility, taken with close inspection cameras.

The loaded-container regression stages the original 1.44 kg service toolbox on the rear plate with its original shim pack inside. The cart accelerates and brakes over 240 physics ticks. The toolbox traveled 2.661 m while the deck traveled 2.662 m, with 1.2 mm peak horizontal slip relative to the deck. A disk save and fresh Facility restore preserved the loose toolbox ID, shim owner ID, packing pose and gross mass. Its restored position on the plate differed by 0.04 mm at the first sample. This run exercised straight-line loose transport on level flooring. The service toolbox retains its existing fastening restriction.
