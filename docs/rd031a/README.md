# RD-031A · Facility Builder V1

A Stage 01 development tool for Linux. The base is [#58](https://github.com/TAM-Hiding/requisition-denied/pull/58) at `624febc3f37995b180ce893d1bda4bac53da5cdf`. Neither branch is approved for merge. See the draft PR and the packaged revision file for the exact candidate commit and verification run.

## First trial

From the extracted Linux package run `bash Play.bash`. From an imported source checkout with the official Godot 4.8 stable 6b1d9928d binary installed, run `bash packaging/linux/builder`. Repeat that same command after closing. Both launchers use the same reusable, isolated Builder profile under the current user's XDG data home. The ordinary installation and #58 playtest profiles are separate. The launcher prints the design folder and seeds Examples there without replacing a same-named file. Use a writable directory. The Linux utilities Bash, coreutils, findutils and flock are required.

- Click **Example**, select the floor start, and press **F6**. Use **E** at the freight door. Try the steel on the medium table, the store locker, the stair, the pack and OP/01. Then **F6** returns to the same edit. **Ctrl+Shift+S** saves a design.
- In Play use **F7** to save a test. After restarting choose **File → Open test design** and **F8**. For the backup choose **Open previous test design** and **F9**. Commit or cancel a pending preview first. Test state does not travel with an exported department.
- Add **--menu** for the ordinary game menu in this profile, or **--hall-layout** for the existing development Hall layout option. With your own profile and launch configuration, the raw game switch is `-- --facility-builder`.
- For a guided demonstration run `bash Play.bash --walkthrough` and press **Space** at each stop. Use **--replay** for automatic advance. These run Godot's input fixture in a new disposable profile. Do not move the pointer over controls or send unrelated input during playback. Use **--check** for a brief headless startup.

Read the [field guide](controls.md) for measured construction, equipment setup, snapping, the two template copies and the exact replay procedure. See [architecture](geometry.md), [checkpoint mechanics](checkpoints.md) and [independent review](review.md) for the corresponding tests and limits.

## What to share

Use **File → Export**, choose a new filename ending in `.rdplan`, and send that single file to another user of this revision. They can open it in a fresh profile, use Save As, edit and Play. For a reusable part select a room or a group of fittings and save a template. The recipient uses **Insert template**, places the preview and pairs each exposed port to its neighbour. Template instances become independent local records. There are no file references back to the original.

| File in Examples | Purpose |
| --- | --- |
| Returns-Repair.rdplan | 12 × 9 × 6 m receiving shop, 6 × 6 m store, freight door, duct, stair, inspection landing, two starts, table and equipment |
| Stores-Module.rdplan | Reusable store with a west-facing unpaired freight port. Insert and connect before Play. |
| Returns-Extended.rdplan | Five connected spaces with two independently fitted copies on a south service walk. A loaded carrier has a 200 mm width deficit at the service entrance. |
| Annex-314.rdplan | East inspection bay, +3 m service gallery and opposed exchanges |
| Annex-815.rdplan | West inspection bay, +3 m gallery and an end exchange instead of one side branch |

The editor walkthrough demonstrates a second five-space construction using an east corridor. Both configurations use the ordinary room and port records. The standalone examples can be regenerated in a new directory with the developer fixture `tests/fixtures/rd031a/examples.gd` and an absolute `RD031A_OUTPUT` environment variable. A freshly copied module has deliberately fresh IDs. The two seeded plans have repeatable IDs.

## Design and runtime decisions

`rd-department` version 1, catalog 1 is UTF-8 JSON. A document has its own ID and display name, with arrays of floors, rooms, links and items. Optional type distinguishes a template or assembly. Dimensions are metres, angles radians, Y up. Each room's translation uses its named floor once. Local fittings use a bottom centre, with an optional pitch and roll for physical articles. Shape recipes, Wh, latch targets, lamp energy, clearances, leaf travel and initial opening state are ordinary data. IDs are independent of names. The file reader checks structure, finite numbers, catalog references, links, occupied ports and accepted equipment before replacing the document. Limits are 4 MiB, 32 floors, 96 rooms, 384 links and 2,000 items. Performance at these upper bounds is unmeasured.

The edit preview owns a SubViewport and schematic equipment. Cursor motion updates guides. A completed gesture produces a candidate with fresh geometry and snaps. Accept records one undo snapshot and writes the recovery copy. A deliberate save uses a separate destination, a staged readback and on Linux a locked publication with one backup generation. The editor keeps up to 80 undo steps. Open a backup by copying it to a fresh .rdplan filename. Saving an unfinished port is supported. The review list distinguishes advice from blocking geometry, and Play checks the actual capsule plus five support rays on the selected floor.

Play builds just the authored spaces and one service registry. A transform-only Hall datum supports the existing placement workspace. It does not load a Hall scene. The root current scene becomes the test world so ordinary equipment operations see the right owner. Editor input is disabled until failed staging or return completes. Location uses the surveyed room volumes and then the two halves of each traversable threshold. Aurora can follow open ports or wait for a route. The local steering system can still be obstructed by clutter. The saved door positions are applied before the first physics tick, so a stationary actor in the opening can resume without being pushed aside.

A revision is the SHA-256 digest of normalized, sorted JSON. A test includes an immutable snapshot and the matching mutable graph. The current design remains separate if a revision mismatches. Returning from Play releases remote control, active interactions and pending actions and destroys the world before reactivating the editor. There is one current test plus one previous generation per profile.

Generator 1 builds an editable, finite annex. It uses the same face matching, clearance checks, floor survey and room records, with a repeated pod, 90° rotation, a fixed stair and a checked spawn. It tries up to eight arrangements, returning the failed join if none fit. Changing the seed field does not run generation. The loaded carrier is an approximate 1.95 × 2.30 m envelope, so a 1.80 m gallery opening warns of a 150 mm deficit. The broadside stock profile is a reference 1.25 m piece. These are sectional checks. A swept load or a cluttered route still needs physical testing.

## Verification and limits

The original 287 registrations keep their order and flags. Nine appended registrations cover documents, architecture, two editor processes, repeated lifetimes, two checkpoint processes, seeded walking and carrying. A local subset can be run without accessing any normal save.

```bash
bash tests/validate.sh --only rd031a/design --only rd031a/geometry \
  --only rd031a/editor.restore --only rd031a/lifecycle \
  --only rd031a/checkpoint.restore --only rd031a/generation --only rd031a/carry
```

Use `bash tests/validate.sh` for a fresh full run. See [runner conventions](../rd030x/validation.md). The delivered ledger distinguishes the pinned full gates from diagnostic runs, reports visible and captured warnings, and includes timing rows. Timings are wall-clock CPU costs with fixed 60 Hz simulation and a headless renderer. The editor and gameplay frame samples each span 90 frames. The last four lifetime cycles include the extra CRT. Snapshots immediately after rebuilding can include queued nodes. Compare settled counts after tree deletion. These measurements do not estimate native rendering speed.

Native operator review is open for typography, camera and snapping feel, manual aiming, hand carrying, probe flight, the external file chooser, focus changes, long editing sessions and frame pacing. Complex construction remains orthogonal within a module. Large previews rebuild the current design. A narrow route or advisory should be tested with the intended load. The existing Hall remains available for the separate unaccepted RD-030B.8, B.9 and C/D/E work, including stock performance, Sprint seam falls, prolonged release and braking diagnostics. No mechanical limits change here.

RD-031B retains full sector generation and authored fixed-room integration, including the future awakening room. Reset behavior, streaming, ventilation inhabitants, functional infrastructure, campaign content, exterior art, global migration and renderer choice remain open. The practice department establishes no story facts.
