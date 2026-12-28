# Facility lifetime, input and recovery

**Integration update** — [Combined playtest](combined.md) supersedes the original storage-cell, interrupted pilot and OP/01 findings below. Other limitations remain open.

At #54 (`15a4c982340db0a19b06f75b69a952c062957206`), six cycles in one process passed **822 checks**. Each cycle rebuilt five usable Facilities and rejected a sixth at restore. All measured scene owners were released. The interrupted-pilot input and exit-time recovery diagnostics below need shared code changes before connected-stage play.

## Reproduce

Use a separate imported worktree with Godot 4.8 stable `6b1d9928d`. The [fixture](../../tests/fixtures/rd030x/lifecycle.gd) gives its menu a random checkpoint, uses the production publisher and keeps failed input in the temporary profile. Never pass it an original checkpoint. One cycle is a smoke test. Six repeats measure reuse and growth.

```bash
(
  set -euo pipefail
  profile=$(mktemp -d)
  echo "Retain on failure for diagnosis   $profile"
  export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config"
  export XDG_CACHE_HOME="$profile/cache" XDG_STATE_HOME="$profile/state"
  engine="${GODOT_BIN:-godot}"
  "$engine" --version
  "$engine" --headless --editor --path . --quit 2>&1 | tee "$profile/import.log"
  if grep -E 'SCRIPT ERROR:|ERROR:' "$profile/import.log"; then exit 1; fi
  python3 tests/fixtures/rd030x/assets.py
  "$engine" --verbose --headless --fixed-fps 60 --path . \
    --script tests/fixtures/rd030x/lifecycle.gd -- 6 2>&1 | tee "$profile/lifecycle.log"
  if grep -E 'SCRIPT ERROR:|ERROR:' "$profile/lifecycle.log"; then exit 1; fi
)
```

The script double-presses each real menu button, checks a single ready world and waits 12 physics ticks before interaction. A new menu replaces each unloaded world in this harness. There is no new in-game transition command. Each cycle exercises these paths.

1. New Game in RD-001. Position Otis at the administrative CRT with normal visibility and reach checks. Open and close inventory and terminal three times. Interrupt the camera tween and check camera, HUD and input. Read one message and save.
2. Start the Hall fresh. Verify that both the manual checkpoint and the new session's unread count survived. Order a real Sprint via Hall jig 14. Enter and exit piloting three times and save. Compare the previous generation byte for byte.
3. Make a separate, checksummed copy with the first layout record 1,000 m off-axis. The file passes domain validation. The candidate world rejects the physical footprint. Verify that the original menu and diagnostic survive. Retry Continue on that same menu, resolve the original Sprint controller, repeat three pilot sessions and interrupt a fourth at unload.
4. Recover the previous world. Check message state, absence of the later Sprint and preservation of the recovered backup on re-save. Start the development recovery writer directly, unload and verify a newly published generation. Open **Recover development autosave** and verify the restored message and unchanged backup.

## Measurements

The baseline used Jolt at 60 Hz and headless Dummy rendering and audio, under concurrent CPU load. Each `LIFETIME` line is a JSON observation. The cycle spans include menu creation, checks, publication and teardown. Entry spans run from button dispatch to observing `world_ready`. The six cycles advanced 684 ticks in total. This accelerated test clock can run slower than real time under load. Timings are diagnostic, unsuitable for native GPU or frame-rate claims.

| Wall time, ms | Min | Median | Max |
|---|---:|---:|---:|
| New Game | 1,602 | 1,822 | 2,008 |
| Engineering Test Hall | 1,479 | 1,628 | 2,194 |
| Failed placement restore | 1,474 | 1,651 | 2,055 |
| Continue saved world | 1,684 | 1,893 | 2,471 |
| Recover previous world | 1,210 | 1,872 | 2,279 |
| Recover development autosave | 1,378 | 1,776 | 2,436 |
| Three inventory and CRT pairs | 97 | 144 | 251 |
| Three pilot sessions | 106 | 130 | 286 |
| Unload through final WAV observation | 184 | 281 | 531 |
| Complete cycle | 13,750 | 14,715 | 16,278 |

| At cycle end | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---:|---:|---:|---:|---:|---:|
| Godot static bytes | 197,122,776 | 197,126,716 | 197,128,996 | 197,130,556 | 197,132,724 | 197,135,100 |
| Objects | 2,346 | 2,346 | 2,346 | 2,346 | 2,346 | 2,346 |
| Resources | 299 | 299 | 299 | 299 | 299 | 299 |
| Nodes including root | 1 | 1 | 1 | 1 | 1 | 1 |
| Orphans, tweens, mounts, machine components | 0 | 0 | 0 | 0 | 0 | 0 |

