# Facility Builder · field guide

Choose **Facility Builder** from the development menu. In a prepared source checkout running Godot 4.8 stable, append `-- --facility-builder` to the game launch to go straight to Blank. **Example** opens Returns & Repair. Select **Receiving · floor** on the left and press **F6** for a quick trial. Face the freight doorway from within 2.2 m and use **E** when prompted. Clear the threshold before closing. **F6** returns to the design.

## From Blank to a measured trial

1. Choose **Blank**. Press **D** and drag across the plan. In the Inspector type centre X and Z of 0, clear W `12000 mm`, D `9 m` and H `6`. Name the room Receiving shop. **Enter** in a field previews all fields. A second **Enter** accepts. **Esc** leaves a focused field, then cancels a pending preview. The outer dimensions include walls and slabs.
2. Select the room, scroll to **Wall** and choose E (+X), offset 0, W 6, D 6, **Attach with freight door**. Click **Attach room**, name the new room Parts store and accept. Its centre is X 9.2 m. One 200 mm wall owns the 2.4 × 3 m opening.
3. Select **Door** under Receiving shop. Try offset `2800 mm`, clear W `3400 mm`. The invalid preview shows the shortage and disables Accept. Correct it to offset `350 mm`, W `1.8 m` and leaf travel `940 mm`. Accept. The approximate loaded carrier needs 150 mm more width. Undo, redo, then undo to restore the original door. On the shop use **Move wall** with E and +100 mm. The two clear widths become 12.1 and 5.9 m. Undo once to restore both.
4. Find **Material Storage Rack** and Shift-click near shop X 4.55, Z 0. **Review** cycles notices and frames the affected parts. Here about 810 mm remains in the approach. Drag the rack clear to X 2.55, Z 2.4. Cancel to remove this trial rack.
5. To add the ventilation route, select the shop's E face, offset 0, **Vent**, **Add opening**. Set W and H to 1.2, sill 3.65. This clears the door. Place the three duct parts listed below. For a quick first walk, place an **Otis start** on clear floor and press **F6**. Use **Play here** to test a supported point at the current Base Y.
6. Return with **F6** and use **Ctrl+Shift+S** to save a new file. Reopen with **File → Recent department** after restarting the same profile. The title dot indicates changes. **File → Recover working copy** opens the latest autosave as an independent draft. Every accepted edit, undo and redo updates it.

### Rebuilding the inspection area

Choose a part at left, then click inside its room. The Inspector takes room-local coordinates in metres. X, Y, Z below describe the base centre. Dimensions are width, height, depth in local axes. Yaw is in degrees. Hold **Shift** for free placement before typing exact values. For matched duct placement, use **R** to face the connector toward the vent and **Tab** to cycle to its mouth.

| Part | Room | X, Y, Z | W × H × D | Yaw |
|---|---|---|---|---|
| Straight duct | Shop | 4.9, 3.65, 0 | 1.2 × 1.2 × 2.2 | 90 |
| Elbow | Store | −2.4, 3.65, 0 | 1.2 × 1.2 × 1.2 | 90 |
| Straight duct | Store | −2.4, 3.65, −1.35 | 1.2 × 1.2 × 1.5 | 0 |
| Landing | Shop | −4.35, 2.8, 3 | 3 × 0.2 × 3 | 0 |
| Stair ascending +Z | Shop | −4.35, 0, −0.75 | 1.5 × 3 × 4.5 | 0 |
| Column | Shop | −5.68, 0, 1.66 | 0.22 × 2.8 × 0.22 | 0 |
| Guardrail | Shop | −2.92, 3, 3 | 2.96 × 1.1 × 0.08 | 90 |
| Two short guards | Shop | −5.48 and −3.22, 3, 1.56 | 0.65 × 1.1 × 0.08 | 0 |
| Lower and upper starts | Shop | −4.25, 0 and 3, 2.95 | Default | −90 |

In **Example**, inspect the work lights, the medium fabrication table at X 0, Z −2.65 and the loose hardware at Y 0.925. Select stock by recipe. The receiver and pack use matching 02 variants. The pack starts loose at 542.5 Wh. Choose its **Mount** to start latched. The locker opens toward local −Z in the store. Try taking the long tube to the rack, fastening the two plates with the loaded Uni-Bolt and piloting OP/01 through the vent above the freight opening. Use the contents list to select a start under the landing.

