# RD-028 · Engineering Test Hall machine trial

Use Godot 4.8 stable and a disposable save profile. The trial uses actual delivered stock and ordinary removable Uni-Bolts. Leave the delivery pad clear between orders.

## Set up

1. Choose **Engineering Test Hall**. Tap **E** on the service belt at the west workbench to wear it. **2** draws the Uni-Bolt on a fresh belt. **1** stows it.
2. At the **Development scrap rack** in the adjoining chamber, tap **E**. Choose **Vehicle Parts → Build Reference Cart**. The jig bolts together 13 parts on the Hall pad. **Structural Stock** supplies plates, angles and rails for changes. For individual modules select **Vehicle Parts**, choose a part and press **Deliver One**.
3. On foot with the tool stowed, aim at a module and tap **E → Machine Diagnostics**. Record the assembly and cluster IDs, wheel count, energy (Wh), available output (W) and control owner. Compare the same readings from the seat and battery. **F3** shows physical connections.
4. Choose **E → Mount Seat**. Drive clear of the pad with **WASD**, steer with mouse X or **Q/E**, hold **Shift** for precision and use **Space** to brake. **N** selects Neutral. Stop on level ground, press **P** to park and **F** to dismount. Order a spare VC-1 cluster and a Stage II battery separately.

## Change one connection at a time

With the Uni-Bolt equipped, press **R** for removal and left-click a bolt head. The default removal window is five seconds. Check the tool mode before reinstalling. Remove every bolt holding the chosen part. Hold **G** to manipulate it, use the wheel for reach, middle mouse to rotate and **J** to mate a mounting face. Tap **G** to leave it loose. For installation, aim through the exposed mounting lip into the backing plate and left-click. Avoid drilling into the floor.

| Physical test | What to verify with Machine Diagnostics |
|---|---|
| Unbolt the only battery. Leave it resting on the deck. | Inspect the **seat**. The frame has no supply. The detached pack retains its own charge. |
| Bolt the same pack back on. | The same cluster regains power. Drive briefly and check that charge falls under load. |
| Unbolt the cluster while leaving the battery attached. | The seat still reports energy, but the assembly has no controller. The loose cluster cannot drive it. |
| Bolt the spare VC-1 onto the deck with its arrow facing forward. | The cluster ID changes. The frame and battery remain the same. |
| Bolt the original cluster onto a free portion of the deck as well. | Two clusters lock out both controllers. Remove one to restore single-cluster control. |
| Unbolt one rear wheel through the deck and move it clear. | The powered wheel count drops. Remaining motors may still move the cart with less control. Refit the same wheel in its original orientation. |
| Substitute the Stage II battery for the Stage I pack on a clear mounting surface. | A charged pack offers up to 1,200 W instead of 400 W. Stage I motors still have their own force and speed limits. |

If the chassis settles over a wheel, support it with the [overhead crane](../rd022/README.md#first-drive) using the two lifting eyes. Lower the wheels onto clear flooring before testing propulsion. For custom frames, [match roller handedness to the cluster arrow](../rd022/README.md#build-your-own). Check for structural anchors, an empty pack or a misaligned module if the cart cannot move.

## Restart and operate

On foot, try **Follow Otis**, **Stop Vehicle**, **Resume Vehicle** and **Go There** from the cluster menu. Left-click a clear floor destination. Stop again before disassembly. If a route pauses after a disconnect, restore power and control before resuming.

Finish all grabs and transfers. At the administrative terminal choose **Checkpoint → Save Facility State**. Wait for confirmation, exit completely and select **Continue saved world**. Compare the installed cluster ID, wheel count, fasteners and remaining charge. Drive again, park and re-save. Repeat once with a disconnected battery. It should remain separate through Continue and restore power only after fastening.
