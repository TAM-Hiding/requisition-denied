# RD-030A · Robotics inspection guide

Godot 4.8 stable · Engineering Test Hall · design acceptance candidate

![Hall issue station showing a six-leg platform](studies/terminal.webp)

## First inspection

1. Use a separate development save profile. Face **RD MOTIVE / ROBOTICS 01** at the end of the industrial delivery pad in the Hall. Tap **E**. The original Development scrap rack also has the **OEM Robotics** tab. Drag a preview to turn it. Scroll down to the six jig orders.
2. Order a **six-leg deck**. Leave the striped area clear for delivery. Inspect the installed articles with E and **Machine Diagnostics**. The 12 physical parts are joined by nine bolts and two keepers. Remove a corner bolt to detach a limb. Reposition the assembly before ordering another.
3. Stop and unrig the deck. On the pack choose **Release Latch**. Even before lifting it away, confirm that the camera and powered poses lose power. Use ordinary G handling to move the pack. Set it on the open face, release the grab, then select **Insert Module** on the pack or receiver. The nearest compatible free article within 460 mm seats at the tray datum. Repeat with the controller and compare serials. The receiver stays bolted down.
4. Order the **wheeled frame**. Use **Assign Camera** on the raised stalk to label it and make it primary. Give the rear stub slot 10. **View Onboard** opens an inspection feed. Use **Ctrl+0** for the rear view, **Ctrl+Tab** for primary and **E** or **Esc** to return. Bare equipment numbers return to Otis. Shift+numbers remain reserved. The viewing session never grants steering authority.
5. On the **scrap plate**, try **Cycle Pose** on the three arms. Observe the individual wrist paths. Two 180 W motions plus 4 W standby fit one BP-I. A concurrent third motion requires more power. For the passive heavy frame, inspect the folded legs and stance before fitting power or control.
6. Order a loose **RF-II** frame. Inspect the two shoulder faces, two lower pads, crown and back. Try an AF-23 adapter and a larger arm. Inspect clearance throughout the motion. Use a raised support for leg extension. Save, exit, Continue and check names, poses, retention and individual connection identities.

The 24 loose articles comprise three frames, two adapters, four receivers, four arms, five legs, two cameras, three heads and one deck. Packs and VC-1 remain under Vehicle Parts. Single-bolt jigs are intended for easy disassembly. No component count or torso requirement decides anatomy.

## Engineering sheets and photographs

- [Frame dimensions, flange patterns and service clearances](frames.md)
- [Limb kinematics, reach, load and actuator ratings](limbs.md)
- [Rig layouts and proposed Stage I adhesion sizing](platform.md)
- [Optics, hotkeys and UV ink exercise](optics.md)
- [Matched studio and Hall views, assembly photographs and independent review](review.md)

## Machine boundaries

Structural stock, bolted cartridges, welds and closed latches use the RD-028 graph. A receiver is passive. The physical VC-1 carries control identity and supplies the local −Z forward reference, aligned by the socket on insertion. Directly fastened legacy VC-1s and batteries continue to work. A tray accepts the flange dimensions of its named pack. Stage does not gate structural joints. A retained module cannot also be bolted or welded into the structure. Release opens the keepers and removes the graph edge. Insertion checks the centre path and destination shapes, then seats the article in one step. The keeper has no fracture or wear model.

Each arm or leg has one rigid cartridge and separately pivoting kinematic bodies. Target hits resolve to that cartridge. The body carries the complete rated mass, so moving the links does not redistribute inertia. Neutral service shoes support the test rigs. Pose sweeps can intersect surrounding work and exert no manipulation or propulsion forces. The shared battery bank supplies controller standby, working optics and moving actuators before wheel power. VehicleDrive calls the existing MachinePower debit once per island per tick. An unavailable supply stops the sweep. A disconnected or failed sensor releases the live view.

Checkpoint extension **robotics_version 1** pairs with **connections.latches**. Each OEM article stores its recipe and serial, normalized pose, camera label, preferred slot and primary flag. Latch records preserve the group, dock, removable article and rigid root. Validation checks recipes, seat alignment, unique retention, graph reachability and value ranges before publication. Earlier worlds without OEM records may omit the extension. The second fixed screen has no independent saved state. Restore rebuilds joints, derived capabilities and feeds from hardware. Pending motor requests and live views remain off. Keep the original checkpoint when trying newer components on an older branch.

## Proposed RD-030B sequence

1. Keep solver roots per rigid island. Add joint edges with stable endpoint serials and explicit power and control continuity. Traverse those edges once per topology revision, deduplicating packs, controllers and consumers. Stop control on conflicting clusters and recompute after separation.
2. Replace the bench pose path with bounded drives, distributed link mass, joint feedback, hard stops and collision checks. Allocate a single machine budget each physics tick and meter actual work once. Compare isolated, stalled, concurrent and interrupted loads against the present fixtures.
3. Use the selected arm’s GripCenter for E reach, G constraints and tool alignment. Start on the three-arm plate. Verify load reactions, release, blocked paths and handoff before coordinating multiple arms.
4. Replace service shoes with measured sole contacts. Validate supported mass, friction and balance on four, six and eight legs, then the heavy pair. Require verified contact, surface compatibility, available power and a release path before attempting adhesion.
5. Version joint state and cold-test asymmetric builds and controller loss. Keep damage and identity transfer for RD-030C.

Run the headless suite with `GODOT_BIN="$HOME/.local/bin/godot48" bash tests/validate.sh`. Focused scripts are in [the fixture directory](../../tests/fixtures/rd030a). Run persistence twice in one isolated profile, passing `-- --restore` only on the second invocation.
