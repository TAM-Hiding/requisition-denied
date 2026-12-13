# RD-029 · LF-01 laser fusion

## Start a disposable Hall trial

From the repository root on Linux, use the same profile for both launches.

```bash
XDG_DATA_HOME="$HOME/.local/share/rd029-trial" GODOT_BIN="$HOME/.local/bin/godot48" ./packaging/linux/launch
```

Choose **Engineering Test Hall** for a fresh development world. Choose **Continue saved world** for a checkpoint. To reset a trial, relaunch and choose **Engineering Test Hall** again. Saving a new trial replaces the current manual checkpoint in that profile. Keep RD-029 checkpoints separate from earlier builds, which cannot interpret welds.

## Bring the cart to the work

Find the cream and green LF-01 beside the west service belt bench. Stand at the yellow push bar with empty hands. **1** stows the active belt tool. Aim at the cart within two metres.

| Input | Result |
| --- | --- |
| **G** | Grip the handle and release the brake. Walk forward or backward and turn gradually with the mouse. Press **G** again to let go. |
| **P** | Park and release the handle. When standing free, aim at the cart and press **P** to toggle the brake. |
| **E** | Take the handpiece from the parked cart. Press **E** again to return it. |
| **Left mouse** | Press for a short tack. Hold and trace slowly along an exposed joint. Release to interrupt the bead. |
| **F3** | Inspect the selected member and its connections, including weld length, nominal rating and failures. |

The 120 kg cart rolls on a fixed rear axle and front swivel casters. Watch the forks reverse when pulling. Keep the cart upright and leave clearance for the handle. The whip reaches 6.1 m from the machine socket to the back of the handpiece. Overextension disarms and returns the tool without jerking the cart. The visible cable pays out and sags but can pass through scenery. It does not wrap or pull loads.

## First seam

1. At the **Development scrap rack**, deliver a medium flat plate and short angle iron from **Structural Stock**. Move each clear of the pad. Lay the angle across the plate, one leg flat with its outer edge exposed. Use **Shift+G** for precision placement and **J** for mating faces. Release the workpiece.
2. Park the LF-01 nearby and take the handpiece. Tap **Alt** to crouch near low work. Aim the red guide where the edge meets the plate. Get close enough for **Joint ready**. A gap over 4 mm, a hidden seam or the broad middle of a face will not work.
3. Tack once. Hold still, then move slowly along the edge. Release, leave a gap and start again. Check the two sections and their combined length with **F3**. Running over a finished section adds no strength.
4. Return the handpiece. Move the joined stock. Add a Uni-Bolt through the flange away from the bead, then withdraw that bolt. The welded edge should still hold. Welds cannot be withdrawn or cut in this milestone.

## Powered assembly and Continue

Use **Vehicle Parts → Build Reference Cart**. Park it on a clear floor. Weld an accessible edge of the VC-1 mounting plate to the deck while it is still bolted. Return the handpiece, withdraw its mounting bolt and use **E → Machine Diagnostics** at the seat. The same cluster should still control the cart. Check battery count and output, drive, stop and dismount. Try this at a fixed wheel mounting lip on a supported frame. Tires, rotating hubs and module housings cannot be welded.

Release the cart handle, dock the handpiece and finish any grabs. Choose **Checkpoint → Save Facility State** at the administrative terminal. Exit completely and relaunch with the same profile. Continue, check the welder position and brake, inspect the weld, drive and save again.

## Implementation and limits

- The editable cart shell and running gear use the existing formed-metal mesh tools in `scripts/welding/welder_skin.gd`. Four tread contacts apply bounded rolling, lateral and brake reactions. The handle applies limited horizontal force. LF-01 has no drive controller or traction battery. Its self-contained fusion source creates no charge in the workpiece.
- `WeldSeam` tests real straight edges on box sections, individual stock flanges and fixed mounting plates. Curved and irregular surfaces are outside V1. Aim assistance covers 24 mm. The nozzle must be within 620 mm and the eye within 1.45 m. A tack spans 6 mm. Continuous samples bridge at most 12 mm per physics tick. Moving too quickly leaves intermittent tacks.
- `WeldSegment` stores a serial and local span in both members. The formed bead, heat tint, cooling emission and fractured crown are generated from that span. The equipment audio bus carries a locally synthesized loop. No external assets or consumables are required.
- A FastenerConnection carries bolts and welds together. The existing load solver weights direct load and moment by deposited length. In this game's balance, 25.4 mm carries the nominal load of one standard bolt. A fracture removes only the failed span. Remaining links still carry load. The [RD-028 network](../rd028/architecture.md) follows the resulting graph.
- RD-019 world format 1 gains paired `welding_version: 1` and `connections.welding.version: 1` markers. Legacy checkpoints lacking both load with a docked cart. LF-01 and LF-01/handpiece remain paired. The extension stores cart pose, motion, sleep and parking, live and fractured spans, endpoint IDs, group IDs and serial counter. Strength, cable pose and capabilities are reconstructed. A checkpoint requires the tool docked and handle released. History is bounded at 40,000 segments including failures. Large builds have one mesh per segment and repeated overload calculations. The history limit is not a performance target.
- Run `GODOT_BIN="$HOME/.local/bin/godot48" bash tests/validate.sh` for regression coverage. The RD-029 fixtures exercise the rolling chassis, seam geometry, handpiece, mixed joints, failure, checkpoint rejection and a separate cold Continue process.