Initial counters were 1,919 objects, 263 resources and 145,511,173 static bytes. The palette caches materials and maps, the schema keeps a recipe catalog, and the mixer creates six named buses once alongside Master. The cold-to-warm change includes this persistent state. The **12,324-byte rise** from cycle 1 to 6 remains unattributed. Static bytes measure Godot allocations, separate from process RSS. Longer runs are needed before concluding that growth stops. The headless 3D active-object monitor returned zero even with live mechanisms. Do not use it for body counts.

Weak references to the world, pilot, machine network, Otis, inventory, settings, recovery and terminal cleared on all 30 successful unloads. Mount and machine groups emptied. Terminal activation had a single subscription, and the one-shot restore callback disconnected. The live mixer's 174 sampled clips across those unloads yielded 103 still-referenced clips at the next process frame in 24 worlds. All had cleared by observation six on this run. Shorter real-time intervals can leave playback active even then. The test tracks weak references for up to 1.5 s and fails on retention. It never clears an engine cache, mutes a bus or frees an active gameplay node to make a measurement pass.

## Findings and integration boundaries

| Observation | Owner and action |
|---|---|
| Normal `OemOptics.finish()` released the synthetic forward action **36/36** times. Directly removing a piloted world left it pressed **6/6** times. The fixture records this observation and explicitly releases its synthetic press before continuing. This measures an interrupted transition, outside the usual player exit flow. | Shared pilot and transition code. Call `finish()` while HUD, camera, controls and vehicle drive still exist. Cancel only the departing owner's input and verify held-key release and focus loss on native hardware. Avoid indiscriminate action clearing after the next owner starts. |
| A separate experiment put two Facilities in distinct World3Ds using a SubViewport. The first scrap panel listed the second Facility's only OP/01. `ProbeRemote.start` accepted it directly. Physical ownership stayed with the second scene and its exit cleared the pilot. | Scope [discovery](../../scripts/scrap/scrap_panel.gd) and [acceptance](../../scripts/probe/probe_remote.gd) to session and permitted zone. Test simultaneous active and staging scenes. A valid weak reference establishes liveness only. [PrecisionPlacement.installation_candidate](../../scripts/player/precision_placement.gd) also scans all mounts without a world filter. Cross-world seating is a code risk awaiting reproduction. |
| Manual save and development recovery both diagnosed an unavailable temporary directory while running. On immediate unload, [WorldRecovery._exit_tree](../../scripts/persistence/world_recovery.gd) joined the writer and discarded its returned denial. Status stayed at “Writing recovery snapshot…” and neither file existed. The success-path unload did publish a usable snapshot every cycle. | Shared persistence code. Extract result handling from `_finish` for both joins. Preserve publication vs durability distinctions and emit exit diagnostics without scheduling another attempt. Keep manual saves and recovery on separate paths. Recheck contention, staged-writer termination, Windows replacement and unchanged generations. |
| [MachineNetwork.assembly](../../scripts/machines/machine_network.gd) returns a dictionary holding the pilot. A test that retained the dictionary kept the otherwise retired pilot alive. Retaining only the controller ID and node removed that reference. | Tooling and future session storage. Do not retain these snapshots across unload. Resolve stable IDs after restore. [WorldEntities.register_authored](../../scripts/persistence/world_entities.gd) preserves first registration. Verify uniqueness before admitting a new authored zone. Existing restore rejects duplicate live identities. |
| [Facility.install_approved_layout](../../scripts/world/facility.gd) emits an engine error on a bad layout but returns no issue to its caller. Fresh initialization can still mark the world ready. Missing catalog entries in [FacilitySound](../../scripts/audio/facility_sound.gd) can skip playback. | Shared startup code. Propagate installation failure before accepting a new world and preserve the menu diagnostic. Test an unavailable layout and a malformed catalog in disposable copies. The additive [asset check](../../tests/fixtures/rd030x/assets.py) catches missing import pairs, duplicate import UIDs, mismatched sources, empty targets, WAV/catalog disagreement and a missing seeded locker. Godot still tests actual decoding and placement. |

The original launcher reproduced a warm-cache miss after removing only the imported vent-bed sample in an isolated copy. The post-import check identified its source and exact missing target. It checks the current single-target PCM and texture sidecars in `data/` plus the icon. Revisit the target parser for any future multi-platform compression policy. It does not change source assets or rewrite metadata.

[MechanicalMount](../../scripts/mechanics/mechanical_mount.gd) cancels pending seating on exit. [CraneRigging](../../scripts/crane/crane_rigging.gd) detaches, [VehicleDrive](../../scripts/vehicles/vehicle_drive.gd) releases ballast and rotation overrides, and [AuroraCognition](../../scripts/aurora/aurora_cognition.gd) cancels pending local jobs. These are code observations. This run did not interrupt a live synthesis subprocess, a suspended custom rig or a multi-frame satchel dump. Keep them as separate integration cases. No production ownership, save format or mechanical thresholds changed here.

Raw evidence accompanies the delivery under `lifetime/`. Use `baseline.log` and `baseline.summary.json` for the counters and timings. The two standalone investigations include source next to their logs. The intentional missing-cache negative log records the expected failed check.
