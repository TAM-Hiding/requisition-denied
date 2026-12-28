# Validation and import troubleshooting

**Integration update** — The [combined candidate](combined.md) runs 287 registrations. The original counts below describe standalone Track B. The CLI and diagnostic rules still apply.

Use a separate worktree and Python 3.10+ on Linux. Set `GODOT_BIN` to the executable or let it resolve to `godot` on PATH. The gate expects `4.8.stable.official.6b1d9928d`. Godot imports into this checkout. Never run two validations in the same project cache.

```bash
# Ordered inventory, no engine launches
bash tests/validate.sh --list

# Smoke checks with named, independent profiles
out=$(mktemp -d)
bash tests/validate.sh --only startup --only rd030x/assets --only rd030x/lifecycle.1 --artifacts "$out/smoke"
bash tests/validate.sh --only rd028/persistence.restore --only rd030b75/sprint.parity_strict --artifacts "$out/pair"
bash tests/validate.sh --category save --artifacts "$out/saves"

# Only the fresh default covers the full gate
bash tests/validate.sh --artifacts "$out/full"
git diff --exit-code -- project.godot
```

The default `bash tests/validate.sh` also works and prints its private temporary output directory. Use an absent directory outside the checkout for a retained run. The driver streams output and fails fast. Exit 0 requires zero command exits and no engine error diagnostics, including errors returned with exit 0. Any `ERROR:`, script error or recognized crash fails. ObjectDB warnings stay visible and are counted. `--timeout` takes positive wall seconds per registration, default 1,800. Internal helper timeouts and the 35-minute Actions job deadline still apply. A runner timeout returns 124, SIGTERM or Ctrl+C returns 130, another failure returns 1. An abrupt host kill can leave the current row marked running. Only completed passes are eligible for reuse.

## Interruption and diagnosis

```bash
# Same selection and configuration, new output location. Diagnostic only.
bash tests/validate.sh --resume "$out/full/ledger.json" --artifacts "$out/retry"
python3 -B tests/rd030x/test_runner.py
```

The atomic ledger records the checkout SHA, engine version and binary digest, ordered command digest, configuration digest, plan, scope and status. A row has stable ID, category, argv, environment flags, duration, exit, log path, child diagnostics and warnings once executed. Look for failed, interrupted, timeout and unexecuted rows. A handled stop terminates the child process group. The Linux publication fixture keeps its 40-second worker timeouts in that group. Its deliberate terminated writer remains part of the test. Warnings captured only by a helper are printed with an `RD-CHILD` prefix. On Actions, `RD-RESULT` lines also provide compact JSON per registration in the job log. Actions normally checks out a PR integration commit. Check the tree and the head associated with the run before comparing.

Each independent case gets a fresh HOME, temporary directory and all four XDG roots. An adjacent cold reader shares its producer's profile. Selecting a reader also runs its writer. A failed case retains its outer disposable profile and logs. Some historical helper scripts delete their own private temporary state. The trace wrapper preserves captured engine output and argument lists for those helpers, keeping the engine PID for cancellation. Protect raw artifacts as development data. Use the fixture ID with `--only` to reproduce. Never use a player checkpoint as a test slot.

Resume requires the original plan, a clean Git checkout, identical commit, engine version and binary, manifest, host configuration, Python, timeout and environment digest. Environment changes may conservatively require a new run. Reused rows point at the original logs. The import and all selected cold pairs run anew. There is no chained reuse. Only resume your own trusted ledger. Targeted and resumed runs are always labeled as such, including when their plan happens to contain every fixture. A new full run is required for acceptance. A dirty initial checkout is reported and disallows reuse. A change to a clean checkout during a successful gate fails the run.

The runner removes inherited test path and selection overrides. For example, `RD025A_INPUT_SLOT` can direct a reader to remove the selected file, `FLOOR_TRACE` writes a path, and `RD_CRANE_CASE` can narrow coverage. Strict Sprint and opposite-hand environment flags come only from their registrations. Use standalone probes in disposable profiles for special parameters.

## Coverage and maintenance

[Commands](../../tests/validate.sh) and [category assignments](../../tests/rd030x/categories.txt) produce 252 registrations in this revision. The original 247 commands remain in order, checked against B.7.5. They comprise 234 direct launches and 13 helper commands. Historical CI showed 242 **visible banners** including five memory/legacy launches and three pendant children. Additional worker and restart launches were captured privately. The new count adds asset checks, an audio lifetime control, room checks, runner tests and one full lifecycle iteration. Compare banner counts and traced helper counts separately.

| Group | Registrations | Meaning |
|---|---:|---|
| core | 24 | Import, metadata, application and launcher, project configuration, inventory, dialogue, runner |
| save | 50 | Physical ownership, publication, cold loads, legacy archives, recovery and scene lifetime |
| mechanical | 151 | Player and constructed motion, contacts, assembly, crane, power, manipulation and negative physical cases |
| world | 14 | Rooms, Hall, terminals, approved layout, cells and spatial checks |
| visual | 13 | Headless pose, geometry, preview and audio checks only |

Append a literal `run_check --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b76/example.gd` and add `mechanical rd030b76/example` to categories. A paired reader immediately follows its writer with `-- --restore`. A helper uses literal `python3` or `bash` plus its file. The driver parses argv without shell evaluation. Duplicate IDs, missing files and missing category assignments fail before import. Add new explicit axes or dependencies to [inventory.py](../../tests/rd030x/inventory.py) with tests. Keep the historical order check on the B.7.5 prefix when appending A.

**Separate native work.** The headless configuration fixture verifies Jolt and the configured GL method and driver. It cannot prove a rendered pixel. For example, `validate_precision_placement.gd` skips captured mouse routing, `validate_locomotion.gd` supplies a capture adapter, and RD-026/A check mode verifies assets without rendering the native stills. Desktop focus, controller hardware, audible output, optional installed speech, graphical editor cycle, real Windows publication and GPU comparison remain independent. See [launcher and restart](../rd-019-world-persistence.md), [native profile](performance.md), `tests/validate_editor_configuration.py`, `tests/validate_spatial_audio_mix.py` and `tests/validate_world_restart_linux.sh`. Use separate display-capable profiles.

## Linux launch

The installed launcher still selects its recorded engine and checkout. The original signature covered source changes, class cache, UID cache and an icon check. Deleting only the imported vent-bed sample left a warm hit with the sample absent. A zero-byte sample could even survive a zero-exit editor import. Under the same lock the launcher now checks the actual single-target remap for the icon and each runtime data sidecar, plus nonempty UID and class caches. An incomplete result cannot publish the success stamp. Editor metadata churn alone does not trigger reimport.

Inspect `.godot/rd-import.log` and the desktop state log. Close Godot before setting aside a reported empty **generated** file in `.godot/imported/` and retry the pinned launcher. Leave source files and tracked import sidecars alone. Missing or invalid source input needs inspection. Size checks cannot detect arbitrary nonempty corruption. Future multi-target import types require parser tests. The preflight covers 100 runtime source/import pairs, 67 catalog banks and the fixed locker reference. Matching the RD-026A convention, the legacy RD-026 documentation now excludes 18 reference images from import. This avoids 18 generated sidecars and 36 cache outputs (1,490,228 bytes in the measured clean cache). Existing untracked files are never deleted.
