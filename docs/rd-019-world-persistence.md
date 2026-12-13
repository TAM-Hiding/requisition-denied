# RD-019 · Saving the Facility

## Desktop acceptance

From your existing Linux checkout, run:

```sh
git fetch origin
git switch feature/rd-019-world-persistence
packaging/linux/install
packaging/linux/launch
```

1. Start in the Engineering Test Hall. Change a belt binding, put tools in the toolbox and leave a loaded pouch on a shelf. Open one locker leaf and close the other. Dispense stock, fasten two pieces and suspend the assembly. Damage the service panel and ask Aurora to wait.
2. At the administrative terminal, open **Checkpoint** and choose **Save Facility State**. Check the confirmation, location, UTC timestamp and object counts. The debug build also supports F3 followed by F6. Finish any active grab, placement, climb, storage transfer or layout edit before saving.
3. Quit completely. Open **Requisition Denied** from the desktop applications menu and choose **Continue saved world**. Check the pouch contents, belt binding, locker doors, fastener, suspended load, panel damage and Aurora’s station. Change the binding again, save, quit and use the shell launcher to repeat the check.
4. Try **New Game** or **Engineering Test Hall**. Each starts a fresh session. The previous checkpoint survives until you explicitly save. **Recover previous world** opens the backup when available. Saving after recovery keeps the recovered generation as the backup.
5. With an older equipment checkpoint and no valid primary world save, choose **Import legacy equipment**. This starts a fresh Hall with the old equipment. Save at the administrative terminal to create a full world checkpoint. The import leaves the old file intact.

The native Linux default directory is `~/.local/share/godot/app_userdata/Requisition Denied/`. Godot honors `XDG_DATA_HOME`. The terminal reports the resolved path on save and restore. The primary is `facility_world.json`, the previous valid generation is `facility_world.json.bak`, and legacy equipment uses `equipment_checkpoint.json`. The Hall layout editor retains its separate import/export workflow.

## Format and lifetime

Version 1 is UTF-8 JSON with a SHA-256 checksum over the exact bytes of the nested world payload. The payload includes the format name, version, UTC save time, current room and five sections. A checksum detects corruption. Domain validation additionally checks definitions, identity, ownership and physical references.

| Section | Persistent state |
| --- | --- |
| Entities | Authored objects and explicit removals, generated stock recipe and serial, poses and velocities, satchel and container contents and packing, belt rails and hotkeys, chassis and hand ownership, ammo identities and reserve rounds. |
| Environment | Hall layout and movable furniture, door angles and targets, Otis’s chassis values, posture, pitch and pose, Aurora’s station or goal, assigned or independent behavior, recent interests and cooldowns. |
| Machinery | Generator integrity and mount occupancy, service-cover deformation, bolt conditions and partial wrench work, battery fixture, ram stroke and force setting, load gate and sensor state. |
| Connections | Physical Uni-Bolt endpoints, local attachment points, failure state and solver roots, overhead-crane bridge and trolley position, hoist, hook, strap and service condition. |
| Administration | Inspections, requisitions, read messages, events, session elapsed time and CRT brightness. |

Save adapters use authored gameplay IDs, generated recipe/serial pairs, fixture-local physical references and layout record IDs. Keep these stable when replacing meshes, rigs or materials. Moving a fixed collision datum or changing a recipe, slot, authored manifest or attachment convention requires compatibility testing against existing worlds and may require a version migration. The reader rejects unsupported versions. Stable IDs alone cannot repair incompatible geometry.

The saver writes a private file beside the destination, reads it back, verifies its checksum and schema, then takes an exclusive platform lock. It checks the original generation again before rotating a valid primary to backup and atomically publishing the candidate. Overlapping writers receive contention feedback if another writer changes the generation. The terminal distinguishes an unsuccessful publication from a filesystem durability warning after publication.

