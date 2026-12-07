# RD-022A · Fabrication, material delivery and driving

This corrective update extends the RD-022 vehicle branch on draft PR #27. The accepted starting point was `39fb176`, with 8,846 counted checks. Otis now has a nominal unloaded lift of 75 kg, the occupied reference cart reaches about twice its previous road speed, and a single requisition can deliver up to twelve individual parts.

## Operator trials

1. **Build with heavier stock.** Try the placement grip near the center of a large chassis plate (45.57 kg), a Stage III wheel (33 kg), and a Stage III battery (74 kg). Move your grip toward the end and compare. Equipment consumes lift capacity, so setting down gear can make a near-limit component manageable. A floor-bound load can still be pushed or pulled with deliberate manipulation. The support load transmitted to a vehicle or suspended deck still uses the chassis's physical mass.
2. **Order a batch.** Open the development scrap CRT. The filled tab is the active catalog. Select a stock type or vehicle part, choose **1, 2, 4, 8 or 12**, or use **−/+** for any count in between. The terminal shows the count and combined material mass before confirmation. A single small structural item uses the rack-side pad. Loose batches, vehicle components and heavy stock use the hall delivery strip. Try four wheels followed by twelve angle irons with one end of the strip occupied.
3. **Receive a loaded skid.** Under **Structural Stock**, select square tubing or flat plate, choose a quantity greater than one, then **Skid → Deliver**. Each workpiece rests independently on the deck. Lift one out with the placement grip. For a loaded lift, select the yellow marks on the side rails and connect the two-leg bridle. Loose stock can shift, so pay attention to balance when removing material.
4. **Drive and place.** Under **Vehicle Parts**, use **Build Reference Cart**. Mount and accelerate with W/S, strafe with A/D, turn with Q/E, hold **Shift** to maneuver slowly, and use **Space** to brake. Keep an eye on the upper-right speed, wheel contact and electrical readout. Release Shift while moving and compare the transition with a full stop.
5. **Try the same obstacle twice.** Set a destination on the other side of a compact pile. Approach manually, then try Go There. The local controller checks its footprint, stopping distance and nearby detours. A sufficiently long barrier or blocked aisle can stop it until the area clears.
6. **Check the workshop.** Toggle a disconnect and view it from the side. The bar, stem and pivot turn together while the existing machinery and interlocks respond. Save a partially unloaded batch and Continue to check the individual parts and skid where you left them.

[Structural requisition screen](rack-structural.webp) · [Vehicle catalog](rack-vehicle.webp) · [Disconnect, both detents and views](disconnect.webp)

## Measured handling

| Level-course trial | RD-022 | RD-022A |
| --- | ---: | ---: |
| Occupied Stage I cart, forward speed | 1.05 m/s | 2.15 m/s |
| Occupied Stage I cart, initial acceleration | 0.44 m/s² | 0.81 m/s² |
| Unoccupied Stage I cart, forward speed | 1.32 m/s | 2.55 m/s |
| Stage II wheels, Stage I and II packs | 1.78 m/s | 3.65 m/s |

Doubling the speed command alone left the seated cart at 1.05 m/s. Its old battery supplied all 240 W throughout the trial. The new pack supplies 400 W at the same 180 Wh capacity. Lower rolling damping and revised motor-loss accounting also contribute. The seated Stage I cart remains power-limited at a 3.8 m/s request. Shift requests one quarter of full translation and yaw. The same cart settled at 0.86 m/s in precision mode. Braking from the higher cruise speed took 1.73 m.

In two separate obstacle courses, loose stock or a bolted assembly appeared after the cart reached 1.00 m/s. Both runs peaked at 1.69 m/s. The cart detoured, recorded zero contacts with the obstacle and stopped within 0.37 m of its destination.

[Measured Otis strength and grip trials](chassis-strength.md) · [Precision parking recording](review/precision-parking.mp4) · [Before-and-after drive measurements](drive-measurements.md) · [HUD, controls and obstacle courses](driving.md) · [Delivery search and batch timings](material-delivery.md) · [Physical skid and load trials](material-skid.md)

## Integration and limits

A batch reserves non-overlapping sites before publishing bodies. A rejected batch creates no articles and consumes no stock serials. Requests in the same physics frame cannot duplicate a successful delivery. Individual bodies use the existing stock recipe, stable serial, steel finish, mass, collision and fastening systems. The skid has its own reusable stock identity. The large industrial articles are delivered singly; flat plates and square tubing have tested skid patterns. Other fabrication stock and vehicle parts use loose delivery.

The planner tries bounded pad positions and article orientations and checks real collision shapes through the release distance. It reserves closed container interiors, vehicle frames and space beneath suspended loads. In a 260-collider stress case the occupancy scan stopped after four queries and rejected the batch in 3.00 ms without consuming an ID. An obstructed site can still accept another article beside it.

The frame’s manufacturing variation, carried load and grip leverage all affect the usable lift. An older world retains its chassis identity and its position within the earlier manufacturing range as the actuator specification is migrated. The body mass, installed components, crane rigging and backup/recovery paths retain their physical meaning.

The local navigation trials cover ordinary hall floor and short detours. Rendered checks use the Linux OpenGL compatibility renderer; driving feel and frame times on the operator's Dell remain hands-on acceptance items. The tool-room attendant and the other RD-023 work remain deferred.

## Persistence and performance

The independent cold-restart review started from a retained 70-entity RD-022 world containing a damaged bridge drive, fabricated stock and a suspended loaded cart. It saved a full skid, removed stock, drove a second cart carrying one tube, then reopened the manual, recovery and backup generations in separate processes. The occupied world restored six tubes on the skid, one on the cart, their original oxidation patterns and the original suspended assembly. The earlier backup restored all eight tubes.

In the rendered run a twelve-bar request took 25.09 ms including search and creation. Saving, validating and reopening the occupied carrier checkpoint took 264.1 ms. The occupied carrier plus partially unloaded skid took 5.31 ms median per headless step on the shared runner. The rendered tests used software OpenGL; the complete measurements include the room, lighting, other actors and test instrumentation.

[Independent review, workload table and screenshots](review/README.md)
