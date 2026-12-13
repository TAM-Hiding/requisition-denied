# RD-027C · Development handoff

Godot **4.8 stable** (`4.8.stable.official.6b1d9928d`) is the Linux-first development engine. Until the integration PR merges, use `integration/rd-027-handoff`. Its only addition to the accepted candidate is documentation. After integration, use the verified descendant on `main`.

The operator reported comparable gameplay, improved angle-stock handling, working saves, no major visible regressions and smoother repeat launches on native Linux. Rotation-axis locking and sensitive placement remain deferred. Native GPU performance measurements, comprehensive Forward+ testing and intermittent ObjectDB exit warnings remain open. Windows verification continues intermittently with full acceptance at RD-032.

## Accepted history

| Contribution | Commit | Relationship |
|---|---|---|
| RD-027B reliability | `f9b1e3b` | First parent of the combined build |
| RD-026A art standard | `681189d` | Second parent of the combined build |
| 4.7.2 rollback | `0c4699100f71dc5fe32e284c51eb1f3607beffd8` | Unchanged on `integration/rd-027b-accepted` |
| 4.8 runtime | `81b09a03eb31cff060cd219d2990efc5a9c8181c` | Direct child of the combined build, PR #35 |

[Evaluation and measurements](README.md) cover 11,965 counted checks, both save-transfer directions, complex construction, probe handling, vehicle, crane and fabrication trials. [Actions run 61](https://github.com/TAM-Hiding/requisition-denied/actions/runs/49090849712) succeeded at the accepted runtime head. The handoff rechecked launcher dispatch, a real isolated installation and warm start, older-engine rejection, 16 configuration assertions, concurrent publication denial, cold Continue and re-save. No engine, code, asset, CI or save-format changes were required.

## Local update

Start in a clean checkout. Preserve any local work before switching. Leave the older executable installed. Back up the complete existing Godot user directory while the game is closed, including any custom XDG location.

```bash
cd "$HOME/requisition-denied"
git fetch origin
git switch integration/rd-027-handoff
git pull --ff-only origin integration/rd-027-handoff
export GODOT_BIN="$HOME/.local/bin/godot48"
"$GODOT_BIN" --version
./packaging/linux/install
./packaging/linux/launch
```

The installer records the selected executable and checkout in the desktop launcher. Export `GODOT_BIN` again for direct shell launches in a new terminal. The launcher fingerprints engine version, commit and project inputs before starting. It refreshes imports under a lock when needed. Keep worktrees separate and leave the import cache in each checkout. For regression runs use `GODOT_BIN="$HOME/.local/bin/godot48" bash tests/validate.sh` in an isolated test profile.

## Rollback without touching current saves

For a one-time rollback worktree, set `G47` to the absolute path of the retained 4.7.2 executable. Verify the version first. Start a separate profile and copy only a backed-up checkpoint into that profile if needed. Never test against the only copy of a construction.

```bash
git worktree add --detach ../rd-rollback-472 0c4699100f71dc5fe32e284c51eb1f3607beffd8
(
  set -eu
  cd ../rd-rollback-472
  export GODOT_BIN="${G47:?Set G47 to the retained 4.7.2 executable}"
  "$GODOT_BIN" --version
  profile="$HOME/.local/share/rd-rollback-472"
  export XDG_DATA_HOME="$profile/data" XDG_CONFIG_HOME="$profile/config"
  export XDG_CACHE_HOME="$profile/cache" XDG_STATE_HOME="$profile/state"
  ./packaging/linux/launch
)
```

Subsequent rollback launches only need the subshell. The installed desktop launcher stays on 4.8.

## Integration after explicit merge authorization

1. Fetch the latest refs. Verify the reviewed head and passing checks. Run `git merge-base --is-ancestor origin/main origin/integration/rd-027-handoff`. At handoff, main was `2fe0089`. If main has diverged, merge the new main into the candidate with history intact and review the resulting tree and CI again.
2. Recheck that the four commits above and current historical PR heads are ancestors of the candidate. At preparation, all 15 heads from #20–#29 and #31–#35 were included. #30 is the operator backlog. Investigate any head that has since moved.
3. Preserve all branches, including disabling automatic head deletion if enabled. Mark only the handoff PR ready. Select **Create a merge commit** into `main` and confirm the reviewed head. Do not squash, rebase, cherry-pick or merge the historical PRs separately.
4. Fetch again. Run `git merge-base --is-ancestor origin/integration/rd-027-handoff origin/main` and repeat for each recorded head. Check the merge tree against the reviewed candidate and confirm CI. Only after verification and authorization, link any still-open fully included PRs to the integration merge and retire them as superseded. Keep their branches and any PR containing new work.
5. Start RD-028 from the verified main head after integration, or from the handoff head while approval is pending.
