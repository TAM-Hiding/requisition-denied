# Otis · Drawing from a live mount

## Native walkthrough

1. Wear the loaded service belt in Engineering. Keep **2** assigned to the fixed right-thigh socket. Open **T**, drag the wrench holster to the other hip, then close the inventory. **3** follows the holster. **4** normally draws the hammer.
2. For a movable Uni-Bolt, install the deep utility pouch across two cells. Right-click its card and assign **6**. Close **T**, draw with **2**, wait for the normal tool readout and press **6** to put the gun into that empty pouch. Reopen **T**, move the loaded pouch to the opposite side and close **T**.
3. Deploy the stations with **Ctrl+F10** on a clear pad. Stop at the bench stripe, look down and wait for the palm to settle. Press **6**. Check the empty hand approaches the new slot, closes, lifts clear and brings up the gun. A left-side pickup passes it across the chest to the right hand. **1** returns it to the live mount. Repeat with the other hip, the wrench and hammer. Check the feet and the opposite arm in third person.
4. Interrupt the reach with **1**, open **T** during a reach, or switch directly to another tool. Check the single returning article and magazine. Test **G** after transfer with drop space clear. Fire or aim during the transition should report that the tool change must finish. Release and press again when ready. An OC-01 pendant stow cuts the crane command immediately, before the hand reaches the clip.

## Implementation and limits

Numeric shortcuts and held E route through the equipment controller. A physics clock runs the same path forward and backward. The mount, cell, item identity, actual storage and active hand are checked during motion. A new request before the transfer retraces to the starting owner. After transfer it queues behind the committed motion. Changing bodies, removing the holder, changing its binding during reach, opening inventory or starting a conflicting manipulation invalidates the request. The checkpoint only records the current owner. Continue starts at that endpoint.

The exterior rig solves the selected arm against the live mount after waist rotation. Each holder uses one model frame for the stored display and the hand transform. The thigh socket was raised on the same upper leg to put it inside the two-link span. The outer single-cell positions sit just behind the hip line. No new cells were added. Pockets retain upward, the pendant lifts out and forward, and the thigh socket clears diagonally. The left hand shifts towards the shank as the other closes at the center. This second grip is visual. Only the ordinary storage transaction changes ownership. The active model tracks the solved socket through withdrawal, then blends to the existing first-person clearance pose while the exterior copy stays in the hand.

Contact checks the two-link span and sweeps a 38 mm radius sphere along the grip extraction path. This cannot certify full finger, elbow, swinging barrel or garment clearance. The hand solver limits reach and presentation hides a blocked held model. Recovery from a new obstacle after transfer retains the committed item. The already occupied precision-grab shortcut keeps its prior atomic transfer to avoid disturbing the workpiece. An actual supporting physical grip refuses the shortcut. Direct inventory operations in **T**, world pickup and the loose satchel remain atomic. Some hard interruptions can immediately return the display to its committed endpoint.

## Replay evidence

At 60 Hz physics with headless frame pacing of 30, 60 and 120 fps, `tests/fixtures/rd030b74/draw.gd` passed 79 checks at each rate. The test uses gameplay hotkeys and the inventory rail's drag callbacks. It stages Otis beside the deployed bench. It verifies pre-transfer contact, the loaded pouch relocation, reversed pocket, rear single-cell positions, palm interruption, body drift under 2 mm, one owner, switching, held fire, obstruction, drop, removed storage and two separately restored world snapshots. Peak grip-marker separation at the eight sampled reaches per rate stayed below 0.002 mm. This is numerical marker agreement. Finger clearance, visual continuity and native latency still need review.

For a paired input trace, run `tests/fixtures/rd030b74/draw_latency.gd` by absolute path from either imported checkout with `--headless --fixed-fps 60 --script`, then repeat at 30 and 120. The loaded belt, keys 2/1, 3/1, 4/1 and physics rate were identical. All three tools returned the following values at every frame rate.

| Revision | Draw owner change | Stow owner change | Input to ready |
|---|---:|---:|---:|
| Parent 10ed6c6 | Immediate | Immediate | Immediate |
| B.7.4 | 18 ticks (300 ms) | 39 ticks (650 ms) | 57 ticks (950 ms) each direction |

The older pendant regression now allows time for the ownership event and still checks the immediate brake command. The repeated fastening regression starts the stow before staging the loose panel, keeping the same two physics frames between panel placement and grab. This avoids adding a second of unsupported fall to the experiment.
