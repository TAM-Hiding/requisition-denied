# RD-030X · Infrastructure and Facility readiness

**28 December 2026 · [Combined playtest and rollback](combined.md)** incorporates both tracks and fixes the storage, pilot and OP/01 cases below. The remaining sections record the original Track B handoff.

26 December 2026 · Independent Track B draft on [#54](https://github.com/TAM-Hiding/requisition-denied/pull/54), `feature/rd-030b75-frame-parity` at `15a4c982340db0a19b06f75b69a952c062957206`. Godot 4.8 stable `6b1d9928d`, Jolt at 60 Hz, GL Compatibility. No game, asset, scene, input map, simulation, renderer or save schema changes. Native acceptance remains open. Use the PR for the exact candidate, gate results and subsequent integration status.

**For the next design session** read the [builder brief](builder.md). First test a threshold between two rooms in one physics world. A bolted load straddling it must survive a round trip and Continue. On the earlier standalone builds, walk out of either storage cell into the Hall before saving.

| Question | Evidence |
|---|---|
| What can the existing editor and save system support? | [Dependency map, proposed interfaces and migration](campaign.md) |
| How do I run one check, a cold pair, or the full gate? | [Runner commands and launcher troubleshooting](validation.md) |
| Which exit warnings are understood? | [Audio reproduction](shutdown.md) and [all visible parent launches](shutdown.csv) |
| Do world owners survive deletion? | [Thirty unloads, input transfer, cross-world probe and failure diagnostics](lifecycle.md) |
| How expensive are more machines and stock? | [Headless measurements and Dell renderer comparison](performance.md) |
| What still needs acceptance? | [Issue #30 review](status.md) and [integration manifest](integration.json) |

## Integration lineage

The snapshot uses GitHub base/head metadata and the latest pull-request workflow associated with each exact head. Each pair was checked with `git merge-base --is-ancestor`, the remote ref, actual commit parents and `git rev-list --count <baseline>..<head>`. All heads #35–54 are ancestors of the common baseline, with zero commits outside it. Every listed base is an ancestor of its respective head. All 20 recorded head runs concluded success at lookup. The earlier failed #45 attempt remains relevant. [Acceptance evidence](https://github.com/TAM-Hiding/requisition-denied/issues/30#issuecomment-7726104945) and the latest CI result answer different questions.

* **Main** is `939cda4d7c22f12ace21c267d818e792c5653f11`, the history-preserving #36 merge. Its tree equals the accepted handoff `7f25c59`. The #35 runtime was included through that handoff and its PR retired. Eleven earlier RD-007 through RD-015A remote heads lack direct commit ancestry. For every one we found an identical full tree on main's first-parent history. Keep all refs.
* **Open drafts at intake** are #37 through #54. #37–46 form a chain on main. #47 (shop collection) and #48 (B.6) are divergent siblings off #46. Neither alone contains the other. Both are in `3ed6a2eac60275fbc63a40fcde2abf50a6a494fe`, parents #48 then #47. This playtest merge is the base of #49. #49–54 then form a chain. Do not omit the shop contribution by following only first parents.
* **Operator evidence** covers RD-027C, #37–39, the combined #40/#41 component and seam scope, and #45 gameplay. Preserve favorable feedback without upgrading partial observations into complete sign-off. The later draft stack is implemented with headless evidence. Treat each unverified native result as open.

## Independent playtest and rollback

Use a new worktree, a fresh profile and the **exact full SHA in the B PR**. The following uses the checkout launcher so it leaves the installed desktop launcher and the user's original checkout untouched. It first checks the remote branch still points at the reviewed SHA. Export `GODOT_BIN` to the 4.8 stable binary if it is not on PATH. To test an existing save, copy a backup into this isolated profile while both games are closed. Never overwrite an original.

```bash
(
  set -eu
  base=15a4c982340db0a19b06f75b69a952c062957206
  : "${B_SHA:?Set B_SHA to the reviewed 40-character candidate SHA}"
  git fetch origin integration/rd-030x-infrastructure
  test "$(git rev-parse FETCH_HEAD)" = "$B_SHA"
  git merge-base --is-ancestor "$base" "$B_SHA"
  test "$("${GODOT_BIN:-godot}" --version)" = 4.8.stable.official.6b1d9928d
  trial=$(mktemp -d)
  echo "Retain this trial directory   $trial"
  git worktree add --detach "$trial/B" "$B_SHA"
  git worktree add --detach "$trial/rollback" "$base"
  for build in B rollback
  do
    (
      cd "$trial/$build"
      export XDG_DATA_HOME="$trial/$build-data" XDG_STATE_HOME="$trial/$build-state"
      export XDG_CONFIG_HOME="$trial/$build-config" XDG_CACHE_HOME="$trial/$build-cache"
      ./packaging/linux/launch
    )
  done
)
```

Close B to launch the unmodified #54 rollback profile. Exit that build to return to the installed launcher. Keep trial directories for diagnostics. The older engine rollback is a separate [RD-027C procedure](../rd027c/handoff.md). Check the application menu, New Game, Hall N and O, saved and recovered equipment, desktop focus and audio before any acceptance decision.

## Joint candidate only after A is ready

1. Obtain verified B.7.6 and B.7.7 full SHAs, local and CI results and A's open failures. Fetch them into an isolated clone. Check both descend from the common base and B.7.6 is present in B.7.7. Verify the B PR head and its own gates. Stop and record any divergent contribution before resolution.
2. Compare both `git diff --name-status` lists against #54. Inspect shared paths and API behavior. A owns mechanics, pilots, receivers, battery, OEM, UI, equipment and required save adapters. B owns the runner, launcher, instrumentation and teardown. Preserve every A fixture and flag. Append category registrations, keep cold writers adjacent and verify both ordered inventories including the B.7.5 prefix. Review fixture teardown conflicts after gameplay assertions. Require explicit direction on shared migration or ownership ambiguity.
3. In a new branch from the verified A head only, merge the verified B head with `--no-ff --no-commit`. Review the complete staged tree and conflicts before making a merge commit. Abort the isolated merge if necessary. Require both heads to be ancestors of the result. Never edit either source branch. Target a separate draft at the reviewed A base.
4. At the combined SHA repeat clean local and GitHub gates. Compare baseline, A, B and combined profiles, memory trends, typed warnings and session cleanup. Exercise live battery swap, grip and fork tooling, mixed limbs, power interruption during transfer, legacy and new saves, recovery, Sprint, Hall N negative cases and contact histories. Recheck no altered historical IDs or anchors. Keep combined and native acceptance separate.
5. Roll back by returning to the verified independent worktrees and their profiles. No squash, retarget, retirement, renderer switch, campaign save rollout or main merge is authorized by this draft.
