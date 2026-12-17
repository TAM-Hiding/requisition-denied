# Hall Jig L · Service bench

## Native trial

1. Leave the industrial pad clear. Bring the Systems Chamber Uni-Bolt with at least one round in installation mode. Order **Hall Jigs → L · Service bench**. The VC-1 and BP-I pack (180 Wh, 400 W) power the three MA-2 arms and camera stalks. The request delivers the standard bench and five loose steel articles. It leaves your tool alone.
2. Find the two square tube guides in front of the outer arm. Stand beside them. Drop the tool with **X** away from the jig. With empty hands use **Shift+G** to take a precision grab. Middle-drag to orient the tool upright, handle down, barrel parallel to the guides and pointing toward the two upright plates. Lower it from above. The 180 mm channel leaves about 12 mm per side around the 155 mm collision envelope.
3. Place the tool on the floor, centered between the tubes with its front edge just short of the low crossbar. Aim for a millimeter or two of clearance at the stop. Tap **G**. Leave the rear of the tool facing the jaw. The crossbar and guides are loose, so pushing hard moves the setup.
4. Pilot the VC-1. Use the first arm at neutral with F assistance off. **Ctrl+1** selects its optic and **C** switches to chase. Tap **G** when the tool is at the jaw. If the grip misses, check the heel gap and tool alignment. A misplaced grab can carry the item without operating its trigger.
5. Tap **E** once. The muzzle fires along the actual barrel, independently of the camera. Confirm an installed fastener through both plates, then tap **G** to release. **Esc** exits and releases all grips. Retrieve the original tool with Otis. Save and Continue to verify the magazine and joint.

## Contract and limits

The controller retains a physical grip on a live world item. It has no belt or storage. The existing tool has a single box collider, so the trigger is approximated by a 100 mm region around the modeled handle center. The jaw must retain contact within 30 mm of its acquired point. Power and pilot authority, an unobstructed trigger-to-muzzle path, a clear bore, the normal 3 m range, the physical fastener probe and the real magazine all apply. The pilot cannot fasten the carrier to itself or operate through Otis. Existing tool rounds and the standard installation transaction supply the action. No simulated fingers or trigger motor are modeled. This pass supports Uni-Bolt installation only. Removal, reloading, stowing, wrench work, hammering and welding remain Otis operations.

## Automated evidence

`tests/fixtures/rd030b7/tool.gd` stages the existing world tool at rest between the guides before acquisition. The test sends G/E through pilot input. It checks empty ammunition, shielding, power, barrel contact, slipping, persistent grip across installation, separate release, re-grab and exit. The fixture installed Standard #20 through two 280 mm plates and left 19 rounds. A fresh Facility restored the same fastener and magazine from a snapshot taken during a live grip. The optical session and grip disappeared on restore. A second snapshot after exit passed validation. The test does not verify how easy it is for a person to align the tool or reach the station.
