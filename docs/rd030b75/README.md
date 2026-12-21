# B.7.5 • Wayfarer frame controls

2026-12-20 • Branch `feature/rd-030b75-frame-parity` from [#53](https://github.com/TAM-Hiding/requisition-denied/pull/53) at `08e93c342f98c149b1d4bff04134f3f930108908`. No merge. The PR records its tested head and CI run.

## High-output option

Order **Hall Jigs → O · Wayfarer Sprint** on a clear pad. Pilot the survey head and face the open aisle. Hold W for a second, release, turn 90° and try D. Allow at least half a metre to brake. Shift+Y downshifts for close work. The long aisle ends at equipment. Leave room for a real fall when crossing seams or striking loose parts.

This separate 133 kg assembly has [LW-2H cartridges](sprint-legs.md) and the [BP-II S pack](sprint-power.md). The [matched Sprint trial](sprint-drive.md) enforces the 10% travel, stop and yaw targets in CI. It still accelerates more slowly than Otis. The feet skim the floor at speed and the controller can slide several metres per second on contact. The stock-pattern LW-2 remains available. Hall N still supplies the original work bay. [Sprint work-bay checks](sprint-pedestal.md) use the heavier equipped variant.

## What to play

1. Order Hall N at the scrap terminal. Check the AW-2 and LW-2 pairs under **OEM Parts** with the Arms and Legs filters. Inspect both sides, rotate the preview, then order a single component. [Browser results](browse.md)
2. Pilot a healthy walker. Move the mouse through a quarter turn in 0.75 s. Try W, release, then strafe. Locked is the default. **Shift+Z** resets an older VC, **Z** cycles modes and **Shift+Y** selects slower walking for close work. Try inventory and chase orbit. [Steering](steering.md) and [drive measurements](drive.md)
3. Look at the yellow dot on N and try a shot with the angle loose. Check the gap warning. Grip the green area, bring the angle onto the panel with J, then aim and install. Back out and recover the same bolt. Repeat on the other hand. [Target, controls and matrix](pedestal.md)
4. Move a loaded pouch with T. Compare the cross-draw in C and first person, then stow the tool. Try the wrench, hammer and OC-01. Listen for a seated shot, removal, refusal and empty trigger. [Presentation](presentation.md) and [tool changes](tool.md)

## Engineering status

The original LW-2 movement trial issues the same W, 90° mouse sweep and D inputs. Both cameras reached 89° in 45 ticks. The 129 kg assembly started turning on tick one and reached it in 47. Forward and lateral travel and stopping distance missed the 10% target. Do not treat a green regression suite as a linear parity result. Run the same drive fixture with `PARITY_STRICT=1` for the additional acceptance assertions. Otis retains his speed and acceleration. A discarded distributed-thrust experiment approached 4 m/s but the feet slid over 3 m/s and the knees collapsed during sustained travel.

The separate Hall N trials use the physical workpiece and backing, with different approach and tool inputs. Headless tests can verify collision, ordering, ownership and endpoints. They cannot establish identical end-to-end manual operation or native feel. The opposite-hand build has scripted part placement and real drilled connections. The old long and delayed-turn routes explicitly select Independent and precision walk to isolate the original approach. The delayed replay retained 1,809 upward contacts, no inverted contacts and a 1.24 mm peak loaded tread projection.

Review found that the previous fixture could report an alignment error while a nearer obstruction still occupied the physical bore. Obstruction now takes precedence over the lateral miss message. No gap, range or line-of-sight allowance was increased. The review also identified stale body references and unsupported reaction moments in the experimental acceleration path. That path was discarded.

The draw and movement replays use actual sampled meshes with offline cameras and lighting. The browser sheet projects Godot controls and geometry with approximate text. The driver close-up uses sampled mechanical transforms and recorded Godot equipment audio. Native UI, cadence, hand clearance, sound balance and operator acceptance remain open.

## Carry forward

Resolve the speed and support tradeoff before claiming equivalent hardware. Preserve [plate-shoe penetration, grating and delayed contact history](../rd030b74/floor.md), rocking, LS-2 startup, LR-1 skid and loaded LD-3 turns. Retain the B.7.6 power/receiver and B.7.7 specialized limb program, then [B.8 rigging and table restraints, B.9 ranged Uni-Bolt, C damage, D chassis transfer and E autonomous procedures](../rd030b73/backlog.md). No purchase entry for unfinished hardware.
