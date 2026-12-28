# Shutdown warning investigation

These are counts of visible exit messages, distinct from the number of objects Godot reports in those messages. Original jobs did not run with `--verbose`. [Per-launch comparison](shutdown.csv) uses blanks for absent commands and zero for a visible banner without an ObjectDB warning.

| Actions evidence | Visible launches | Warnings | Instances in warnings |
|---|---:|---:|---:|
| [#53](https://github.com/TAM-Hiding/requisition-denied/actions/runs/50710283700) | 225 | 60 | 759 |
| [#54](https://github.com/TAM-Hiding/requisition-denied/actions/runs/50753000975) on the same 225 positions | 225 | 69 | 913 |
| #54 additions only | 17 | 6 | 56 |
| #54 total | 242 | 75 | 969 |

The wrappers differ by 17 appended checks. We split the raw logs at engine banners, matched direct calls in order, expanded the printed legacy perception, memory and pendant children, and checked the count and fixture landmarks. Helpers also launch processes whose output was captured privately. The table does not infer clean exits for hidden children. Shared positions went from 26.7% to 30.7%. Only 21 warned in both runs, 39 lost a warning, 48 gained one and 117 were quiet in both. The same positions can have code changes between revisions. This is weak evidence for attributing a rate change to Sprint.

## Reproducing a concrete lifetime issue

In an early verbose set of six runs each of Facility, equipment poses and the B.7.4 Hall, #53 had no exit warnings. On #54 the second equipment run passed its 38 checks, then reported 14 instances. All 14 were reference-count-one `AudioStreamPlaybackWAV` and `AudioStreamWAV` objects in seven pairs, with orphan bus names. No retained scene node, timer, physics constraint or script was named in this warning. The engine's generic unparented-node hint does not identify a cause.

[FacilitySound](../../scripts/audio/facility_sound.gd) slices WAVs, retains clips per mixer, creates 3D players with a weak gameplay source and starts ambient loops plus transient cues. The test had queued the scene for deletion and awaited a single process signal. An audio mix can still own playback after that signal, particularly with a fixed simulation clock. A one-voice [control](../../tests/fixtures/rd030x/audio_exit.gd) duplicated the actual vent WAV, started an AudioStreamPlayer3D, waited five physics ticks and logged the stream and playback IDs. With immediate teardown the same two IDs appeared in verbose diagnostics (compare signed ID modulo 2⁶⁴). Releasing the scene with a bounded wait on weak playback references instead gave the following results.

| Isolated game checkout + identical test-only probe | One signal then quit | Observe release then quit |
|---|---:|---:|
| #53 `08e93c3` | 31 warnings / 32 | 0 / 32 |
| #54 `15a4c98` | 30 / 32 | 0 / 32 |

Run in an imported B worktree with disposable XDG roots. For either parent copy only the two test scripts into the same test path in a fresh temporary checkout. Use the following commands alternately, saving stdout and stderr separately for each repetition. The early case is intentionally diagnostic and stays out of the normal gate.

```bash
probe=tests/fixtures/rd030x/audio_exit.gd
godot --verbose --headless --fixed-fps 60 --path . --script "$probe" -- --early
godot --verbose --headless --fixed-fps 60 --path . --script "$probe" -- --drained
```

The [teardown helper](../../tests/fixtures/rd030x/retire.gd) observes only playbacks on the completed fixture's own 3D players, queues that scene as before, yields and waits until the scene and observed references disappear. A 1.5 s real-time limit emits an error on retention. Tests still see every engine diagnostic. There is no blanket node cleanup or mixer change. The six narrow call sites are Facility, equipment poses, B.3 field release, B.7.3 bay (also the service pedestal), B.7.4 Hall and Sprint pedestal. None of their inputs or physical assertions changed. The new room probe uses the same teardown. The [lifetime stress](lifecycle.md) independently measures clip release across full reloads.

The evidence archive includes paired six-repeat logs in `verbose/54` and `verbose/B`. Use the fixture's existing arguments, with the two long cases set to `bay.gd -- 23` and `sprint_pedestal.gd -- 0`. Across those 36 runs on each side, #54 emitted one warning (equipment poses, 14 audio instances) and the patched fixtures emitted zero. Observed release times including scene teardown ranged from 92 to 508 ms under load. The comparison is small and load-sensitive. The control is stronger evidence for the specific cause. These development trials use the baseline runtime plus the indicated fixture changes. Final gate counts belong to the tested head in the PR and delivery dashboard.

## What remains unknown

A playback can be gone before it can be sampled. Other fixtures use different shutdown orders. Multiple players can share a stream. Neither an even count nor the same prior script proves that a particular untyped warning was audio. The odd counts including 15 on B.3 release cannot be assigned by arithmetic. Do not subtract inferred audio pairs, suppress warnings or treat a stable short run as proof of leak freedom. For any remaining warning replay its printed arguments with `--verbose` in a disposable checkout, keeping the cold producer, input flags, user profile and import method. Compare IDs, resource paths, owner weak references and post-unload trend before changing another fixture or involving the production owner. Keep script errors, missing resources, denied publication and crashes separate.
