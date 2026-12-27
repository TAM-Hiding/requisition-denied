# RD-030X · Facility load and renderer review

## Scope

Keep Jolt at 60 Hz, GL Compatibility and the approved [Soft Reality / Industrial Surrealism](../VISUAL_STYLE.md) assets. This probe measures the cost of changing the load in the same Facility. It does not set a frame-rate target, change a solver or certify a renderer.

The [probe](../../tests/fixtures/rd030x/profile.gd) and [wrapper](../../tests/fixtures/rd030x/profile.py) use a new Git archive, clean Godot import and temporary XDG directories for each revision. Only committed game content is exercised. The same external probe and adjacent retirement helper run against each archive. Both script digests must match. Check the commit, script hashes, CPU affinity, engine and scenarios in `settings.json` before comparing. Logs contain the original engine output and one `RD030X` JSON line per scenario, with all sample arrays in microseconds. The per-trial `summary.csv` uses nearest-rank percentiles in milliseconds. Compare complete runs only.

## Scenarios

Each scenario starts in a fresh process with Godot `4.8.stable.official.6b1d9928d`, a verified Jolt 3D space, seed 42 for the chassis and Shift lighting. Wait for Facility readiness and setup, warm up for 90 ticks, then measure 240 ticks (4 simulated seconds) at `--fixed-fps 60`. Except for UI, Otis starts at the Hall and a stationary 68° observer looks from Hall-local (0, 3.6, 14) to (0, 0.35, 8) metres. The probe checks camera ownership and the rig's physical outcome.

| Scenario | Physical inputs |
|---|---|
| empty | Set the existing `load_approved_layout` flag false. Empty refers to layout records only. The actual Facility, Hall shell, chamber, crew, crane, UI, machinery and services stay alive. |
| hall | The regular approved layout and no additional orders. |
| one, three | Build 1 or 3 reference carts using `VehicleReference.build` at actual jig sites, 13 connected parts each, 12 ticks between builds. Send each cluster a forward command of min(0.65, (tick + 1)/50) for ticks 0–169, then brake for 70. All carts must move. The commands use the production drive port directly. |
| loaded | The same single cart with the existing RD017-TOOLS box and enclosed RD017-SHIMS placed loose on the rear deck. Test contact retention after driving and braking. |
| stock32, stock128 | Spawn catalog `solid_block_130mm` via `create_article` on a 16-column grid at 250 mm pitch with real serials, shapes and masses. Pulse each block vertically by mass × 2 m/s at ticks 0 and 120. Verify wake-up and a live, unfrozen body above the floor at the end. |
| ui | Otis at (0, 0.01, −4.1) in the chamber facing the terminal. Open inventory, close, enter terminal and leave at ticks 0, 15, 30 and 45 every second. Repeat four times with the real cameras and check restored control. |

Read [lifecycle measurements](lifecycle.md) alongside these short bursts for repeated New Game, Hall, pilot handoff, Continue, recovery, failed restoration and unload. Those timings include loading and teardown, which the steady-state windows above exclude.

## Baseline

Pinned `15a4c982340db0a19b06f75b69a952c062957206`, Debian 13 Linux x86-64, AMD EPYC 9V74 worker with 9 visible CPUs and 9.7 GiB RAM. Measurements pinned to CPUs 3–5, other verification jobs running concurrently. Headless 64 × 64 dummy viewport, GL Compatibility configuration, no rendered frames, hardware counters or GPU timings. The graphically relevant quantities below are live resource counts. No display or GPU device was exposed. A private Xorg dummy display could not create a listening socket. Native comparisons are open.

Each row takes the median of three trial statistics. Frame intervals span consecutive process signals (239 samples). Physics and process windows end at a late-priority node (240 samples each). Physics includes injected input and game callbacks. Jolt stepping outside the callbacks, scheduling, observer overhead and any rendering also contribute to wall time. Static allocations include instrumentation and exclude driver memory. Body counts classify the Facility's rigid bodies at the end, counting frozen members of bolted assemblies separately from sleepers. Raw stock wake samples, collected every 15 ticks, replace the Jolt active-object monitor that returned zero even for moving carts.

