# Independent Linux world restart verification

Godot 4.7.2 (official Linux build `ed1daf0bf`) ran with Jolt on a real X11 display using Mesa llvmpipe and the compatibility renderer. The game ran in separate processes. The test installed the repository's Linux desktop entry into a private XDG profile, then opened that entry with GIO. The shell and desktop launchers resolved the same world checkpoint in Godot's application data directory.

The driver constructed the fixture with live game objects. It used normal physics steps for assembly and lifting, entered the administrative CRT through its reach and visibility checks, and sent mouse events to the Checkpoint tab, Save button and main-menu buttons. Detail screenshots use a temporary observation camera. This was a scripted graphical playtest.

## Cold launches

| Process | Action | Observation |
| --- | --- | --- |
| Shell | Start a fresh Hall, build the fixture, use the CRT, quit | Save confirmation displayed the room, timestamp, counts, duration and resolved path. |
| Installed desktop entry | Click Continue, inspect the Facility, add hotkey 9, save at the CRT, quit | Original ownership, damage, equipment and rigging returned. |
| Shell | Click Continue again | The second save included the desktop session's additional hotkey. |
| Shell | Start Engineering Test Hall | The belt started on the bench. The existing checkpoint retained the exact same SHA-256 digest. |
| Shell | Open the menu with the latest file deliberately truncated | Continue was disabled. Clicking Recover Previous World opened the earlier complete revision without hotkey 9. |
| Shell | Load the repository's v2 legacy equipment fixture with world saves removed from the test profile | Import restored the belt and bindings in a fresh Facility. A CRT world save succeeded and the original legacy file remained byte-identical. |

The six graphical processes passed 129 checks. The run used distinct process IDs and restored both published revisions.

## Fixture observations

All 56 live item identities matched across restarts. The locker held a detached hammer pouch on the upper shelf and a three-item toolbox. The left leaf remained open and the right leaf remained closed. The toolbox weighed 2.03 kg and retained its deliberately rotated shim, inspection gauge and fittings. The integrated thigh socket retained its original tool. The marked wrench remained in Otis’s active hand and retained its original return holster and the custom belt binding.

The supply delivered seven pieces of stock, including a 20-foot flat bar, 20-foot round bar, 30-foot wide-flange beam and 5-tonne casting. The physical Uni-Bolt joined a rod and plate. The crane remained attached to the assembly and supported its weight. The load's saved height was 1.778 m. Across cold restarts, the initial height differed by at most 1.0 mm. Over the next two simulation seconds, the largest measured excursion was 0.074 m and peak speed was 0.112 m/s. The generator retained its partly straightened panel, broken head and mount-side stud. Aurora retained her independent waiting assignment while Otis resumed at the terminal in the Systems Test Chamber.

| Fixture | Before shutdown | After desktop Continue |
| --- | --- | --- |
| Locker, shelf pouch and toolbox | ![Locker before saving](locker-before.webp) | ![Locker after Continue](locker-after.webp) |
| Bent generator cover and broken fastener | ![Panel before saving](generator-before.webp) | ![Panel after Continue](generator-after.webp) |
| Suspended Uni-Bolt assembly | ![Suspended assembly before saving](rig-before.webp) | ![Suspended assembly after Continue](rig-after.webp) |

[Terminal save confirmation](terminal-saved.webp) · [Desktop Continue menu](continue-menu.webp) · [Corrupt primary with recovery available](backup-menu.webp)

## Reliability and independent review

- A staged save initially failed its own integrity check because the writer and reader serialized floating-point values more than once. The fixed reader verifies the exact stored payload bytes. Cold restores and candidate checks passed.
- A contradictory container mass could pass menu validation and fail later during restoration. Candidate validation now checks the container tare and ownership graph. The test re-signed an inconsistent world and confirmed rejection.
- Fifteen candidate checks exercised unsupported versions and definitions, missing owners, duplicate serials and removed identities, conflicting equipment ownership, invalid transforms, missing Aurora, stale mass, and an edited payload. Rejected publication preserved both existing generations. A truncated primary left its backup readable.
- Across three runs, four Godot processes started saves behind a common barrier each time. Each run had one successful writer and three explicit denials. An external lock preserved the exact bytes of both generations. The test also terminated a writer after validating its staged file and before publication. The existing world and backup survived and the next process could publish a new save.

The interruption test covers application termination on the local Linux filesystem. Abrupt machine power loss and the operator's own GPU, desktop session and mounted filesystem remain manual acceptance cases.

## Reproduction

From the repository root, open a Linux graphical session with Godot 4.7.2 and GIO installed. The graphical script takes a fresh evidence directory and isolates its test saves, desktop installation and settings.

```sh
bash tests/validate_world_restart_linux.sh /tmp/rd019-world-evidence
bash tests/validate_world_publication_linux.sh
godot --headless --fixed-fps 60 --path . --script tests/validate_world_candidates.gd
```
