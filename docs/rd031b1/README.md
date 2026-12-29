# First Awakening  /  RD-031B.1

This is a Linux development playtest stacked on [Facility Builder #59](https://github.com/TAM-Hiding/requisition-denied/pull/59) at `acf8a43827796224d8aae491b1c841332173fcc8`. Both earlier drafts stay open. The original First Descent file is unchanged. The new copy is [First Awakening v02](../../data/builder/RD-Stage01-First-Awakening-v02.rdplan).

## Launch

Extract to a writable folder, open a terminal in that folder and run `bash Play.bash`. The source equivalent with Godot 4.8 stable on PATH is `bash packaging/linux/awakening`. The first launch imports resources. Linux x86-64, Bash, coreutils, findutils and flock are required. The supplied engine runs the local project with Jolt at 60 Hz and GL Compatibility.

| Menu or command | Purpose |
| --- | --- |
| Start · `--start` | Fresh authored opening |
| Continue · `--continue` | Last good checkpoint and its original design |
| Builder · `--builder` | Open v02 for editing. Use File → Open for an exported copy. |
| F5 | Retry the current start |
| F6 | Switch Play and Edit. Returning discards live changes. |
| F7 | Save a supported state |
| F8 / F9 in Builder | Resume the current or previous checkpoint on the matching design |
| F10 | Pause, listen to alternate voices, mute a speaker or reduce camera motion |
| `--catch` / `--miss` | Watch scripted input through service and the iris in disposable profiles. Let the replay operate the controls. |

**First try.** Look around immediately. Aim at the yellow conduit, hold **G** until the hands plant and then release the key. After gravity returns, hold **Shift + S** to slide. Stop moving to brake. Tap **G** to let go. If you miss, use **WASD** to reach the low green press on the striped floor. Press **E**, compare slots with **↑ ↓** and compatible parts with **← →**, then **Enter** to exchange one. Repeat as desired. **Esc** releases and **Alt** changes posture. Use **E** at the iris. Both routes continue into the transfer bay and beyond.

- [Movement and first contact](motion.md) explains pose input, swept joint envelopes, the load model and limits.
- [Service and recovery](service.md) covers the noisy drive, heavier grip, hand feeding and serial ownership.
- [Plan editing](design.md) covers the cylindrical shell, raising and moving articles, the editable window and export.

## State and sound

The launcher keeps test data under `requisition-denied-playtests/rd031b1` in the XDG data home, by default `~/.local/share`. It prints the actual design directory. For a clean comparison set XDG_DATA_HOME to a fresh directory. Use the same value on the next launch for Continue. The ordinary game and the earlier Builder use other profiles. Use File → Open test design in Builder if the edited revision differs from a checkpoint.

The first fresh launch with an empty test slot records the pre-boot state. An uncompleted retry leaves the last good save intact. Settling after the drop and finishing an exchange request saves. Finish movement, release the grip and allow the press and shutters to stop before a manual save. The Builder envelope binds a design digest to the test. State v2 adds the wake room, power state, consumed opening, start and checked cartridge manifest. Ordinary departments retain v1. Live dynamics never write into the design.

Opening dialogue uses original temporary synthetic performances, rendered offline for playback as individual mono Ogg Vorbis files. No generation service, account or installed speech engine is needed. File names are fixed by the cue table in `scripts/awakening/voices.gd`. Replace either indexed take in `data/wake` within the corresponding duration. Missing or oversized clips leave the speaker caption in place. The last warning window ends at physics tick 726. Gravity returns 480 ticks later by default. Ambient Aurora is held out of the exchange. Ordinary voice settings remain separate.

## Reproduction

From a clean checkout, run the isolated regression driver. It retains the parent's 296 commands in order and appends nine checks. Selecting a cold reader also runs its writer.

```bash
bash tests/validate.sh --only rd031b1/design --only rd031b1/route \
  --only rd031b1/contacts --only rd031b1/service --only rd031b1/lifetime \
  --only rd031b1/replay.restore --only rd031b1/fall.restore
bash tests/validate.sh
```

The replays use ordinary movement actions, controller turns, key events and a wall-time adapter for holding G. Headless runs substitute a captured cursor. Pose fixtures and the 11 service cases supply controlled setups. The catch and miss replays start at the authored airborne spawn. Fixed headless frame schedules test simulation timing only. Native Dell checks remain open for display, focus, mix, mouse feel, grip readability, frame pacing and long play.

Whole-frame transfer, campaign migration, sector generation and later workshop objectives remain deferred. The prior Sprint seam and long release, stopping and stock parity findings, longer approaches and ObjectDB shutdown warnings remain on the review list. See [parent review](../rd031a/review.md) and [mechanical baseline](../rd030x/combined.md).