| Load | Frame p50 / p95 / p99 ms | Physics p50 ms | Process p50 ms | Wall s | Static MiB end | Awake / sleep / frozen |
|---|---:|---:|---:|---:|---:|---:|
| empty | 2.72 / 13.00 / 19.81 | 0.69 | 0.40 | 1.02 | 209.0 | 3 / 16 / 30 |
| hall | 2.80 / 16.02 / 21.58 | 0.71 | 0.43 | 1.20 | 217.3 | 3 / 18 / 31 |
| one | 3.94 / 14.97 / 25.20 | 1.13 | 0.44 | 1.45 | 220.2 | 4 / 18 / 43 |
| three | 9.91 / 26.99 / 35.84 | 2.41 | 0.65 | 3.03 | 224.3 | 6 / 18 / 67 |
| loaded | 7.16 / 18.07 / 22.77 | 1.48 | 0.59 | 1.86 | 220.2 | 5 / 17 / 43 |
| stock32 | 4.80 / 18.21 / 26.45 | 0.86 | 0.55 | 1.73 | 217.9 | 3 / 50 / 31 |
| stock128 | 2.82 / 12.74 / 20.26 | 0.70 | 0.38 | 0.93 | 219.2 | 3 / 146 / 31 |
| ui | 3.60 / 18.56 / 30.63 | 0.78 | 0.51 | 1.54 | 220.3 | 3 / 18 / 31 |

All 24 runs completed. The unloaded carts each moved 4.976 m. The loaded one moved 4.887 m with the box still on the deck. The median physics callback window measured 1.13 ms with one active drive and 2.41 ms with three. The three-cart trial medians ranged from 9.20 to 11.62 ms per frame. In the ordinary Hall the same spread was 1.60 to 3.91 ms. These runs shared a heavily loaded host. The 128-block run even appears faster than the 32-block run, so this sample cannot establish a smooth cost curve or a benefit from adding stock.

Both stock loads woke in full on the first sample after each impulse and returned to sleep by measured ticks 61 and 181 in all three trials. The Hall had 1,564 MeshInstance3D nodes including hidden source geometry, 1,486 distinct mesh resources, 118 distinct material overrides, and 127 MultiMesh nodes representing 1,623 instances. For 128 extra blocks, distinct meshes increased by one and material overrides by 128. The engine's resource monitor remained at 302 in both cases. It does not count each generated mesh individually.

**Inventory ownership.** Closing UI after four cycles left 197 more mesh nodes and about 3.08 MiB more static allocation than the fresh chamber. The separate 40-cycle same-world check in the evidence bundle (`profiling/preview-repeat.gd` and its log) traced all 197 to one retained preview. After every close, the pivot had exactly one child, 256 nodes remained under the preview and the tree fluctuated between 4,812 and 4,813 nodes. Static usage increased 22,780 bytes from cycle 2 to 40. Unload returned to one tree node and zero orphans. `InventoryScreen.hide_inventory` hides the panel, `InventoryPreview.refresh` replaces the previous visual copy, and the preview viewport updates when visible. Preserve that ownership. For a future UI pass, measure the cost of rebuilding a visually unchanged mannequin on every refresh. Invalidate on pose, equipment, chassis and visual ownership changes.

### Repeatability and teardown

In a follow-up with less host contention, the original Hall median dropped from 2.80 to 1.31 ms with the exact same engine, revision and probe. The first B draft measured 1.30 ms. The three-cart figures were 9.91, 3.06 and 2.79 ms, respectively. Do not infer a simulation improvement. Keep the timing distributions and static allocation trends alongside the current delivery.

The initial profiler waited three simulation frames after queuing the scene. The first B draft reported one 14-instance exit warning in 24 scenarios. The quieter parent repeat reported three warnings. Alternating ten verbose one-cart runs per revision reproduced one warning per side, each with seven WAV and seven playback instances. The probe now calls the same [bounded release helper](../../tests/fixtures/rd030x/retire.gd) as the fixtures, after recording all measurements and evaluating the physical outcomes. The first trials remain in the evidence archive. Use only matched script pairs for comparisons.

## Where to spend the next pass

