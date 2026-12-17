# RD-030B.7.2 · Service cart playtest

Parent [#50](https://github.com/TAM-Hiding/requisition-denied/pull/50) at `8fb6db72b051bcaa86d8301331d19c3a3c1f8590`. Godot 4.8 stable with Jolt. No migration step required. Keep a copy of a valued world before testing a new build.

## Native check

1. Order [Hall M](carrier.md) on a clear pad. Wear recognizable gear and enter **Pilot Machine** on its controller. Look back at Otis in both views. Try **T**, inspect the empty dock, then press **Esc** once. Otis should remain at his own position with no first-person overlay.
2. Aim at the loose red gun to the left. Press **E**. Hold **RMB** to sight, wait for the ready cue and click **LMB** at each painted ring. Use **R** and **LMB** to recover a round. Try **V** for grade and **B** for refill. Turn with the arrows. On wheeled machines without legs or support grips, **Space** requests the physical parking brake. The next movement command releases it.
3. Press **1** to secure the gun. Use **C** to check the socket, **2** to draw and **X** to drop. Try a blocked draw and an empty or missing socket. The item should keep its previous owner on refusal. **T** supports drag transfers, inspection and shortcut changes. **2–6** address the first five installed storage slots.
4. Try **Tab** with another jaw carrying stock. Hold **G** for cargo, **Shift+G** for precision, tap **G** to let go and **Ctrl+G** to clear cargo grips. A carried gun needs **E** before normal tool input. **C** changes view, **Y** changes heading reference and **Ctrl+1–0** or **Ctrl+Tab** selects an installed optic. **M** opens [manual joints](spatial.md) and retains the old engineering E contact test.
5. Exit near the cart, then compare Continue with the gun stowed and in hand. A stored item stays in its socket. Leaving control or losing power releases a hand tool in place. Loading never resumes a pilot session. Pick up the loose tool again with **E**.

## Implementation and evidence

- [Aim](aim.md) records the baseline, surface errors and projection measurements. [Retention](equip.md) covers the physical joint, proximity, clearances and mass. Only the Uni-Bolt II uses this new powered equipment lock. Wrenches retain their contact controls. Other articles remain cargo.
- [Inventory](inventory.md) describes the shared screen, transfer paths and live assembly checks. Mounted supply is drawn from compatible rounds on that machine. The order of shortcuts belongs to the pilot session.
- [Otis and equipment](otis.md) records camera and collision tests, mesh cost and remaining clipping. Offline geometry comparisons and headless frustum tests leave native lighting, motion and first-person presentation for operator review.
- The [spatial measurements](spatial.md) cover the real bearings. Existing cartridge IDs, links and attachments persist. The new bearing commands are optional on load. Removal behavior, remaining timed duration and grade travel with the gun. Hold mode releases with its input.
- `tests/fixtures/rd030b72/parent.b64` is gzip-compressed JSON in base64. It wraps an actual parent carrier save captured after installing, refilling, removing, stowing and reversing. The wrapper records the three lookup IDs and recovered serial. The legacy test restores it, checks the bolted arm, all three original links, loaded UD-1 and rack, then draws, changes grade and mode, saves equipped and restores again.
- The custom test assembles ordinary parts with a 166° cartridge, shorter spine, rear socket and a different loose gun angle. It stages Otis at the controller, dispatches the menu command and issues mouse and key events through pickup, installation, recovery, stow, chase draw and drop. No joint jogging or pose corrections during operation. This is scripted assembly and input, not native construction by hand.
- The separate Mantis ownership test spreads the converging jaws using a manual shoulder jog and stages a block and gun. It calls the equipment dispatcher directly to isolate free-arm choice, queued commands, selection and release. Hall M and the rear-socket workflow exercise ordinary E without that setup.

Run the complete checks with `GODOT_BIN=/absolute/path/to/Godot_4.8 bash tests/validate.sh` from the repository. The ten B.7.2 tests run after the earlier suites.
