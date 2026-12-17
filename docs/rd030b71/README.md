# RD-030B.7.1 · Playing as a fabricated body

**Start with Hall Jigs → M · Service carrier.** It comes loaded, facing its work. With Otis, stand to the right of the arm facing the plates. Aim at the VC-1 and tap **E → Pilot Machine · Development**. Look slightly down and right and press **E** to inspect the steel.

Open **T**, check the mounted dock and rack, then close with **T**. Press **1** to draw. Leave the cart stationary, hold **RMB** and click **LMB** once. Check for 19 rounds. Press **B**, tap **R**, then click **LMB** to recover the same bolt. Release RMB and press **1** to stow. Reverse with **S** and exit with **Esc**. [Detailed setup and custom mounting](carrier.md)

## Controls

| Action | Player mode |
|---|---|
| Move and turn | WASD requests travel along the horizontal view direction. Shift boosts. Looking around leaves a held direction alone. Release and press again to use the new heading. Y toggles body-relative travel. Use ← / → or Q / R to turn. Uni-Bolt takes R, and seated wrench work uses the arrows for balance. |
| Posture and support | Tap Alt to crouch or stand on supported legs. Holding it never enters crawl. Space requests one grounded jump. With a supporting hold, hold Space to pull and release to lower. |
| Look | Mouse pans and tilts. C switches onboard and chase. Wheel zooms in chase. Ctrl+1…0 selects installed optics and Ctrl+Tab returns to primary. |
| Inspect and use | E inspects visible articles or requests a physical reach for doors, switches and latches. A bare lens cannot operate hardware. |
| Grip | Hold G for 200 ms. Move the mouse with loose stock and use the wheel onboard for depth. Tap G to release. Tab selects a different arm without dropping the first. Ctrl+G releases all, including supporting holds. |
| Precision | Begin with Shift+G. Middle-drag turns the wrist. B requests squaring and J a face approach. A tool's own action takes precedence. |
| Equipment | T shows mounted equipment. 1–9 draw or stow with the active arm. Press Shift+one number and Shift+another to swap. Spare parts lying nearby contribute no slots. |
| Tools | LMB operates, RMB sights the Uni-Bolt, R selects removal, V changes grade and B replenishes from a reachable rack. Seat a wrench at the working end, hold LMB and correct balance with mouse or arrows. |
| Exit | Esc returns to Otis and releases loose loads. Lower them first. Focus loss, a disconnected active optic or power loss can also end control. |

**M toggles engineering mode.** It starts body-relative. J/L, I/K and U/O jog shoulder, elbow and wrist. Shift links held arms. F assists a targeted reach. G closes or releases the jaw, Shift+G clears all and E retains the older jaw action. Return to player mode for normal tool input. Switching mode clears pending commands.

## What to test next

- **J** compares a 357.75 kg plated LD-3 with your machine. Check for foot-to-foot contact through the full stride. Walk, brake, strafe, reverse, jump, crouch and extend an arm. Compare standing powered and with an empty pack for 15 seconds each. [Measured motion and nine shoe configurations](mobility.md) · [216 recorded windows](shoes.csv)
- **F · Mantis** tests independent arms. Grab with G, switch with Tab, carry a second object, change view and try a low brace. Two MA-2s cannot raise the entire chassis.
- **K** measures grip load on a freestanding structure. At rest hold G, Tab, hold G again. Hold Space briefly, then release and wait for touchdown before clearing grips. Expect about 50 mm of clearance. This is a small load test. **L** retains the precision fit fixture. Use M for the practical demonstration.
- **A–D** retain suspension, handling, mating and biped fixtures. **E–I** preserve the five shop creations and their original indices. No existing stock has been renumbered.
- Build with the new [Equipment catalog](equipment.md). Compare the empty machine with a fitted rail, clip, dock, bin or rack. Detach a full dock, save and Continue. Its tool should remain with the dock, and no longer appear on the machine. Try two carriers and compare their hotbars.

## Implementation map

| Shared implementation | Body-specific responsibility |
|---|---|
| BodyActions.sight and OtisController.target_hit check the live reticle and eye. InteractionService supplies inspection records, switches and door actions. | OemOptics resolves an installed pupil and checks its own geometry. The jaw must actually reach controls. [Camera limits](vision.md) |
| The same InputMap actions, grip threshold, hotkey decoder, physical grip eligibility, placement response and alignment geometry drive the interactions. Probe and OEM sessions share RemoteInput handoff. | Otis uses shoulder and hand points. ManipulatorGrip uses bounded jaw forces, joint targets and contact. [Grasp limits](arms.md) |
| MotionIntent shares direction, per-axis acceleration and travel phase. | Otis retains character sliding, crawl and authored traversal. OemGait meters support, motors, stance traction and takeoff against the built graph. VehicleDrive retains steering and wheel contact. |
| EquipmentDiagnostics cells, InventoryScreen styling, WorkshopWearable clips, InventoryContainer records and the same fastener registry carry ownership and contents. | MountedLoadout resolves reachable hardware on the current assembly each tick. Secure contents use ordinary inventory abstraction. Slot ordering, reach jobs, grip, camera and input state are session-only. |
| FasteningTool.command, operate, probe, fire and removal use existing serialized rounds. ServicePanel advances the same wrench work. | The operator supplies a camera and workshop refill. A machine supplies the physical barrel, a compatible grip and a finite rack. Otis still has workshop replenishment. [Tool limitations](tools.md) |

The operator keeps inspection knowledge. No personal belt or hand slot crosses over. An open basket carries loose rigid bodies. Only actual secured equipment exposes storage. Wrench tests stage the workpiece. Hammer operation, welding by robot, autonomous regripping, continuous ledge ascent, and general multi-body crane rigging remain outside this candidate.

## Verification

The parent is `2e877cf81a59e105318fd989a51ce70e08eec89c`. Set GODOT_BIN to the installed Godot 4.8 executable and run `bash tests/validate.sh` from the repository root. It isolates save data, imports the project, and rejects engine errors even on a zero exit. Earlier joint tests explicitly toggle M. Nine new fixtures use normal input, real graph and storage operations, or controlled physics comparisons. The headless carrier test positions Otis by the VC and uses the normal context dispatcher because the display cannot capture a mouse. The pilot uses viewport events. Native aim, visual comfort, timing and the operator's exact plated build remain acceptance items.
