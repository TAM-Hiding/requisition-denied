# Powered stance across a cold restart

From an imported Godot 4.8 checkout run these two processes in order. Both use the same disposable profile and the fixture's dedicated save slot.

```bash
export GODOT_BIN="${GODOT_BIN:-$HOME/.local/bin/godot48}"
export XDG_DATA_HOME="$(mktemp -d)"
"$GODOT_BIN" --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b1/cold.gd
"$GODOT_BIN" --headless --fixed-fps 60 --path . --script tests/fixtures/rd030b1/cold.gd -- --restore
```

The [fixture](../../tests/fixtures/rd030b1/cold.gd) assembles the two-arm service biped, pilots it for 60 stationary ticks, walks forward for 100 ticks and exits with Esc while W is still pressed. It allows 90 ticks to settle and measures the next 180 ticks. The vertical component of the VC-1 up axis approaches 1 when upright and 0 when lying on its side. Drift is the change in VC-1 position during the measured interval. The electrical measurement uses the pack's charge change over the same interval and includes 7 W for standby and the fixed camera.

| Trial at 60 Hz | Active ticks | Minimum up | Drift | Average draw |
| --- | ---: | ---: | ---: | ---: |
| RD-030B baseline `70bcb68` after exit | 0 | 0.062 | 801 mm | 7.00 W |
| RD-030B.1 after exit | 180 | 1.000 | 13 mm | 110.86 W |
| RD-030B.1 cold Continue | 180 | 1.000 | 2 mm | 102.05 W |

The baseline reproduction used a detached checkout with the balance probe treated as inactive because the original build had no independent support controller. The biped fell over. The terminal could publish and restore that fallen pose. The comparison isolates a loss of support after pilot exit.

In the corrected trial the first process drove the administrative terminal's **Checkpoint → SAVE FACILITY STATE** buttons and verified publication. A fresh process selected **Continue saved world** and checked all 12 link poses, battery charge, controller identity and the absence of pilot ownership and held commands. The robot stood on its own. A second administrative save preserved the original seven bolt records and the prior generation's SHA-256 as the backup. Both processes passed, with 14 and 43 checks respectively.

## Independent technical review

- Reviewed the handoff from the pilot gait to per-controller stance. The handoff carries recent foot contacts and mount ordering. The new stance starts with no stride, jump or steering input. The existing machine bank debits support alongside optics and controller standby. The fixture compares measured battery discharge with the integral of delivered watts, allowing 0.1 W of mean error.
- Found a separate teardown defect. Unbolting and freeing the active VC-1 during a step could leave both low-friction tread overrides and both stride targets behind. The freed reference compared equal to a cleared control pointer. The guard now checks for a residual active gait even when the old owner has disappeared. All four cleanup checks failed before the guard and passed after it.
- Checked that the live support gate excludes frozen, rigged, carried and floor-dragged islands, individual legs, bench poses and legs outside the upright envelope. The controller still needs current ground support and available power.

This is a scripted headless trial on level flooring. The terminal buttons are exercised programmatically. Otis is positioned at the terminal for the save. This fixture covers the standard service biped. It does not test a save during an active pilot session or promise that a fallen machine will stand itself back up.
