# RD-030B.7.4 · Movement, animation and embodiment

2026-12-20 · [Parent #52](https://github.com/TAM-Hiding/requisition-denied/pull/52) at `10ed6c651696d0a39489ce36ef46c8fa4ca696a0`. Stacked draft. Godot 4.8 stable, Jolt, 60 Hz physics.

## Two native playtests

1. **Otis.** Use C for third person. In T move a loaded wrench holster across the belt. Press Ctrl+F10 to unpack the [motion stations](hall.md) on clear floor under the mezzanine. At the bench look down and pause, then draw from the changed slot. Watch the palm leave the bench, the handle clear the holster and the feet stay planted. Press 1, try the wall and go to the marked duct. Tap Alt to crouch, hold Alt to crawl, move through and tap back up twice. Compare the [transfer](draw.md) and [posture](pose.md) notes. Move clear and press Ctrl+Shift+F10 to pack up.
2. **Machine.** Order Hall N. Pilot the LW-2 from its VC. Look sideways a little and then farther. Follow should let the head lead, then step the body around. Z cycles Follow → Locked → Independent. Choose Independent before the [bracket task](../rd030b73/bay.md). Equip and stow the loose gun, use the other hand to hold the angle with Shift+G and mate with J. Change hands, draw, aim and install. Release any remaining grip, back away and check the joint before removing the round. Turn on F11, exit piloting and watch the soles. F12 writes the last six recorded seconds to `user://motion-*.json`. Include that file and a floor-level image if the tread, armor or bolted plates disappear into the deck.

Both sequences have headless coverage in parts. Hall N also has continuous gameplay-input fabrication replays. The rebuild uses scripted catalog placement and actual fasteners. The camera, input feel, visible clipping, manual assembly and native acceptance are open. Frame sheets use offline rendering of exported Godot geometry and sampled transforms.

## Control ownership

The common [request queue](../../scripts/character/limb_requests.gd) is rebuilt for each update using actual installed limb identities. Higher priority claims supersede lower ones on that limb. Manual drives, climbing, physical grips, transfer, equipment, reach, crawl, passive rest, swing and idle are ordered from highest to lowest. Reach checks reject nonfinite or distant targets. Each adapter selects the surface and pose appropriate to its hardware. A physical grasp continues to constrain the load while the operator jogs a supporting arm.

* **Otis.** OtisLocomotion selects the allowed collision profile. WayfarerRig evaluates the base stance, resolves arm requests and applies the resulting visual pose. Contact and draw targets use the moving shoulder and mounted tool frames. EquipmentController advances the transfer in physics time. HeldItemPresentation follows the committed owner. Passive contact has no physical authority.
* **Pilot.** OemOptics feeds [steering intent](steering.md) to the existing drive. OemGait commands the installed legs and the engineering jog can replace leg targets at rest. MountedLoadout owns a socket approach. ManipulatorGrip retains the load, and ManipulatorTool owns the selected gun sight outside transfer or manual control. OemLimbs drives the motors once using the resulting targets. The rigid bodies remain authoritative. Inactive machines receive the existing balance path. Losing the pilot clears pending reaches and requests.
* **Feet.** The [contact study](floor.md) distinguishes the rubber insert, rigid hardware, physics proxies and actual local surface. The parent already had bounded chassis torque, supported launch and foot force assists. No global Jolt tolerance, height, chassis torque or floor lock was added. The new recovery step only covers eligible free LW-2 pairs. No automatic hand brace or force-bearing Otis contact was added. A body can still fall.

## Verification and follow-up

[Fabrication, sockets and profiling](verification.md) records the successful and failed replays. Run `bash tests/validate.sh` with GODOT_BIN pointing to Godot 4.8. The draft PR holds the tested commit, CI URL and shutdown diagnostics. Native acceptance remains separate.

Keep the [previous observations](../rd030b73/gait.md) for slower LS-2 starts, reduced LD-3 crouch, the [loaded LD-3 turn](../rd030b73/ld3.md) and LR-1 skid open. Current tests do not establish that they are fixed. Retain [B.8 and later work](../rd030b73/backlog.md) for multi-line crane rigging, table fastening, damage, repair, frame transfer and autonomous fabrication. Retest plated contacts, off-axis recovery, held-tool clipping, crossed gear paths and interrupted motion during the next native pass.
