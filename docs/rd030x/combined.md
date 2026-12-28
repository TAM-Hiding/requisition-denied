# RD-030X · Combined development playtest

28 December 2026 · The review target is [Track A #57](https://github.com/TAM-Hiding/requisition-denied/pull/57). The independent [infrastructure draft #55](https://github.com/TAM-Hiding/requisition-denied/pull/55) and the [power draft #56](https://github.com/TAM-Hiding/requisition-denied/pull/56) stay open. See the combined draft for the final pin and measured results. Native acceptance is open.

## What changed after the two drafts

| Case | Observed on the uncorrected build | What to verify in this candidate |
|---|---|---|
| Storage | Both cell interiors refused checkpoint capture. | Walk through each doorway, save in A and then B, cold Continue in B, and recover the previous generation in A. Check the saved pose and Hall readout. |
| Pilot | Removing the world directly left forward input pressed. | A retiring OEM pilot stops its own commands and releases movement when it still owns the input stream. A newer owner keeps its camera and actions. Test key holds, Esc, desktop focus changes and interrupted exits on hardware. |
| OP/01 | A second Facility's probe was listed and accepted by the first controller. | List, select, pilot, nest and remove a local probe. A stale or foreign link must be refused, even if the two Facilities share physics and identical serials. |

The Hall keeps its existing ENG-02 identity. Four additional local volumes follow the built openings and enclosed spaces. The exterior, headers and slab void remain excluded. The shared lookup also informs the HUD, audio, perception and vehicle context. Vehicle clearance still requires its own physical checks. No room anchor, physical wall, saved ID or schema was changed by integration.

The OEM viewport now finishes a retiring session without reclaiming the camera. A weak reference identifies the latest remote. A raw Godot action has no source event, so synthetic locomotion belongs to the active remote until control transfers. Retire outgoing input before enabling a new local controller. An already-current replacement scene keeps its actions. Do not use process-wide clearing from a retiring scene.

Probe commands require a ready, live Facility owner and matching World3D. Discovery and direct control use the same rule. A weak reference by itself is insufficient. This check concerns OP/01. Other global groups and the separate recovery-writer and blocked-startup findings in the [original audit](lifecycle.md) still need review before moving to overlapping stages.

## Native pass on the Dell

Use the supplied Linux playtest package with Godot 4.8 stable `6b1d9928d`, Jolt at 60 Hz and GL Compatibility. Keep the installed game closed. The playtest has its own profile. Reuse it for Continue. To roll back, quit and start the unchanged installed build with its original profile. Never give an older build a checkpoint containing newer hardware or a cell location that build cannot map.

1. Start a fresh Engineering Test Hall. Test storage A and B as above. Avoid another manual save between Continue and previous-generation recovery. Try a probe from the development rack. Check the overlay, local control and return to Otis.
2. At **P** perform a [live pack exchange](../rd030b76/README.md) with a powered crawl, one source remaining and a final-source release. Check latches, loss of drive and reinsertion. Park before opening another test.
3. Try **Q** on a clear pad. Change an arm and leg at RS-1, pilot the new combination, exit, save and Continue. Check physical serials, the exchanged hardware, bindings and both sides of the control layout. Use [A's equipment walkthrough](../rd030b77/README.md) for the exact controls.
4. Test the [R Loadmaster](../rd030b77/forks.md) with the pallet. Turn, stop, set down and withdraw. Try T separately. On a clear central lane try [S Grappler](../rd030b77/grapple.md). Check individual lines, brake, load, Continue and emergency release.
5. Recheck **Hall M** shoulder aim at pad 23 and **Hall N** with both hands. Compare the standard walker and Sprint. Keep known stock speed and stopping misses, seam instability, the 108-tick Sprint release and the longer approach misses separate from the strict short gate. Record the exact build, input sequence, graphics preset and observed outcome.

## Reproduce from source

Work in a clean clone. Set `RD_PIN` to the full candidate SHA on the combined draft. This procedure creates one disposable worktree with a profile outside the checkout. The shorter selection automatically includes import and both checkpoint writers.

```bash
(
  set -eu
  : "${RD_PIN:?Set RD_PIN from the combined draft}"
  git fetch origin refs/heads/integration/rd-030x-b77-playtest
  test "$(git rev-parse FETCH_HEAD)" = "$RD_PIN"
  git merge-base --is-ancestor 8f8e9aa785962fd033a15c126c27d1fd6bef7fca "$RD_PIN"
  git merge-base --is-ancestor 36b6bf4933afc43be03b8dabdc4f3a0c5bd4d4b6 "$RD_PIN"
  trial=$(mktemp -d)
  echo "Retain the playtest at $trial"
  git worktree add --detach "$trial/game" "$RD_PIN"
  cd "$trial/game"
  export XDG_CONFIG_HOME="$trial/config" XDG_CACHE_HOME="$trial/cache"
  export XDG_DATA_HOME="$trial/data" XDG_STATE_HOME="$trial/state"
  test "$("${GODOT_BIN:-godot}" --version)" = 4.8.stable.official.6b1d9928d
  ./packaging/linux/launch
)
```

```bash
# From a separate clean verification checkout
bash tests/validate.sh --only rd030x/cell_save.restore --only rd030x/lifecycle.1 \
  --only rd030x/probe_authority --only rd030b76/bank_save.restore \
  --only rd030b76/exchange --only rd030b77/grapple_mixed --only rd030b77/fork
bash tests/validate.sh
git diff --exit-code -- project.godot
```

The [source manifest](combined.json) pins the first-parent and second-parent histories. Only the validation wrapper overlapped. Its order retains all 252 B registrations, then 18 power and 14 equipment cases from A, then three integration calls. The runner tests check the 247 historical calls, the new literal commands and cold dependencies. No service can treat a resumed or targeted run as a full gate.
