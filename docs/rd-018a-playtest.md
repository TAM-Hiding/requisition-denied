# RD-018A operator playtest

Start **Engineering Test Hall**. The personnel bench holds the loaded utility belt, and Aurora starts nearby. **F3** includes her flight telemetry. Use **C** for a view of Otis's stance and tool hand.

## In the Hall

1. Ask Aurora to wait with **E**, then walk into her from the side. Watch the probe give ground and stabilize. Try the same approach beside a cabinet, then leave the aisle free. Ask her to follow, operate the crane, and walk through the personnel doorway. Give her time to find her own interests and change altitude.
2. Tap **E** on the belt with the belt slot empty. Try its bound tools, return one to its pouch, and examine the loaded attachments in **T**. **Shift+E** opens the belt's other actions. Draw and stow either Uni-Bolt from the right thigh using its bound key (initially **2**).
3. Inspect the occupied hand from the side and front. Compare hammer, wrench and Uni-Bolt in first person, orbit and inventory. Check the opposing thumb and where the handle crosses the fingers. Watch the bracket and tool as Otis runs, jumps, lands, crouches and climbs. Compare a deliberate jump with stepping off a ledge.
4. At the auxiliary generator, aim at the panel and use **F8** to select **Combined**. Strike the folded metal with the hammer three times. An off-target strike should leave the crease alone. Remove the newly exposed fastener. Use the wrench on the separate seized fastener. Hold the left mouse button and correct with the arrow keys. Release partway through, then resume and check both travel and stress. Try again with sustained overcorrection to shear the head. Remove the other retainers and lift the panel in each case.
5. Choose **T → Save equipment**, then **Continue** from the menu. Check the belt contents, original key assignments, active tool and right-thigh socket. This checkpoint saves equipment. Aurora's activity and generator repairs last for the session.

## Integration sequence

