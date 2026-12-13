# RD-027C · Godot 4.8 evaluation

**Adopted after native Linux playtesting.** See the [final handoff](handoff.md) for the current baseline and rollback procedure. The original evaluation recommended conditional adoption. The main reason to adopt is access to maintained engine tooling and future query optimizations. This experiment establishes no reliable rendering speedup. The comparison below preserves the pre-acceptance evidence.

## Provenance and controlled changes

- Base `integration/rd-027b-accepted` at `0c4699100f71dc5fe32e284c51eb1f3607beffd8` with parents `f9b1e3b` and `681189d`. Separate clean worktrees, imports, XDG profiles and official Linux x86-64 binaries. No operator data. Debian 13, Godot 4.7.2.stable.official.ed1daf0bf and 4.8.stable.official.6b1d9928d. [Official download](https://godotengine.org/download/archive/4.8-stable/) checked against the release SHA-512 manifest, digest pinned in CI.
- Both engines reported Jolt direct space and body state, 60 ticks/s, gravity 9.8, interpolation off, eight maximum physics steps per frame. All 67 enumerated physics settings matched. GL Compatibility stays selected. New streaming, contact shadows and multi-bounce AO settings were off. No change to collision geometry, artwork, schema or optional workers.
- The initial 4.8 import and main-menu launch succeeded. The project round-trip assertion failed until using the engine's multiline input serialization. After accounting for the version tag, the entire settings file matches after whitespace removal. The 33 rewritten texture sidecars add only new import defaults. Updated launcher, CI, documentation and version assertions. The existing configuration test passes 16/16.
- [Migration guide](https://docs.godotengine.org/en/4.8/tutorials/migrating/upgrading_to_godot_4.8.html) reviewed for removed APIs and changed defaults. No demonstrated GDScript, generated mesh, shader, audio or worker API break. The new built-in Alt+Enter shortcut needs native testing with the project's focus handling. No redundant fullscreen handler was added.

## What broke in Jolt

On an angle exactly flush against a flange, 4.7.2 returned no overlap. 4.8 returned an intersection for beam shape 0, but empty contact pairs and no resting contact. The previous safety check treated the disagreement as infinite penetration. The first 4.8 run failed 8/28 fabrication assertions including slide, in-plane turn, release and the subsequent fastening sequence. The wedged battery failed 2/28, withdrawing 0.620 m and refusing release versus 1.000 m on 4.7.2.

For zero-margin world queries, the fallback now requires a separating projection for **every** reported box pair using the server pose. It uses the existing 0.020 mm world contact tolerance. Zero tolerance was also tried and reproduced the eight failures from rounding. A manual arc requires the separating normal to be parallel to its spin axis. Saturated hit lists, unsupported shapes and ambiguous owners still fail closed. The Otis margin and all test thresholds are unchanged.

Both fixtures now pass 28/28 each. Withdrawal reached 0.999619 m versus 0.999624 m on the baseline. A 0.100 mm embed, turning into the flange and a thin obstruction still block. Independent review checked the projection, spin restriction, failure paths, version changes and checkpoint pairing. No blocking code issue remained.

## Physics and persistence

Identical fixed 60 Hz inputs. The comparisons report matched observations, not guarantees of deterministic simulation.

| Measurement | 4.7.2 | 4.8 |
|---|---:|---:|
| Free angle face gap after seating from 6.0122 mm, 2° | 0.1998 mm | 0.1998 mm |
| Two-leg 202.86 kg cart rise | 1.48966 m | 1.48966 m |
| Peak leg load | 1140.141 N | 1140.142 N |
| Peak swing / RMS | 5.881° / 2.903° | 5.881° / 2.903° |
| Peak relative eye drift | 0.00291 mm | 0.00382 mm |
| Overturned one-leg rise / load | 1.539 m / 3481 N | 1.555 m / 3575 N |
| Occupied first-second acceleration | 0.850 m/s² | 0.850 m/s² |
| Occupied cruise / yaw | 3.201 m/s / 1.026 rad/s | 3.201 m/s / 1.026 rad/s |
| Stop from 3.218 m/s | 4.016 m | 4.016 m |
| Cargo stop from 1.801 m/s | 1.359 m | 1.359 m |
| Custom parked / Neutral displacement | 1.36 / 314.39 mm | 1.36 / 314.39 mm |
| Probe speed normal / boosted | 8.918 / 16.845 m/s | 8.918 / 16.845 m/s |

The overturned lift showed measurable variation, including a 94 N load difference, within existing limits. No load retuning. Both runs cleared the three spawned obstacle scenarios without contact and held a 1.935 m closest follow distance. Probe handling passed 70 checks per engine, including collision, narrow clearance, wall motion and failed attachment. The integrated suite additionally covers orientation, traversal, hanging and release, ownership, nesting and recovery. [4.7.2 data](47/) · [4.8 data](48/).

Both transfer directions passed. Each source ran the 811-check RD-027B custom cart and 256-cycle angled assembly fixture. A separate reader process received a private copy and passed 86 checks through menu Continue and re-save. All 25 records including three grades and a fracture, solver roots, relative mounts and vehicle capabilities survived. This is evidence for these saves only. Manual and automatic generations, corrupt input rejection, backup preservation, concurrent writers and interrupted publication passed on Linux. Native Windows remains deferred to RD-032.

The 4.8 run covered editor import and all 128 commands in `tests/validate.sh` in isolated parallel groups, with paired save/read processes sharing their own profile. Three initial failing commands are explained above. Reran 25 affected and related commands after corrections. The final per-command results contain 11,965 counted checks plus unnumbered smoke tests, without counting retries twice. Intermittent ObjectDB exit warnings persist. Headless worker checks do not establish native speech, model inference or audible playback.

## Rendering evidence

Weston single-client headless output, Mesa 25.0.7 llvmpipe LLVM 19.1.7, OpenGL 4.5 Compatibility, 960 × 540, shift lighting, dummy audio, VSync off, fixed simulation at 60. The engine rendered real frames on CPU. No native GPU, Forward+ or Windows result. Initial Xvfb could not open its display. The virtual Wayland runs emitted pre-render signal 11 diagnostics on **both** builds and pointer constraint errors with no input seat. Both completed captures, but native startup and controls remain open gates. A temporary filename collision prevented the first asset export on 4.8. The corrected output directory yielded 33/33 asset checks.

Sequential runs in 4.7.2 → 4.8 then 4.8 → 4.7.2 order with no concurrent test suite. Each row shows first / second trials, 5 warm-up frames then 24 measured per view. Times are wall milliseconds. Physics is the engine monitor sampled each frame. Reported GPU time on llvmpipe is unsuitable for hardware estimates.

| View | Engine | Mean | Median | p95 | Physics | Draws | Visible primitives | Texture bytes |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| Hall | 4.7.2 | 96.1 / 101.7 | 95.3 / 97.8 | 103.7 / 119.8 | 2.45 / 3.54 | 1186 | 174515 | 31664559 |
| Hall | 4.8 | 98.3 / 101.6 | 98.6 / 98.9 | 106.5 / 124.2 | 3.00 / 3.09 | 1186 | 174515 | 32705187 |
| Physical search | 4.7.2 | 151.9 / 102.1 | 124.3 / 99.6 | 319.3 / 117.1 | 3.27 / 2.96 | 1557 | 131489 | 35999663 |
| Physical search | 4.8 | 129.6 / 109.1 | 117.6 / 107.5 | 174.6 / 126.5 | 3.84 / 6.91 | 1557 | 131489 | 37040291 |

Texture memory increased by 1,040,628 bytes in each view. Search timing varied widely, including the second 4.8 physics monitor reading. Fresh headless imports took 8.10 / 7.74 s and headless 120-frame launches 2.90 / 2.59 s respectively. Initial environment provisioning overlapped setup, so treat those single samples as approximate. Graphical world startup was 3731 / 3175 ms on 4.7.2 and 3629 / 3563 ms on 4.8. No consistent performance win.

Across 33 asset and architecture pairs and 15 archived-world pairs the largest mean absolute decoded WebP RGB channel difference was 0.16 on a 0–255 scale. This includes compression variation. No conspicuous changes appeared in the paired views. Inspect transparency, optics, shadows and reflections on hardware before approval.

| View | 4.7.2 | 4.8 |
|---|---|---|
| hall | ![4.7.2 hall](47/hall.webp) | ![4.8 hall](48/hall.webp) |
| pump-hall | ![4.7.2 pump-hall](47/pump-hall.webp) | ![4.8 pump-hall](48/pump-hall.webp) |
| mill-hall | ![4.7.2 mill-hall](47/mill-hall.webp) | ![4.8 mill-hall](48/mill-hall.webp) |
| cabinet-hall | ![4.7.2 cabinet-hall](47/cabinet-hall.webp) | ![4.8 cabinet-hall](48/cabinet-hall.webp) |
| bench-hall | ![4.7.2 bench-hall](47/bench-hall.webp) | ![4.8 bench-hall](48/bench-hall.webp) |
| valve-hall | ![4.7.2 valve-hall](47/valve-hall.webp) | ![4.8 valve-hall](48/valve-hall.webp) |
| section-hall | ![4.7.2 section-hall](47/section-hall.webp) | ![4.8 section-hall](48/section-hall.webp) |
| wall-close | ![4.7.2 wall-close](47/wall-close.webp) | ![4.8 wall-close](48/wall-close.webp) |
| floor | ![4.7.2 floor](47/floor.webp) | ![4.8 floor](48/floor.webp) |
| ceiling | ![4.7.2 ceiling](47/ceiling.webp) | ![4.8 ceiling](48/ceiling.webp) |
| probe | ![4.7.2 probe](47/probe.webp) | ![4.8 probe](48/probe.webp) |
| 08-otis | ![4.7.2 08-otis](47/08-otis.webp) | ![4.8 08-otis](48/08-otis.webp) |
| 09-aurora | ![4.7.2 09-aurora](47/09-aurora.webp) | ![4.8 09-aurora](48/09-aurora.webp) |
| search | ![4.7.2 search](47/search.webp) | ![4.8 search](48/search.webp) |

## Capability decisions

Based on the [4.8 release notes](https://godotengine.org/releases/4.8/) and [upgrade guide](https://docs.godotengine.org/en/4.8/tutorials/migrating/upgrading_to_godot_4.8.html).

| Capability | RD decision |
|---|---|
| Editor symbol renaming, scene-tree improvements | Immediately useful during development. No runtime changes. |
| [Reusable 3D query results](https://docs.godotengine.org/en/4.8/classes/class_physicsdirectspacestate3d.html) | Future optimization for frequent fabrication, vehicle and probe casts. Profile before replacing existing queries. |
| [Rigid-body point velocities](https://docs.godotengine.org/en/4.8/classes/class_rigidbody3d.html) | Later moving machinery. Compare center-of-mass and angular contributions against current solver calculations first. |
| [Texture streaming](https://docs.godotengine.org/en/4.8/tutorials/rendering/texture_streaming.html) | Future Forward+ or Mobile investigation under VRAM pressure. Inactive on Compatibility. |
| Multi-bounce AO and directional contact shadows | Inapplicable to current Compatibility Hall with local lighting. Multi-bounce AO needs Forward+. |
| [Compatibility decals](https://docs.godotengine.org/en/4.8/tutorials/3d/using_decals.html) and [Trail3D](https://docs.godotengine.org/en/4.8/classes/class_trail3d.html) | Later welding effects. Project heat stains within the eight-decals-per-mesh limit. Use trails for transient sparks only. |

## Reproducing the original comparison

Keep both binaries and worktrees. In a shell at the candidate root, set G47 and G48 to absolute executable paths. Use a fresh baseline directory name. The isolated subshells keep all generated saves away from the normal user profile. Do not run the installer or open a primary checkpoint.

```bash
git worktree add --detach ../rd027b-control 0c4699100f71dc5fe32e284c51eb1f3607beffd8
candidate="$PWD"
results="$(mktemp -d)"
for version in 47 48; do (
  set -eu
  engine="$G47"
  project="$candidate/../rd027b-control"
  if [ "$version" = 48 ]; then engine="$G48"; project="$candidate"; fi
  out="$results/$version"
  mkdir -p "$out"
  export XDG_DATA_HOME="$out/data" XDG_CONFIG_HOME="$out/config"
  export XDG_CACHE_HOME="$out/cache" XDG_STATE_HOME="$out/state"
  cd "$project"
  "$engine" --headless --editor --quit
  "$engine" --headless --fixed-fps 60 -s "$candidate/tests/fixtures/rd027c/lift.gd"
  "$engine" --rendering-method gl_compatibility --resolution 960x540 --disable-vsync \
    --audio-driver Dummy --fixed-fps 60 -s "$candidate/tests/fixtures/rd027c/compare.gd" \
    -- "$PWD/tests/fixtures/rd019-world-v1.json" "$out" both shift 24
  "$engine" --rendering-method gl_compatibility
); done
echo "$results"
```

1. Check the console identifies the RTX 3060. Repeat in reverse order with fresh output. Compare Hall and physical-search p95, memory and images. For native Forward+ repeat the comparison command with `--rendering-method forward_plus` and separate outputs. Verify the backend and adapter. Compatibility remains primary.
2. Check cold launch, sound, mouse capture, Alt+Enter and Alt+Tab during a grab and Remote Pilot. Reject crashes, stuck controls, lost ownership or reproducible frame pacing regressions.
3. Slide and rotate an angle flush on a flange, fasten, withdraw a battery, lift and drive a loaded cart, then fly, roll and nest OP/01. Save the disposable construction, exit, Continue and re-save with the same profile. Reopen via the same XDG paths if needed.
4. On failure, exit and launch the untouched 4.7.2 checkout with its original profile. Keep experimental files separate. Never overwrite a good primary or backup with the experimental generation. Windows startup, save, Continue and backup checks remain with RD-032.