## Editing controls

| Action | Control |
|---|---|
| Plan, orbit, front, side | 1, 2, 3, 4 |
| Pan, zoom, orbit | Drag middle, wheel, drag right in Select |
| Fly | Hold right in Orbit with WASD, Q down, E up, Shift faster |
| Frame selection or all | F or Shift+F |
| Levels | Choose at left, + adds a level. **Floor** edits elevation. **Isolate floor** and **Show roof** change visibility. |
| Select, draw, measure | Q, D, M. Measure two points to see distance and axis differences in mm. |
| Constrain, bypass, cycle | X, Y or Z toggles a lock. Drag vertically for Y. Shift bypasses snapping. Tab cycles nearby targets. |
| Rotate or nudge | R or Shift+R uses Angle. Arrows and Page Up/Down nudge by Grid, Shift nudges by 10 mm. A valid nudge commits immediately. |
| Select several or one grouped part | Ctrl+click or Alt+click. Ctrl+A selects fittings on this level. |
| Group or split, duplicate, remove | Ctrl+G, Ctrl+D, Delete. For repeated fittings use **Preview linear array** and enter extra count, world axis and spacing. |
| Undo, redo | Ctrl+Z, Ctrl+Shift+Z. Undo during preview cancels it. |
| Open, Save, Save As | Ctrl+O, Ctrl+S, Ctrl+Shift+S. Choose a fresh name for exports and copies. |
| Play or Return, Save Test, Continue Test | F6, F7 while playing, F8 in Edit. F9 resumes the previous checkpoint. |
| Help | F1. Text fields and dialogs take priority over shortcuts. |

**F6 discards unsaved simulation changes on return.** For a saved test on another revision, save your draft, choose **File → Open test design** and press **F8**. Pair **Open previous test design** with **F9**. Test state stays in the private Builder profile.

## Five spaces and sharing

From **Example**, select Parts store and **Save as template**. Attach an east room with freight door, width 3 and depth 12.4. Name it Service corridor. Use **Insert template** twice, entering each copy's centre before accepting. Both use X 18.6. Set Z to −3.1 and +3.1 respectively. Under each new store select the west door and vent in turn. Use **Pair to adjacent room** and accept each pairing. Raise the first copy's clear height to 6.2 m and verify its sibling stays at 6 m.

**Export** writes the whole editable department to a fresh `.rdplan`. Send just that file and have the recipient **Open** it in the same build. Check **Review** first. Unpaired access ports may be saved for repair and block Play. Profile warnings such as narrow freight access can be intentional.

For an independent five-space exercise, enter seed **314** or **815** and press **Generate**. Inspect the replacement and accept or cancel it. The entire replacement is one undo step. Changing the seed field alone leaves the current plan intact.

## Reproduce the UI walkthrough

The recorded checks used headless Godot. No desktop frames or human playability assessment were available here. The replay drives viewport mouse and keyboard events. It supplies text, option choices, catalogue and contents signals, and file-dialog destinations programmatically. It builds the pair from Blank with the example as a list of fittings and dimensions. It also starts a real private Play session and returns. The later room-copy exercise starts from Example.

For a prepared source checkout, run the following in the same shell with the pinned Godot 4.8 binary available as `godot`. The temporary profile keeps this replay's saves, recovery copy and Recent entry separate from your work.

```bash
replay_profile="$(mktemp -d)"
export XDG_DATA_HOME="$replay_profile/data" XDG_CONFIG_HOME="$replay_profile/config" XDG_CACHE_HOME="$replay_profile/cache"
godot --path . --script tests/fixtures/rd031a/editor.gd -- --snapshots --step
godot --path . --script tests/fixtures/rd031a/editor.gd -- --restore
```

**Space** advances at each stop. The sequence shows Blank, corrected door, rack shortfall, clear approach, plan, perspective, Otis, return, seeded annex and the five-space template export. The first command writes PNGs in `user://builder/walkthrough` and prints the absolute location. The second cold-opens the saved pair, changes the store depth and plays again. On a displayless host use `--headless` before `--path`. The graphical options are skipped there.
