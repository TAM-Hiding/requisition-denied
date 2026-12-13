# RD-021 · Mechanical reliability and world recovery

## Desktop acceptance

Update an existing checkout and launch the game.

```sh
git fetch origin
git switch feature/rd-021-mechanical-reliability
git pull --ff-only
packaging/linux/launch
```

| Operation | What to check |
| --- | --- |
| Wear the loaded belt, rearrange a pouch, draw and return a tool, and move around. Hit the crane endstops hard enough to damage a drive. Build and suspend a bolted assembly. | Save at the administrative CRT, close the game and select **Continue saved world**. Look for the same belt layout and tools, assembly, strap, faulty parts and journal entries. Repair the crane, damage it again, then repeat. [Root causes](persistence-integrity.md) · [Cold-restart evidence and replay seeds](review/gameplay-persistence.md) |
| Enable development recovery in **Settings → Development**. Keep operating after a deliberate manual save. | The main menu shows the recovery's room and time. Select recovery to resume that session. Continue still opens the deliberate manual save. [Recovery instructions and performance](recovery.md) · [Menu capture](recovery-menu.webp) |
| Place a tube on a table, roll it, then place angle iron across a W12 flange. Slide, rotate, release, re-grab and bolt the pieces together. | Watch the contact line, open bore and corner as you release the piece. A structural anchor still prevents lifting until removed. [Contact measurements and solver cost](fabrication.md) |
| Stand at the center of a suspended beam, hoist it, then move toward an end. Jump during hoisting and land. | The occupied beam should climb with the drum and tilt under an off-center load. Test the same sequence with a bolted plate. [Hoist traces and side-by-side clip](occupied-hoist-and-endstops.md) |
| Use a general belt pouch with enough room for the crane pendant. Bind the pouch to a number, draw the pendant and press **V** to connect. While the trolley is moving, press the same number. | The pendant returns to its pouch, crane input releases and the drive brakes. The number draws the same physical pendant again. Detached pouches can be carried and searched without entering the active-tool slot. [Pendant and clip instructions](pendant-and-extractor.md) |
| Inspect the web, flanges, cut ends and two identical pieces of stock in each lighting preset. Pass through the personnel doorway from a shallow angle. | Oxidation differs between pieces and stays attached when moved or restored. The lintel and jambs remain readable as the camera moves. [Matched stock and doorway evidence](stock-and-doorways.md) |
| Visit the mezzanine fan. Try its housing and stopped rotor, start it, then compare contact at running speed and during coast-down. Jog the crane gently into an endstop, then compare a hard arrival. | The fan has solid stationary parts and bounded speed-dependent contact. A hard crane impact produces local sound and a short screen vibration. Use **Settings → Visuals** to reduce the vibration or set it to zero. [Rotor contact evidence](pendant-and-extractor.md) · [Endstop recording](visuals/endstop.mp4) |

## Integration

The base of this draft is **RD-020A at 2bce1dc**, the head of draft PR #25. The independently rerun Godot 4.7.2 baseline passed **3,593 checks in 57 suites** plus the pre-overhaul save restart checks. The RD-019 reference save and a new RD-020A format-v1 fixture are retained in the test suite.

| Existing draft | Base at review | Integration dependency |
| --- | --- | --- |
| #20 moving platforms | main | Included in the RD-019 integration baseline. |
| #21 equipment | main | Parent of #22. |
| #22 industrial maintenance | #21 branch | Parent of #23. |
| #23 Aurora | #22 branch | Included with #20 at integration commit c46633f. |
| #24 world persistence | integration/rd-019-baseline | Parent of #25. |
| #25 visual overhaul and operating plant | #24 branch | Direct parent of RD-021. |

All six were open drafts at baseline review. The ancestry includes both the moving-platform and Aurora tips. When the stack is integrated, retain the combined RD-019 baseline and rerun the current save and physics suites after any retarget or squash. A straight merge of #24 into its present target would update an integration branch. It would still need integration into main.

The world format remains v1. The work uses the existing Linux launcher and Godot settings, save publication, fastening and crane systems. Additional chassis, dialogue synthesis, missions, combat, networked play and broad solver or lighting changes remain outside RD-021.

## Verification and remaining limits

Independent gameplay review recorded 4,467 assertions across seeds 2107, 2111 and 2137 in nine application processes. A separate 13-check fixture saved an occupied beam and a bolted assembly while the drum was moving. The historical RD-019 and RD-020A fixtures remain available for replay. The rejected-save test checked the SHA-256 of both manual generations. It cannot recover a structure that was never successfully saved in an earlier build.

The independent code review found an additional disk-only failure with the generator cover removed. Correcting numeric enum comparisons made that state reloadable while still rejecting an impossible bend configuration. The 60-check persistence suite covers both malformed and legitimate files. The 25-check recovery suite covers selecting the autosave and verifies that a stale writer cannot replace a competing generation.

Rolling and contact costs depend on how many bodies are awake. The assembly trace also records a brief deceleration during an off-center descent. Headless runs can emit the pre-existing Godot WAV reference warning at immediate process exit. Render-frame teardown of the graphical recovery fixture was verified separately on the original and revised builds. Desktop acceptance should include a representative fabrication from the operator's own shop, especially when judging the beam response, screen vibration and steel readability.