Linux uses `flock` and the packaged publication helper. Windows uses Windows PowerShell 5.1 with `Add-Type`, an exclusive file handle, a SHA-256 generation check and same-directory write-through replacement via `MoveFileExW`. If unavailable, publication fails closed. Native Windows testing is pending. After importing with Godot 4.8 stable, point `GODOT_BIN` at its console executable and run `py tests/validate_world_publication.py` in the checkout. Also test ordinary startup, manual save, exit, Continue and backup recovery on a disposable profile with optional Aurora services off.

RD-027B reproduces the old physical fastener denial by repeatedly rebuilding a tilted stack next to a custom vehicle. Floating-point rotation drift survived in the head even after moving the assembly. A guarded projection at installation, follower release and compound snapshot limits drift to rigid frames. It requires determinant and per-axis deviations within 0.0001. Loaded data still faces the original strict transform checks. Save diagnostics report the serial, group, endpoints, rejected field, value and constraint. Keep the previous generation and collect the full `[world-save]` line if a denial recurs.

Continue reads into a new Facility. Layout and authored/generated bodies are resolved before mounts, ownership, fasteners and rigging become active. Actor positions are checked against the reconstructed scene. The restore sequence runs without an intervening physics step. A rejected candidate returns the player to the menu with its reason. Previous-save recovery is explicit.

## Restoration limits

Loose supported bodies retain motion. Otis starts at rest in the saved posture. Aurora stabilizes from rest and resumes her behavioral intent. A blocked actor position can fall back within the saved room, with a diagnostic. The structural ram resumes stopped at its saved stroke. Partial wrench effort and stress survive, while renewed input is required to turn again. Animations, input events, contact impulses, open UI panels and the exact phase of a physics solver step are transient. Unsupported physical bodies, definitions, ownership or constraints that cannot be reconstructed cause a denial. Door interpenetration must be cleared before saving.

## Playtest and development

[Before-and-after graphical evidence and independent restart review](rd019/restart-validation.md)

- Exercise shoulder selection and physical reach at the bench with C, try both shoulders with Shift+C, then hold MMB and walk while looking sideways. Check that release recenters smoothly and the reticle cannot reach through an obstruction. [Camera captures and material-contact measurements](rd019/camera-and-placement.md)
- Hold the wrench in the normal working view. Correct its drift with horizontal mouse movement or the keyboard. Release and resume halfway. Try fresh bends of different severity and sight along the seated cover after repair.
- Ask Aurora to follow, wait, then resume independent activity. Give her room to regain station after a bump. [Graphical contact sequence](rd019/aurora-contact.webp)
- Released hollow stock can settle into the table or slab. The bounded investigation measured up to 23.1 mm transient penetration on the round tube. Solid flat stock settled flush in these trials. Hand proportions, extra jump variants and Aurora’s lens remodel are deferred to the graphics pass. The requested lens has uniform soft sky-blue or green illumination, a subtle glow and no visible pupil.
- Run `bash tests/validate.sh` for the integrated suite. On a Linux graphical display run `bash tests/validate_world_restart_linux.sh /tmp/rd019-evidence` with a new output directory for isolated, cross-launch screenshots, process reports and recovery checks.

## Integration

The draft uses `integration/rd-019-baseline` at `c46633f`. Its parents are RD-018A (`22dd942`, including the equipment and industrial-maintenance branches) and moving-platform physics (`1ac79ff`). Both histories are present. The overlapping files `scripts/locomotion/contact_push.gd` and `scripts/locomotion/otis_locomotion.gd` use the tested moving-platform compatibility resolution. The integrated baseline passed 2,867 checks in 46 suites before RD-019.

At the baseline check, #20 (moving platforms), #21 (equipment), #22 (industrial maintenance) and #23 (Aurora and character refinement) were each open drafts. Preserve their individual operator acceptances. Land them in order #20 → #21 → #22 → #23, carrying forward the tested locomotion resolution. Verify moving-platform carry, suspended loads and character movement together on the resulting main. Rebase or retarget the RD-019 draft only after the dependencies are present and repeat the cold restart against that exact integration.