| PR | Reviewed baseline | PR base | Integration check |
| --- | --- | --- | --- |
| [#20](https://github.com/TAM-Hiding/requisition-denied/pull/20) | `1ac79ff` moving platforms | `main` | Verify riding, intentional pushing and suspended-beam response. |
| [#21](https://github.com/TAM-Hiding/requisition-denied/pull/21) | `d9700c8` equipment and search | `main` | Integrate after #20. Check carried loads, physical search and launcher refresh on that combination. |
| [#22](https://github.com/TAM-Hiding/requisition-denied/pull/22) | `93aee47` industrial maintenance | #21 | Retarget to integrated main after #21 lands. Check access, panel retention and equipment checkpoints. |
| [#23](https://github.com/TAM-Hiding/requisition-denied/pull/23) | `38e3002` Aurora, plus RD-018A | #22 | Integrate last after reviewing the combined contact handling and completing the operator playtest. |

The four PRs were open drafts at baseline verification. Preserve commit ancestry when merging this stack. If a parent is squash-merged, transplant only the child's unique commits onto the integrated parent and review the resulting diff before merging. Keep parent branches until dependents have been retargeted. Re-run `bash tests/validate.sh` under Godot 4.7.2 on the final integration commit and repeat the crane, contact and save/Continue checks on the operator's Linux desktop.

### Two conflicts when integrating #20

The combined checkout exposed overlapping edits in `scripts/locomotion/contact_push.gd` and `scripts/locomotion/otis_locomotion.gd`. Keep #20's effective mass, contact-point velocity, platform motion and support load transfer. Route Otis's side and floor contacts on Aurora through her per-frame push budget. Keep the jump signal and emit landing speed from the velocity just before the move.

The [tested resolution patch](rd018a/rd015d-locomotion.patch) targets the exact #20 source for these two files. When resolving this stack on those revisions, restore the two conflicted paths from `1ac79ff` in the integration checkout, then run `git apply --check --unidiff-zero docs/rd018a/rd015d-locomotion.patch` followed by the same command without `--check`. Review both files before staging. For later edits to either file, reconcile the changes manually. This resolution was tested in an isolated checkout. The open PRs preserve their original branch relationships.

## Flight and equipment design

Aurora chooses an activity, a point to watch and a desired station. Short sphere sweeps select a direction in three dimensions. The flight controller converts its requested speed into capped thrust, including gravity compensation. A separate torque controller turns the optic toward the subject and levels the chassis. The rigid body keeps momentum after a hit. The core collides with Otis and physical stock, while the antennae and fins are visual details.

| Flight parameter | Default |
| --- | --- |
| Mass | 3.2 kg |
| Principal moments of inertia | 0.052, 0.062, 0.049 kg·m² |
| Maximum total thrust including hover | 44 N |
| Maximum stabilization torque | 1.25 N·m |
| Gravity compensation | 100% |
| Linear / angular damping | 0.20 / 1.60 |
| Maximum intended cruise speed | 1.75 m/s |
| Maximum deliberate push from Otis | 36 N, or 0.60 N·s per 60 Hz step |

The flight controller limits its own thrust and rotational correction. Incoming stock keeps its own physical contact response. The player controller sweeps against the core and applies a share of Otis's traction budget. Minor contacts are usually silent. Dense clutter can still delay an approach. A waiting assignment survives a temporary retreat.

The occupied hand uses an oriented grip marker and articulated fingers. First-person presentation, third-person display and inventory inspection share the same handle reference. The thumb opposes the curled fingers, and a trigger profile leaves the index finger extended. Jump and landing cues come from the locomotion controller. Knee compression starts on the same input tick as the jump and landing flex depends on the impact speed. The stowed Uni-Bolt retains its full size and tracks the thigh.

A fresh seized fastener starts centered and gives the player 1.1 seconds to seat the wrench. Balanced travel then takes about 6.2 seconds. The green half-width narrows from 61% to 26% of the track's half-width as resistance builds. Indicators show travel and stress separately. The bolt owns both values as well as the engagement clock, so letting go cannot renew the seating period. The panel corner and its collision geometry share the same thin sheet profile.

## Save verification

The intermittent layout-export crash reproduced on the unmodified RD-018 baseline in Godot 4.7.2 on Linux. In 100 process runs, 8 crashed inside JSON encoding, 3 failed the concurrent-writer assertion and 89 passed. Concurrent encoders had shared the units dictionary and could share nested record metadata. Each writer now serializes its own copies. Atomic publication still permits only one winner for a destination.

All 100 fixed process runs passed, including 400 concurrent byte-for-byte encoding checks per run. A separate 1,200-race save experiment with the approved Hall layout produced one complete, byte-exact winner each time. These tests exercise the observed failure mode on this engine version.

Equipment checkpoints use a different path. The desktop check restored the last valid equipment save through the main menu's **Continue** after the inventory rejected a later save containing an unsupported item. The rejected operation displayed a reason and left the previous file byte-for-byte intact. Old v1 and v2 fixtures restored loaded pouches, the active hand, the thigh socket and custom hotkeys. The operator's earlier equipment-save failure remains unidentified.

## Desktop observations

On Linux X11 with Godot's compatibility renderer and Jolt, a scripted sprint contact moved Aurora 1.43 m. The measured maximum player push was 0.60 N·s in one tick. The minimum capsule-axis to probe-center distance was 0.500 m against a combined radius of 0.495 m. After the player sidestepped, her station error settled to 0.038 m.

A physical cabinet leaf swung to 115° while the probe yielded. A 1.44 kg toolbox impact displaced her 0.55 m. In a powered-crane run the probe cleared a suspended 5,000 kg block by moving 1.17 m. Measured block displacement, peak tilt and peak tension matched the control run at the precision logged. In a separate direct collision, a 600 kg body retained over 99% of its incoming speed.

A scripted wrench run paused at 31% travel, resumed, and loosened the bolt after 7.32 seconds of active input. Three separately aimed hammer blows struck the rendered corner and its changing collider. Initial panel art clipped through the bolt in review. The final fold has a bend radius and clears the hardware. First-time readability and preferred tool angles still need operator judgment.

| Inspect | Gameplay captures |
| --- | --- |
| Aurora | [Optical assembly](rd018a/aurora-optics.webp) · [Player contact](rd018a/physical-bump.webp) · [Recovered hover](rd018a/recovered-hover.webp) |
| Flight and machinery | [Vertical investigation](rd018a/vertical-investigation.webp) · [Suspended load](rd018a/suspended-load.webp) |
| Sheet repair | [Damaged corner](rd018a/panel-bent.webp) · [After three strikes](rd018a/panel-repaired.webp) |
| Wrench | [Initial engagement](rd018a/wrench-engagement.webp) · [Under load](rd018a/wrench-loaded.webp) |
| Equipment | [Belt prompt](rd018a/belt-prompt.webp) · [Worn belt](rd018a/belt-equipped.webp) · [Inventory wrench](rd018a/wrench-inventory.webp) · [Save rejection](rd018a/checkpoint-denied.webp) |
| Otis in motion | [Airborne](rd018a/otis-airborne.webp) · [Landing](rd018a/otis-landing.webp) · [Thigh attachment](rd018a/thigh-dock.webp) |
| Tool hand | [Hammer](rd018a/hammer-grasp.webp) · [First-person hammer](rd018a/hammer-first-person.webp) · [Uni-Bolt trigger](rd018a/trigger-grasp.webp) · [Wrench](rd018a/wrench-grasp.webp) |

A separate centered drop uncovered Otis riding the probe as it tried to escape. Aurora now uses lateral thrust to clear a standing load and Otis temporarily excludes her from moving-platform carry while his feet are on her. Normal moving platforms retain their carry behavior. Otis reached the deck after 2.92 seconds without movement input, with a peak transfer of 0.60 N·s. In a wall-confined encounter he could sidestep 3.59 m.

During 90 seconds of rendered autonomous play, Aurora flew 41 m, varied altitude from 1.22 to 3.57 m, crossed the doorway, watched Otis silently for about 19 seconds and made one idle remark. Tool review from five angles found the first trigger pose placed the index inside the receiver. Lowering the grasp by 19 mm moved the index below the housing, at the paddle. The hammer and wrench now show fingers and thumb on opposite sides of the handle. A 306-pose sweep of the mounted tool covered standing, locomotion, jump, landing, crouch and all three climb variants.