- **Drive and query costs.** `scripts/vehicles/vehicle_drive.gd` calls `configuration` for each command, sampling supply, wheel faults and status. Its physics loop then visits every commissioned island, sampling those live inputs again before contact and allocation. Instrument those phases separately on the integrated build before attributing wall spikes. Have Track A retain the existing island cache and measure reusing stable wheel membership within a topology revision. Preserve live charge, condition, ownership, support motion and per-patch reactions between requests. Stop caching on split, reconnect, removal and restore. Validate loaded braking, loss of power and removal mid-command.
- **Stock and sleeping.** Several hundred additional nodes can change contact and synchronization cost without a proportional increase in script callbacks. Keep ordinary Jolt sleeping and per-body wake, contact and impact sound. Distinguish logic processing an unchanged ownership list from `scripts/world/interactable_object.gd` force integration. For a future stage, group render visibility by bay and keep connected machinery, fasteners, carried bodies and suspended loads resident across boundaries. Only stream a detached, unowned, quiescent set after identity and save checks.
- **Geometry and finishes.** `HallRenderBatches` already keeps the hidden authored nodes for physical checks and batches steel in 6.1 m bays. `IndustrialKit` uses mesh instances grouped by material and bounded detail ranges. `MachineSkin` has a named cache for identical fittings. Extend that cache to repeated immutable castings only after checking transforms, pivot clearance, UV direction and tangents. The 30 finish PNGs occupy 1,052,219 bytes. Retain all three aligned maps per family, source generators, import metadata and metric scale. In particular the individual `ShaderMaterial` instances in `ScrapSupply.add_model` carry per-ID grain and local transforms. A future shared-material trial needs equivalent per-instance parameters in both renderers and side-by-side checks at Otis and OP/01 scale. Keep structural collision, anchors and the original six RD-026A references intact.

## Repeat on the Dell G16

Run on Linux from the clean Track B checkout with the intended Godot 4.8 binary. The output parent is new each time. The first loop can also run on a server. Use the same host and CPU affinity for both revisions. On the worker the Python command was prefixed with `taskset -c 3-5`.

```bash
set -eu
export GODOT_BIN="$HOME/.local/bin/godot48"
probe=tests/fixtures/rd030x/profile.py
out=$(mktemp -d)
echo "$out"
base=15a4c982340db0a19b06f75b69a952c062957206
candidate=$(git rev-parse HEAD)
for revision in "$base" "$candidate"
do
  python3 "$probe" --revision "$revision" --output "$out/$revision-headless"
done
python3 tests/fixtures/rd030x/profile_compare.py "$out/$base-headless" "$out/$candidate-headless"
```

The [comparison script](../../tests/fixtures/rd030x/profile_compare.py) checks the two runs have the same probe, engine, actual display path, host CPU model, affinity and trial list. It also checks for all trial rows and raw logs. It cannot normalize host load or power limits. Timeouts, a nonzero engine exit or an error diagnostic stop the wrapper.

For graphics, plug into AC, select the RTX 3060 Mobile (6 GB), keep power mode and driver fixed, close heavy jobs and leave the game window focused without moving the mouse. Record actual GPU, driver, temperature and power state using `nvidia-smi` where available. In the same shell run the following. Both methods use independent archives and fresh profiles, VSync off, 1280 × 720 and identical fixed simulation. Each also invokes the existing RD-026 camera path without fixed FPS for a separate rendering measurement.

```bash
for revision in "$base" "$candidate"
do
  for method in gl_compatibility forward_plus
  do
    python3 "$probe" --revision "$revision" --renderer "$method" \
      --output "$out/$revision-$method"
  done
done
```

Verify `device`, `driver`, `renderer`, viewport and draw counts in every log. Reject software adapters or integrated-GPU substitutions for RTX claims. The wrapper rejects a method or size fallback. Keep failed logs and compare only complete pairs. For a quick camera check use `--scenario hall --repeats 1` on each method. If thermal drift matters, reverse method order into a fresh output directory.

Inspect `workshop.webp`, `probe.webp` and `aurora.webp` together. The RD-026 camera test pauses simulation **only** for those stills and the separate west-bench render path (8 warmups and 42 measured frames each for Shift and Economy). Read `rd026.log` for timings, draw calls, visible objects, primitives and texture memory. Keep those separate from the moving-cart profile. Check legibility on the bench, small fasteners, duct grain, painted-metal highlights, cyan optic and shadow stability in motion. Expected from `scripts/rendering/facility_lighting.gd` and `tests/validate_facility_art.gd` under Shift are two Hall shadow lights in Compatibility and four plus SSAO and glow in Forward+. Economy omits shadows and reduces surface sampling. Confirm by sight and frame capture before a renderer decision.
