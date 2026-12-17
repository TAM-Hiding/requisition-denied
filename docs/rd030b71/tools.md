# Tool handling

## Uni-Bolt and Uni-Bolt II

Use the service carrier for the first trial. Select the dock's number with a free arm. Watch the jaw take the tool. Hold **RMB** to sight and click **LMB** to install through both loose plates. Tap **B** for one replacement round from the attached rack. With the muzzle still on the bolt, tap **R** and click **LMB** to recover it. Use the same number to return the tool. If you configured Hold for removal, hold R throughout the shot. If the magazine was already full, the recovered bolt goes into reserve.

For a loose tool, aim at its exposed handle and hold **G**. The gripper has to approach the handle from a reachable direction. Change the chassis or tool orientation if the barrel faces the jaw. A successful grip enables **LMB** use, **RMB** sighting, **R** mode, **V** grade, **B** refill and **G** release. These are the normal pilot controls. Engineering mode retains the older **E** trigger for direct joint tests. With the Uni-Bolt selected in normal mode R is reserved for removal.

The muzzle determines the shot. RMB narrows the camera view and shows the muzzle check. A camera hit alone cannot place or remove a bolt. Watch for **Ready to install** or **Remove bolt**. Move the jaw or drive closer if the physical bore misses. A loose tool can rock in the jaws. The L bench remains a separate regression setup for shooting and obstruction tests.

**V** transfers the existing magazine into reserve, selects the next grade and draws matching reserve rounds first. Remaining spaces can be filled from an accessible rack. An empty grade stays empty without compatible supply. **B** can draw only from the fitted rack in reach. To return to a previous grade, cycle V. The tool retains its rounds and reserve after release.

## Service wrench

Grip the handle. Position either cheek of the open end over a panel bolt. Hold **LMB** on a seized head and use horizontal mouse movement or left/right arrows to stay within the displayed balance interval. The stock wrench mechanics still take 1.1 s to seat and at least 6.2 s to turn. Low power slows work. Excessive stress snaps the head. Release and click again to remove a loosened bolt. A bent flange still requires hammer work by Otis.

This is a limited contact implementation. The open end must be within 37 mm laterally of the bolt center, with a panel nearly parallel to a wrench cheek and at most 16 mm beyond its box collider. Moving off the bolt interrupts work. The shared service simulation represents ratcheting through bolt effort and the rendered head rotation. It does not simulate individual wrench swings. A particular arm need not be able to approach a vertical panel at the right angle. Native alignment still needs evaluation. Hammer and welding operation remain unavailable through a jaw.

## Shared implementation

- `FasteningTool.command` resolves the project input map. `FasteningTool.operate` owns mode, grade, refill and trigger dispatch for both Otis and the manipulator. Both use `feedback_ray`, `fire_ray`, the same live round records and `FasteningSystem` installation, removal and recovery.
- Otis keeps the existing held-item sights, posture, placement restrictions and workshop replenishment. The manipulator supplies its own physical grip, muzzle, sight and finite rack callbacks. Its input waits for physics and is discarded on grip loss, change of arm or exit. The tool's single box collider approximates contact within 100 mm of the modeled handle center. Trigger separation above 30 mm disables operation. The carrier and Otis can obstruct shots.
- The wrench shares `ServicePanel.hardware_at`, `wrench_step`, `take_bolt` and `ServiceFastener.turn`. Grip power bounds time advanced and a ray from the actual wrench head must hit the mounted cover.

## Automated evidence

The 30-check `tools.gd` fixture starts with the original chamber tool staged on bench L. Routed normal inputs acquire it, install and recover the same numbered round, refuse an empty-bench resupply, cycle reserves, cancel a queued command when switching arms and release. The carrier trial separately exercises the ready-to-use dock and rack.

The 11-check `wrench.gd` fixture stages the original AUX cover mount horizontally and places the existing Systems Chamber wrench just above it, aligned with a seized bolt. It engages via G and LMB, then sends mouse corrections based on the bolt's balance. At full supply the bolt loosened after 7.3167 s and a subsequent click removed it. No arm jogs or pose writes occur during service. Both isolated fixtures passed at fixed render rates 30, 60 and 120 with matching trial seeds and 60 Hz physics. These staged tests measure mechanics. Actual hand placement, orientation and sighting remain native playtest items.
